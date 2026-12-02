defmodule Scrypath.CLI.OperatorTask do
  @moduledoc false

  alias Scrypath.Meilisearch.Tasks
  alias Scrypath.Operator.FailedWork
  alias Scrypath.Operator.ReasonClassCounts
  alias Scrypath.Operator.Reconcile
  alias Scrypath.Operator.RecoveryAction
  alias Scrypath.Operator.State
  alias Scrypath.Operator.Status

  # Ends a partial-history line when none of the printed lists was cut.
  @status_lists_complete "; pending and failed lists are complete"
  @failed_list_complete "; every failed task was read"

  @runtime_keys [
    :backend,
    :sync_mode,
    :index_prefix,
    :meilisearch_url,
    :meilisearch_api_key,
    :oban,
    :oban_queue,
    :oban_max_attempts,
    :repo,
    :otp_app
  ]

  @common_switches [
    backend: :string,
    sync_mode: :string,
    index_prefix: :string,
    meilisearch_url: :string,
    meilisearch_api_key: :string,
    oban: :string,
    oban_queue: :string,
    oban_max_attempts: :integer,
    repo: :string,
    otp_app: :string,
    task_history_limit: :integer
  ]

  def parse!(args, extra_switches \\ []) do
    {opts, argv, invalid} = OptionParser.parse(args, strict: @common_switches ++ extra_switches)

    case invalid do
      [] -> {opts, argv}
      _ -> Mix.raise("invalid options: #{Enum.map_join(invalid, ", ", &format_invalid_opt/1)}")
    end
  end

  def schema_from_argv!([schema_name]), do: resolve_module!(schema_name)

  def schema_from_argv!(_argv) do
    Mix.raise("expected one schema module argument, for example `SearchablePost`")
  end

  def runtime_opts(opts) do
    opts
    |> Keyword.take(@runtime_keys)
    |> Enum.map(fn
      {:backend, value} -> {:backend, normalize_backend!(value)}
      {:sync_mode, value} -> {:sync_mode, normalize_sync_mode!(value)}
      {:oban, value} -> {:oban, resolve_module!(value)}
      {:repo, value} -> {:repo, resolve_module!(value)}
      {:otp_app, value} -> {:otp_app, normalize_otp_app!(value)}
      {:oban_queue, value} -> {:oban_queue, normalize_existing_atom!(value, :oban_queue)}
      pair -> pair
    end)
  end

  @backfill_keys [
    :backend,
    :repo,
    :batch_size,
    :index_prefix,
    :meilisearch_url,
    :meilisearch_api_key,
    :meilisearch_client,
    :req_options,
    :inline_poll_interval,
    :inline_timeout
  ]

  # The options a backfill accepts, taken from the resolved runtime options. The resolved list
  # also carries queue and Oban settings that the backfill schema rejects. The backfill's own
  # sync mode applies.
  @doc false
  def backfill_opts(resolved_opts, batch_size) do
    resolved_opts
    |> Keyword.put(:batch_size, batch_size)
    |> Keyword.take(@backfill_keys)
    |> Enum.reject(fn {_key, value} -> is_nil(value) end)
  end

  # `--batch-size` for a backfill: required, and a positive integer. Stops before any read.
  @doc false
  def batch_size!(opts) do
    case Keyword.get(opts, :batch_size) do
      nil ->
        Mix.raise("a backfill needs `--batch-size <positive integer>`")

      size when is_integer(size) and size > 0 ->
        size

      other ->
        Mix.raise("`--batch-size` must be a positive integer, got #{inspect(other)}")
    end
  end

  def target_index_opt(opts) do
    case Keyword.get(opts, :target_index) do
      nil -> []
      value -> [target_index: value]
    end
  end

  def task_history_opt(opts) do
    case Keyword.get(opts, :task_history_limit) do
      nil -> []
      limit when is_integer(limit) and limit > 0 -> [task_history_limit: limit]
      _ -> Mix.raise("task_history_limit must be a positive integer")
    end
  end

  def test_operator_opts do
    if Mix.env() == :test do
      Application.get_env(:scrypath, :operator_task_test_opts, [])
    else
      []
    end
  end

  def id!(opts) do
    case Keyword.get(opts, :id) do
      nil -> Mix.raise("`--id` is required for this command")
      value -> value
    end
  end

  def action!(opts) do
    case Keyword.get(opts, :action) do
      "retry" -> :retry
      "backfill" -> :backfill
      "reindex" -> :reindex
      nil -> Mix.raise("`--action` must be one of retry, backfill, or reindex")
      other -> Mix.raise("unsupported action #{inspect(other)}")
    end
  end

  # An id is unique only within its source: a Meilisearch task and an Oban job can share
  # one. Among the rows with the id, the retryable one is the one a retry can act on.
  def find_failed_work!(failed_work, id, queue \\ nil) do
    matches = Enum.filter(failed_work, &(to_string(&1.id) == to_string(id)))

    case Enum.filter(matches, & &1.retryable?) do
      [work] ->
        work

      [] ->
        List.first(matches) ||
          Mix.raise("no failed work found for id #{id}#{unread_queue_note(queue)}")

      several ->
        Mix.raise(
          "failed work id #{id} is retryable from more than one source: " <>
            "#{Enum.map_join(several, ", ", & &1.source)}; nothing was retried"
        )
    end
  end

  def retry_action_from_report!(%Reconcile{} = report, id) do
    report.failed_work
    |> find_failed_work!(id, report.status.queue)
    |> FailedWork.recovery_action()
    |> case do
      %RecoveryAction{} = action -> action
      nil -> Mix.raise("failed work #{id} does not expose a retry action")
    end
  end

  def repair_action_from_report!(%Reconcile{} = report, kind)
      when kind in [:backfill, :reindex] do
    case Enum.find(report.actions, &(&1.kind == kind)) do
      %RecoveryAction{} = action -> action
      nil -> Mix.raise("no #{kind} action is available for this report")
    end
  end

  @doc false
  # The `history_limit:` the renderers print, for the options a task reads history with.
  def history_limit_opt(operator_opts), do: [history_limit: Tasks.history_limit(operator_opts)]

  def render_status(%Status{} = status, opts \\ []) do
    ([
       "Schema: #{inspect(status.schema)}",
       "Mode: #{status.mode}",
       "Index: #{status.index}",
       "Backend pending: #{list_count(status.backend, :pending)}",
       "Backend failed: #{list_count(status.backend, :failed)}",
       "Backend last succeeded: #{format_state(status.backend.last_succeeded)}",
       backend_history_line(status.backend, opts, @status_lists_complete)
     ] ++ queue_status_lines(status))
    |> Enum.join("\n")
  end

  def render_failed_work(schema, failed_work, opts \\ []) do
    include_summary? = Keyword.get(opts, :include_class_summary, true)
    backend = Keyword.get(opts, :backend, %{})
    queue = Keyword.get(opts, :queue)

    header =
      [
        "Schema: #{inspect(schema)}",
        "Failed work: #{failed_work_count(failed_work, backend, queue)}",
        backend_history_line(backend, opts, @failed_list_complete)
      ] ++ queue_observation_lines(queue)

    rollup =
      if include_summary? and failed_work != [] do
        format_reason_class_counts_lines(FailedWork.reason_class_counts(failed_work))
      else
        []
      end

    details =
      Enum.map(failed_work, fn work ->
        "- id=#{work.id} source=#{work.source} state=#{work.state} operation=#{work.operation} retryable=#{yes_no(work.retryable?)} reason_class=#{format_reason_class(work.reason_class)} reason=#{work.reason || "n/a"}"
      end)

    Enum.join(header ++ rollup ++ details, "\n")
  end

  @doc false
  def failed_work_cli_json(schema, failed_work, backend, queue) when is_list(failed_work) do
    failed_work
    |> failed_work_public_map(schema, backend, queue)
    |> Jason.encode!()
  end

  defp failed_work_public_map(failed_work, schema, backend, queue) do
    counts = FailedWork.reason_class_counts(failed_work)

    %{
      "schema" => inspect(schema),
      "entries" => Enum.map(failed_work, &failed_work_entry_public/1),
      "counts" => %{
        "version" => counts.version,
        "total" => counts.total,
        "by_class" => reason_class_counts_to_string_map(counts)
      },
      "backend" => backend_public_map(backend),
      "queue" => queue_public_map(queue)
    }
  end

  defp backend_public_map(backend) do
    %{
      "truncated" => backend.truncated?,
      "truncated_lists" => Enum.map(backend.truncated_lists, &Atom.to_string/1)
    }
  end

  defp queue_public_map(queue) do
    %{
      "observed" => queue.observed?,
      "not_observed_reason" =>
        if(queue.not_observed_reason, do: Atom.to_string(queue.not_observed_reason)),
      "truncated" => queue.truncated?,
      "truncated_lists" => Enum.map(queue.truncated_lists, &Atom.to_string/1)
    }
  end

  defp failed_work_entry_public(work) do
    %{
      "id" => work.id,
      "reason_class" => format_reason_class(work.reason_class),
      "source" => work.source |> to_string(),
      "state" => work.state |> to_string(),
      "operation" => work.operation |> to_string(),
      "retryable" => work.retryable?
    }
  end

  defp reason_class_counts_to_string_map(%ReasonClassCounts{by_class: bc}) do
    Map.new(
      [:transport, :validation, :backend_rejected, :queue_exhausted, :unknown],
      fn k -> {Atom.to_string(k), Map.fetch!(bc, k)} end
    )
  end

  defp format_reason_class_counts_lines(%ReasonClassCounts{} = counts) do
    line =
      [:transport, :validation, :backend_rejected, :queue_exhausted, :unknown]
      |> Enum.map_join(", ", fn k -> "#{k}=#{Map.fetch!(counts.by_class, k)}" end)

    ["Failed work by class:", "  #{line}"]
  end

  defp format_reason_class(nil), do: "unknown"
  defp format_reason_class(atom) when is_atom(atom), do: Atom.to_string(atom)

  def render_retry_result(id, result) do
    [
      "Retried failed work #{id}",
      "Status: #{Map.get(result, :status, "unknown")}",
      "Mode: #{Map.get(result, :mode, "unknown")}",
      "Reference: #{format_reference(result)}"
    ]
    |> Enum.join("\n")
  end

  def render_reconcile_report(%Reconcile{} = report, opts \\ []) do
    retry_ids =
      report.failed_work
      |> Enum.filter(&match?(%RecoveryAction{}, FailedWork.recovery_action(&1)))
      |> Enum.map(&to_string(&1.id))

    actions =
      [
        if(retry_ids == [], do: nil, else: "retry(ids=#{Enum.join(retry_ids, ",")})"),
        if(Enum.any?(report.actions, &(&1.kind == :backfill)), do: "backfill", else: nil),
        if(Enum.any?(report.actions, &(&1.kind == :reindex)), do: "reindex", else: nil)
      ]
      |> Enum.reject(&is_nil/1)

    rollup = format_reason_class_counts_lines(report.failed_work_counts)

    ([
       "Schema: #{inspect(report.schema)}",
       "Mode: #{report.mode}",
       "Index: #{report.index}",
       "Drift signals: #{format_list(report.drift_signals)}",
       reconcile_failed_work_line(report),
       backend_history_line(report.status.backend, opts, @status_lists_complete)
     ] ++
       queue_observation_lines(report.status.queue) ++
       rollup ++
       [
         "Recommended actions: #{format_list(actions)}",
         "Reindex live index: #{report.reindex.live_index}",
         "Reindex target index: #{report.reindex.target_index}",
         "Reindex task state: #{report.reindex.task_state}",
         "Reindex cutover: #{report.reindex.cutover}"
       ])
    |> Enum.join("\n")
  end

  def render_action_result(action, result) do
    [
      "Applied action: #{action}",
      "Status: #{Map.get(result, :status, "unknown")}",
      "Mode: #{Map.get(result, :mode, "unknown")}",
      "Reference: #{format_reference(result)}"
    ]
    |> Enum.join("\n")
  end

  @spec error!(String.t(), term()) :: no_return()
  def error!(task_name, reason) do
    Mix.raise("#{task_name} failed: #{format_reason(reason)}")
  end

  defp resolve_module!(name) do
    module =
      name
      |> String.split(".")
      |> Enum.reject(&(&1 == "Elixir"))
      |> Module.concat()

    if Code.ensure_loaded?(module) do
      module
    else
      Mix.raise("module #{name} is not available")
    end
  end

  defp normalize_otp_app!(value) do
    String.to_existing_atom(value)
  rescue
    ArgumentError -> Mix.raise("otp_app must be an existing atom name, got #{inspect(value)}")
  end

  defp normalize_backend!("meilisearch"), do: Scrypath.Meilisearch
  defp normalize_backend!(value), do: resolve_module!(value)

  defp normalize_sync_mode!("inline"), do: :inline
  defp normalize_sync_mode!("manual"), do: :manual
  defp normalize_sync_mode!("oban"), do: :oban
  defp normalize_sync_mode!(value), do: Mix.raise("unsupported sync mode #{inspect(value)}")

  defp normalize_existing_atom!(value, key) do
    String.to_existing_atom(value)
  rescue
    ArgumentError ->
      Mix.raise("#{key} must reference an existing atom, got #{inspect(value)}")
  end

  defp format_invalid_opt({name, value}), do: "#{name}=#{value}"

  defp format_state(nil), do: "none"

  defp format_state(%State{} = state) do
    suffix =
      case state.at do
        %DateTime{} = at -> " at #{DateTime.to_iso8601(at)}"
        _ -> ""
      end

    "#{state.source}:#{state.id} (#{state.state})#{suffix}"
  end

  defp format_reference(result) do
    metadata =
      case result do
        %{metadata: metadata} -> metadata
        _ -> %{}
      end

    case Map.get(metadata, :index) do
      nil -> "n/a"
      index -> index
    end
  end

  # In `:oban` mode the four queue values are unknown when the queue was not read: a zero
  # would say there is nothing there.
  defp queue_status_lines(%Status{mode: :oban, queue: %{observed?: false} = queue}) do
    [
      queue_observed_line(queue),
      "Queue pending: unknown",
      "Queue retrying: unknown",
      "Queue failed: unknown",
      "Queue last succeeded: unknown"
    ]
  end

  defp queue_status_lines(%Status{mode: mode, queue: queue}) do
    [
      queue_observed_line(queue),
      "Queue pending: #{list_count(queue, :pending)}",
      "Queue retrying: #{list_count(queue, :retrying)}",
      "Queue failed: #{list_count(queue, :failed)}",
      "Queue last succeeded: #{format_queue_success(queue)}"
    ] ++ if(mode == :oban, do: queue_history_lines(queue), else: [])
  end

  # Nothing is added for `:inline` and `:manual`, which do not use the queue.
  defp queue_observation_lines(nil), do: []
  defp queue_observation_lines(%{not_observed_reason: :sync_mode}), do: []

  defp queue_observation_lines(queue),
    do: [queue_observed_line(queue) | queue_history_lines(queue)]

  defp queue_observed_line(%{observed?: true}), do: "Queue observed: yes"

  defp queue_observed_line(queue),
    do: "Queue observed: no#{reason_suffix(Map.get(queue, :not_observed_reason))}"

  defp queue_history_lines(%{observed?: true} = queue) do
    ["Queue history: #{if Map.get(queue, :truncated?), do: "partial", else: "complete"}"]
  end

  defp queue_history_lines(_queue), do: []

  # A cut list holds only the newest entries, so its length is a lower bound.
  defp list_count(section, list) do
    count = length(Map.fetch!(section, list))
    if list in Map.get(section, :truncated_lists, []), do: "#{count}+", else: "#{count}"
  end

  # Failed work comes from the failed Meilisearch tasks and from the failed and retrying
  # queue jobs, so a cut in any of those makes the count a lower bound.
  defp failed_work_count(failed_work, backend, queue) do
    cut? =
      :failed in Map.get(backend, :truncated_lists, []) or
        Enum.any?([:failed, :retrying], &(&1 in Map.get(queue || %{}, :truncated_lists, [])))

    if cut?, do: "#{length(failed_work)}+", else: "#{length(failed_work)}"
  end

  defp reconcile_failed_work_line(%Reconcile{} = report) do
    count = failed_work_count(report.failed_work, report.status.backend, report.status.queue)

    if String.ends_with?(count, "+"),
      do: "Failed work: #{count}",
      else: "Failed work count: #{count}"
  end

  # Printed every time, so that a script can rely on it. A partial history is normal on a
  # busy index.
  defp backend_history_line(backend, opts, complete_note) do
    if Map.get(backend, :truncated?, false) do
      limit = Keyword.get_lazy(opts, :history_limit, fn -> Tasks.history_limit([]) end)
      note = if Map.get(backend, :truncated_lists, []) == [], do: complete_note, else: ""

      "Backend history: partial (read the newest #{limit} tasks of each status)#{note}"
    else
      "Backend history: complete"
    end
  end

  # With a partial history, no success found does not mean there was none.
  defp format_queue_success(%{last_succeeded: nil, truncated?: true}), do: "unknown"
  defp format_queue_success(queue), do: format_state(queue.last_succeeded)

  defp unread_queue_note(%{observed?: false} = queue) do
    case Map.get(queue, :not_observed_reason) do
      :sync_mode -> ""
      reason -> "; the Oban queue was not observed#{reason_suffix(reason)}"
    end
  end

  defp unread_queue_note(_queue), do: ""

  defp reason_suffix(reason) when reason in [nil, :sync_mode], do: ""
  defp reason_suffix(reason), do: " (#{queue_reason_text(reason)})"

  defp queue_reason_text(:no_running_instance), do: "no running Oban instance"
  defp queue_reason_text(:unsupported_engine), do: "unsupported Oban engine"
  defp queue_reason_text(:oban_not_available), do: "Oban is not available"
  defp queue_reason_text(reason), do: to_string(reason)

  defp format_reason(:index_not_found), do: "index not found"

  defp format_reason({:task_history_not_visible, %{index_uid: uid}}) do
    "the API key cannot see the task history of index #{uid}; " <>
      "use a key whose indexes include it"
  end

  defp format_reason({:oban_queue_not_observed, reason}),
    do: "the Oban queue was not read#{reason_suffix(reason)}"

  defp format_reason({:oban_queue_read_failed, %{code: :timeout}}),
    do: "could not read the Oban queue: the read timed out"

  defp format_reason({:oban_queue_read_failed, %{code: code} = info}),
    do: "could not read the Oban queue (#{read_failure_detail(code, Map.get(info, :exception))})"

  defp format_reason(reason) when is_atom(reason), do: Atom.to_string(reason)
  defp format_reason(reason) when is_binary(reason), do: reason
  defp format_reason(reason), do: inspect(reason)

  # A code or an exception name, never an exception message.
  defp read_failure_detail(nil, nil), do: "unknown error"
  defp read_failure_detail(nil, exception), do: inspect(exception)
  defp read_failure_detail(code, _exception), do: to_string(code)

  defp format_list([]), do: "none"
  defp format_list(values), do: Enum.join(values, ", ")

  defp yes_no(true), do: "yes"
  defp yes_no(false), do: "no"
end
