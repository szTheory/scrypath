defmodule ScrypathOps.Posture do
  @moduledoc """
  Pure fleet-posture summary over `Scrypath.sync_status/2` for allowlisted schemas.

  Shared by `ScrypathOpsWeb.PostureLive` (the deep per-schema signals table) and
  `ScrypathOpsWeb.ControlRoomLive` (the glanceable posture strip) so the headline,
  counts, and next-checks are computed in exactly one place and never diverge.

  Uses a bounded `Task.async_stream/3` per call. Manual refresh is the only driver.
  """

  alias __MODULE__
  alias Scrypath.Operator.Diagnosis

  @meilisearch_ops_guide "https://github.com/szTheory/scrypath/blob/main/guides/meilisearch-operations.md"
  @readme "https://github.com/szTheory/scrypath/blob/main/scrypath_ops/README.md"

  @typedoc "Coarse posture state. `:unconfigured` = empty allowlist, `:missing_backend` = no `:backend` opt."
  @type state :: :unconfigured | :missing_backend | :degraded | :ok

  @type row :: {module(), {:ok, map()} | {:error, term()}}

  @type t :: %__MODULE__{
          state: state(),
          rows: [row()],
          error_count: non_neg_integer(),
          schema_count: non_neg_integer(),
          backend_failed_count: non_neg_integer(),
          queue_failed_count: non_neg_integer(),
          queue_observed_count: non_neg_integer(),
          last_success_refs: map(),
          partial_failure_refs: map(),
          refreshed_at: DateTime.t() | nil,
          headline: String.t(),
          evidence: String.t()
        }

  defstruct state: :ok,
            rows: [],
            error_count: 0,
            schema_count: 0,
            backend_failed_count: 0,
            queue_failed_count: 0,
            queue_observed_count: 0,
            last_success_refs: %{},
            partial_failure_refs: %{},
            refreshed_at: nil,
            headline: "—",
            evidence: ""

  @doc """
  Builds a posture summary by scanning the allowlist with the given Scrypath opts.

  Performs one `Scrypath.sync_status/2` per schema. Returns a `%ScrypathOps.Posture{}`
  with a coarse `:state`, fleet counts, and a human headline/evidence pair.
  """
  @spec summary([module()], keyword()) :: t()
  def summary(allowlist, opts) do
    summary(allowlist, opts, ScrypathOps.Clock.utc_now(), nil)
  end

  @doc false
  @spec summary([module()], keyword(), DateTime.t()) :: t()
  def summary(allowlist, opts, %DateTime{} = snapshot_at) do
    summary(allowlist, opts, snapshot_at, nil)
  end

  @doc false
  @spec summary([module()], keyword(), DateTime.t(), t() | nil) :: t()
  def summary(allowlist, opts, %DateTime{} = snapshot_at, previous_summary) do
    input =
      cond do
        allowlist == [] -> :unconfigured
        not Keyword.has_key?(opts, :backend) -> :missing_backend
        true -> scan(allowlist, opts)
      end

    build(input, snapshot_at, previous_summary)
  end

  @typedoc """
  What `build/3` accepts: a setup problem (`:unconfigured` for an empty allowlist,
  `:missing_backend` for no `:backend` option), or the rows `scan/2` returns.
  """
  @type scan_result :: :unconfigured | :missing_backend | [row()]

  @doc """
  Scans the allowlist: one `Scrypath.sync_status/2` per schema, bounded and run under
  `ScrypathOps.TaskSupervisor`. This is the only function in this module that does I/O, so it is
  the one thing a story or a unit test cannot call without the application running.

  Rows with a fetch error sort first.
  """
  @spec scan([module()], keyword()) :: [row()]
  def scan(allowlist, opts) do
    outcomes =
      Task.Supervisor.async_stream_nolink(
        ScrypathOps.TaskSupervisor,
        allowlist,
        &observe(&1, opts),
        max_concurrency: 3,
        timeout: 15_000,
        on_timeout: :kill_task
      )

    allowlist
    |> Enum.zip(outcomes)
    |> Enum.map(fn
      {mod, {:ok, result}} -> {mod, result}
      {mod, {:exit, _reason}} -> {mod, {:error, :not_checked}}
    end)
    |> sort_rows()
  end

  @doc false
  def observe(schema, opts) do
    case Diagnosis.collect_schema(schema, opts) do
      {:ok, evidence} ->
        {:ok,
         %{
           index: evidence.index,
           mode: evidence.mode,
           verdict: Diagnosis.verdict(evidence),
           backend: display_source(evidence.backend),
           queue: display_source(evidence.queue)
         }}

      _ ->
        {:error, :not_checked}
    end
  end

  defp display_source(source) do
    summary = source.summary

    counts =
      if summary,
        do:
          Map.new([:failed, :retrying, :pending], fn key ->
            {key, length(Map.get(summary, key, []))}
          end),
        else: nil

    success = if summary, do: safe_success(summary.last_succeeded), else: nil

    %{
      state: source.state,
      history_hidden?: match?({:task_history_not_visible, _}, source.reason),
      visibility: source.visibility,
      cuts: source.cuts,
      success_cuts: source.success_cuts,
      counts: counts,
      last_succeeded: success
    }
  end

  @doc false
  def source_gap(:backend, %{history_hidden?: true}),
    do: "This key cannot read the index's task history."

  def source_gap(:backend, %{state: :error}), do: "Could not connect to the search backend."

  def source_gap(:backend, %{state: :observed, visibility: :unverified}),
    do: "Meilisearch task history could not be verified. Check access."

  def source_gap(:queue, %{state: :error}), do: "Could not read the Oban queue."
  def source_gap(:queue, %{state: :unread}), do: "The Oban queue was not read."

  def source_gap(_, _), do: nil

  defp safe_success(%Scrypath.Operator.State{} = state),
    do: %{state | id: nil, reference: %{}, metadata: Map.take(state.metadata, [:source_iso])}

  defp safe_success(_), do: nil

  @doc false
  def incomplete?(%{backend: backend, queue: queue}),
    do: Enum.any?([backend, queue], &source_incomplete?/1)

  defp source_incomplete?(%{state: :unused}), do: false
  defp source_incomplete?(%{state: :observed, visibility: :verified, cuts: []}), do: false
  defp source_incomplete?(_), do: true

  @doc """
  Builds a posture summary from a `t:scan_result/0`. Pure: no process, no clock, no I/O.

  `now` is the snapshot instant stamped on the summary, and `previous_summary` (or `nil`) lets a
  refresh keep the source references a row last succeeded with when it could not be read this time.
  A story builds its summary here from `Scrypath.sync_status/2` results, with no process running.
  """
  @spec build(scan_result(), DateTime.t(), t() | nil) :: t()
  def build(:unconfigured, %DateTime{} = snapshot_at, _previous_summary) do
    classify(%Posture{state: :unconfigured, refreshed_at: snapshot_at})
  end

  def build(:missing_backend, %DateTime{} = snapshot_at, _previous_summary) do
    classify(%Posture{state: :missing_backend, refreshed_at: snapshot_at})
  end

  def build(rows, %DateTime{} = snapshot_at, previous_summary) when is_list(rows) do
    previous_refs =
      if match?(%Posture{}, previous_summary),
        do: previous_summary.last_success_refs,
        else: %{}

    err =
      Enum.count(rows, fn
        {_m, {:error, _}} -> true
        {_m, {:ok, row}} -> incomplete?(row)
      end)

    backend_failed = backend_failed_count(rows)
    queue_failed = queue_failed_count(rows)

    # Honest "can I trust search right now?" verdict: fetch errors degrade it, and
    # so does sync work that already failed and won't self-heal (terminal backend
    # rejections + discarded queue jobs) — that means the live index may be missing
    # documents. Retrying/pending work is in-flight, so it stays neutral (no crying
    # wolf over work that may yet succeed).
    stuck_failed = backend_failed + queue_failed

    classify(%Posture{
      state: if(err > 0 or stuck_failed > 0, do: :degraded, else: :ok),
      rows: rows,
      error_count: err,
      schema_count: length(rows),
      backend_failed_count: backend_failed,
      queue_failed_count: queue_failed,
      queue_observed_count: queue_observed_count(rows),
      last_success_refs: refresh_success_refs(rows, previous_refs, snapshot_at),
      partial_failure_refs: refresh_partial_refs(rows, previous_summary, snapshot_at),
      refreshed_at: snapshot_at
    })
  end

  @doc "Ordered operator next-checks for a summary, given the mount path. Caller decides how many to show."
  @spec next_checks(t() | state(), String.t()) :: [map()]
  def next_checks(%Posture{state: state}, mount_path), do: next_checks(state, mount_path)

  def next_checks(:unconfigured, _mount_path) do
    [
      %{
        text:
          "Add schemas to the OPSUI allowlist in :scrypath_ops config or SCRYPATH_OPS_SCHEMAS.",
        href: @readme
      }
    ]
  end

  def next_checks(:missing_backend, _mount_path) do
    [
      %{
        text: "Wire :backend and related :scrypath_ops options so sync_status can run.",
        href: @readme
      }
    ]
  end

  def next_checks(:degraded, mount_path) do
    [
      %{
        text: "Open failed sync work to triage fetch and queue errors first.",
        navigate: "#{mount_path}/failed-sync"
      },
      %{
        text: "Check sync progress and index settings before changing indexes.",
        navigate: "#{mount_path}/sync-and-index"
      },
      %{
        text: "Walk Meilisearch operations expectations for the search backend.",
        href: @meilisearch_ops_guide
      }
    ]
    |> maybe_append_mix_status()
  end

  def next_checks(:ok, mount_path) do
    [
      %{
        text: "Scan failed sync work periodically, even when search health is green.",
        navigate: "#{mount_path}/failed-sync"
      },
      %{
        text: "Check sync progress and index settings when changing sync modes.",
        navigate: "#{mount_path}/sync-and-index"
      },
      %{
        text: "Run test searches once Search health and Failed sync show no problems.",
        navigate: "#{mount_path}/search"
      }
    ]
    |> maybe_append_mix_status()
  end

  @doc "Badge kind for a posture state (matches the operator status palette)."
  @spec badge_kind(state()) :: atom()
  def badge_kind(:degraded), do: :warning
  def badge_kind(:missing_backend), do: :error
  def badge_kind(:unconfigured), do: :warning
  def badge_kind(:ok), do: :success

  @doc "Metric tone: zero stays neutral; nonzero health failures receive a local warning cue."
  @spec metric_tone(integer()) :: :neutral | :warning
  def metric_tone(0), do: :neutral
  def metric_tone(_), do: :warning

  # ── row status, ranking and verdict (Phase 187, LD-8 and LD-10) ─────────────
  #
  # One place decides what a Search health row says about itself, how rows rank, and what the
  # verdicts above them say, so the Control room and Search health can never disagree.

  @typedoc """
  The most urgent thing a row can say: a sync status, a condition word for a row nobody could
  observe, or `:clear` for a row that was observed and has nothing to report.
  """
  @type row_status :: :failed | :retrying | :pending | {:condition, String.t()} | :clear

  # Rank of a row class, most urgent first. `:unverified` (a row that was not checked, or whose
  # queue was not observed) sorts above `:clear` because an unknown row is not a healthy one.
  @rank_order [:failed, :retrying, :pending, :unverified, :clear]
  @ranks @rank_order |> Enum.with_index() |> Map.new()

  @doc """
  Most urgent status of a Search health row, from the `Scrypath.sync_status/2` result.

  Order: failed, retrying, pending, unverified (a `{:error, _}` row is `Not checked`; a queue
  that sync mode says should be observed but was not is `Not observed`), then clear. `:clear`
  needs an observation: the row read cleanly, its backend lists are empty, and the queue is
  either observed-empty or not used by the sync mode. A zero count from an unobserved source
  never produces `:clear`.
  """
  @spec row_status({:ok, map()} | {:error, term()}) :: row_status()
  def row_status({:error, _reason}), do: {:condition, "Not checked"}

  def row_status({:ok, %{verdict: {:problem, priority}}}), do: priority
  def row_status({:ok, %{verdict: {:incomplete, _}}}), do: {:condition, "Not observed"}
  def row_status({:ok, %{verdict: {:clear, _}}}), do: :clear

  @doc """
  True when the queue was not observed because the sync mode does not use one (`:inline` or
  `:manual`), as opposed to a queue that should have been observed.
  """
  @spec queue_unused?(map()) :: boolean()
  def queue_unused?(%{queue: %{state: state}}), do: state == :unused

  @doc """
  True when any row's sync mode uses the Oban queue and the queue was not read, so nothing
  can be said about its failed jobs.
  """
  @spec unread_queue?([row()]) :: boolean()
  def unread_queue?(rows) when is_list(rows) do
    Enum.any?(rows, fn
      {_mod, {:ok, status}} -> status.queue.state in [:error, :unread]
      {_mod, {:error, _reason}} -> false
    end)
  end

  @doc "Rows ordered most urgent first (failed, retrying, pending, unverified, clear), then by module name."
  @spec sort_by_urgency([row()]) :: [row()]
  def sort_by_urgency(rows) when is_list(rows) do
    Enum.sort_by(rows, fn {mod, result} -> {row_rank(result), inspect(mod)} end)
  end

  @doc "Rank of one row result in `sort_by_urgency/1` (0 is most urgent)."
  @spec row_rank({:ok, map()} | {:error, term()}) :: non_neg_integer()
  def row_rank(result), do: Map.fetch!(@ranks, result |> row_status() |> row_class())

  @doc """
  The status word a verdict shows: the worst status across rows, or `nil` when no status can
  be claimed. `:clear` only when every row is clear, so a verdict never reads healthy while any
  row is unverified; with no rows there is nothing to say.
  """
  @spec worst_status([row()]) :: :failed | :retrying | :pending | :clear | nil
  def worst_status(rows) when is_list(rows) do
    classes = row_classes(rows)

    cond do
      :failed in classes -> :failed
      :retrying in classes -> :retrying
      :pending in classes -> :pending
      :unverified in classes -> nil
      classes == [] -> nil
      true -> :clear
    end
  end

  @doc """
  The `kind` of a verdict over these rows (LD-10): any failed row is `:error`, retrying or
  unverified rows are `:warning`, everything else is `:neutral`. It follows the worst row
  status, never the coarse posture state, so a warning rule never sits beside a `Failed` word.
  """
  @spec verdict_kind([row()]) :: :error | :warning | :neutral
  def verdict_kind(rows) when is_list(rows) do
    classes = row_classes(rows)

    cond do
      :failed in classes -> :error
      :retrying in classes or :unverified in classes -> :warning
      true -> :neutral
    end
  end

  defp row_classes(rows) do
    Enum.map(rows, fn {_mod, result} -> result |> row_status() |> row_class() end)
  end

  defp row_class({:condition, _word}), do: :unverified
  defp row_class(status), do: status

  # ── internals ──────────────────────────────────────────────────────────────

  defp sort_rows(rows) do
    Enum.sort_by(rows, fn
      {_m, {:error, _}} -> 0
      _ -> 1
    end)
  end

  defp backend_failed_count(rows) do
    Enum.reduce(rows, 0, fn
      {_mod, {:ok, status}}, acc -> acc + (get_in(status, [:backend, :counts, :failed]) || 0)
      _row, acc -> acc
    end)
  end

  defp queue_failed_count(rows) do
    Enum.reduce(rows, 0, fn
      {_mod, {:ok, status}}, acc -> acc + (get_in(status, [:queue, :counts, :failed]) || 0)
      _row, acc -> acc
    end)
  end

  defp queue_observed_count(rows) do
    Enum.count(rows, fn
      {_mod, {:ok, status}} -> status.queue.state == :observed
      _row -> false
    end)
  end

  defp refresh_success_refs(rows, previous_refs, snapshot_at) do
    retained =
      Map.new(previous_refs, fn {schema, sources} ->
        {schema, Map.new(sources, fn {name, ref} -> {name, Map.put(ref, :retained?, true)} end)}
      end)

    Enum.reduce(rows, retained, fn
      {schema, {:ok, row}}, refs ->
        previous = Map.get(refs, schema, %{})

        sources =
          Enum.reduce([:backend, :queue], previous, fn name, acc ->
            source = Map.fetch!(row, name)

            case source.state do
              :observed ->
                if source.visibility != :verified or :failed in source.cuts do
                  acc
                else
                  Map.put(acc, name, %{
                    state: source.last_succeeded,
                    retained?: false,
                    checked_at: snapshot_at,
                    failed_count: source.counts.failed,
                    failed_lower_bound: :failed in source.cuts
                  })
                end

              :unused ->
                Map.delete(acc, name)

              _ ->
                acc
            end
          end)

        Map.put(refs, schema, sources)

      {_schema, {:error, _}}, refs ->
        refs
    end)
  end

  defp refresh_partial_refs(rows, previous, snapshot_at) do
    refs = if match?(%Posture{}, previous), do: previous.partial_failure_refs, else: %{}

    refs =
      Map.new(refs, fn {schema, sources} ->
        {schema, Map.new(sources, fn {name, ref} -> {name, Map.put(ref, :retained?, true)} end)}
      end)

    Enum.reduce(rows, refs, fn
      {schema, {:ok, row}}, acc ->
        sources =
          Enum.reduce([:backend, :queue], Map.get(acc, schema, %{}), fn name, prior ->
            source = Map.fetch!(row, name)

            cond do
              source.state == :unused ->
                Map.delete(prior, name)

              source.state == :observed and source.visibility == :verified and
                  :failed in source.cuts ->
                Map.put(prior, name, %{
                  checked_at: snapshot_at,
                  failed_count: source.counts.failed,
                  retained?: false
                })

              source.state == :observed and source.visibility == :verified ->
                Map.delete(prior, name)

              true ->
                prior
            end
          end)

        Map.put(acc, schema, sources)

      _, acc ->
        acc
    end)
  end

  defp classify(%Posture{state: :unconfigured} = summary) do
    %{
      summary
      | headline: "Not configured",
        evidence:
          "No schemas are configured for search health. Add them to the :scrypath_ops allowlist or set SCRYPATH_OPS_SCHEMAS (see the README)."
    }
  end

  defp classify(%Posture{state: :missing_backend} = summary) do
    %{
      summary
      | headline: "Broken",
        evidence:
          "The :scrypath_ops configuration is missing :backend, so sync status cannot be checked."
    }
  end

  defp classify(%Posture{state: :degraded} = summary) do
    %{
      summary
      | headline: failure_headline(summary),
        evidence: degraded_evidence(summary)
    }
  end

  defp classify(%Posture{state: :ok} = summary) do
    if unread_queue?(summary.rows) do
      %{
        summary
        | headline: "No failed Meilisearch tasks found",
          evidence:
            "Oban jobs were not read, so failed jobs are unknown. This does not confirm document visibility."
      }
    else
      %{
        summary
        | headline: "No sync failures found",
          evidence:
            "No failed jobs or Meilisearch tasks were found. This does not confirm document visibility."
      }
    end
  end

  defp plural(1, word), do: word
  defp plural(_count, word), do: word <> "s"

  defp failure_headline(%Posture{
         error_count: errors,
         backend_failed_count: 0,
         queue_failed_count: 0
       })
       when errors > 0,
       do: "Search health could not be fully checked"

  defp failure_headline(%Posture{} = summary) do
    jobs = summary.queue_failed_count
    tasks = summary.backend_failed_count
    queue_cut = failed_cut?(summary.rows, :queue)
    backend_cut = failed_cut?(summary.rows, :backend)

    cond do
      jobs > 0 and tasks > 0 and not (queue_cut or backend_cut) ->
        "Sync jobs and Meilisearch tasks failed"

      jobs > 0 and tasks > 0 ->
        "#{count_label(jobs, queue_cut)} sync #{plural(jobs, "job")} and #{count_label(tasks, backend_cut)} Meilisearch #{plural(tasks, "task")} failed"

      jobs > 0 ->
        "#{count_label(jobs, queue_cut)} sync #{plural(jobs, "job")} failed"

      true ->
        "#{count_label(tasks, backend_cut)} Meilisearch #{plural(tasks, "task")} failed"
    end
  end

  defp count_label(count, true), do: "at least #{count}"
  defp count_label(count, false), do: "#{count}"

  defp failed_cut?(rows, name),
    do:
      Enum.any?(rows, fn
        {_, {:ok, row}} ->
          case Map.fetch!(row, name) do
            %{state: :unused} -> false
            %{state: :observed, visibility: :verified, cuts: cuts} -> :failed in cuts
            _ -> true
          end

        {_, {:error, _}} ->
          true
      end)

  defp degraded_evidence(summary) do
    cond do
      summary.error_count > 0 and summary.backend_failed_count + summary.queue_failed_count > 0 ->
        "Known failed work was found, and some source evidence is incomplete."

      summary.error_count > 0 ->
        "#{summary.error_count} schema #{if summary.error_count == 1, do: "check is", else: "checks are"} unavailable. Any displayed successful observations are partial."

      summary.backend_failed_count > 0 and summary.queue_failed_count > 0 ->
        "#{summary.queue_failed_count} #{plural(summary.queue_failed_count, "sync job")} and #{summary.backend_failed_count} #{plural(summary.backend_failed_count, "Meilisearch task")} failed. Review failed sync work; search documents may be out of date."

      summary.backend_failed_count > 0 ->
        "Review the failed Meilisearch tasks. Some search documents may be missing or out of date."

      true ->
        "Review failed sync work before retrying. Some search documents may be missing or out of date."
    end
  end

  defp operator_mix_guide_path do
    Path.expand("../../../guides/operator-mix-tasks.md", __DIR__)
  end

  defp maybe_append_mix_status(checks) do
    path = operator_mix_guide_path()

    if File.exists?(path) and String.contains?(File.read!(path), "mix scrypath.status") do
      checks ++
        [
          %{
            text: "Snapshot a schema from the CLI when you need raw sync_status output.",
            mix: "mix scrypath.status"
          }
        ]
    else
      checks
    end
  end
end
