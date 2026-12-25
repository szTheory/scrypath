defmodule ScrypathOpsWeb.Components.SearchHealth do
  @moduledoc """
  Function components for the Search health page (`ScrypathOpsWeb.PostureLive`).

  The LiveView and the component catalog (`scrypath_ops/storybook`) both call these, so a story
  renders the same markup the page does. They are pure: no socket, flash or authorization reads,
  and no clock. The posture comes in as a `%ScrypathOps.Posture{}` built by
  `ScrypathOps.Posture.build/3`, which is what lets a story build one with no process running.

  Three levels, smallest first: `health_verdict/1` (the answer at the top), `health_schema_row/1`
  (one schema's card) and `screen/1` (the whole page inside the operator shell).
  """
  use Phoenix.Component
  import ScrypathOpsWeb.OpsUi

  alias ScrypathOps.OperatorSelection
  alias ScrypathOps.Posture
  alias ScrypathOpsWeb.Layouts

  # The verdict follows the worst row. A posture with a setup problem (no schemas, or no backend)
  # shows the matching configuration empty state instead.
  @doc "The answer at the top of Search health: the verdict."
  attr(:summary, Posture, required: true, doc: "The health summary the page shows.")

  def health_verdict(%{summary: %Posture{state: :unconfigured}} = assigns) do
    ~H"""
    <.ops_config_empty kind={:no_schemas} class="mt-ops-4" />
    """
  end

  def health_verdict(%{summary: %Posture{state: :missing_backend}} = assigns) do
    ~H"""
    <.ops_config_empty kind={:missing_backend} class="mt-ops-4" />
    """
  end

  def health_verdict(assigns) do
    ~H"""
    <section aria-labelledby="posture-summary-heading" class="space-y-ops-4">
      <h2 id="posture-summary-heading" class="sr-only">Search health summary</h2>
      <.ops_verdict
        kind={Posture.verdict_kind(@summary.rows)}
        status={Posture.worst_status(@summary.rows)}
        class="ops-posture-verdict"
        headline={@summary.headline}
      >
        {@summary.evidence}
      </.ops_verdict>
    </section>
    """
  end

  # Content: its status word, a link to its failed sync work when it has any, and one progress line
  # through Queue, Meilisearch and Last succeeded. A row that could not be checked renders its
  # error variant, with the last observations retained from the posture.
  @doc "One schema's health row: its status, failed-work link and sync progress line."
  attr(:row, :any,
    required: true,
    doc: "One schema and its status, or the error that stopped it being checked."
  )

  attr(:summary, Posture, required: true, doc: "The health summary this schema belongs to.")
  attr(:mount_path, :string, required: true)
  attr(:recovery_mount_path, :string, default: nil)

  attr(:now, DateTime,
    required: true,
    doc: "The moment the page treats as now. Times are measured from it."
  )

  def health_schema_row(%{row: {mod, {:ok, status} = result}} = assigns) do
    assigns =
      assign(assigns,
        mod: mod,
        status: status,
        result: result,
        success: last_success(status, assigns.now),
        queue_detail: queue_detail(status),
        backend_detail: backend_detail(status)
      )

    ~H"""
    <article
      data-testid="posture-row"
      id={"posture-#{inspect(@mod)}"}
      aria-labelledby={"posture-title-#{inspect(@mod)}"}
      class="ops-schema-signal-card"
    >
      <div class="ops-schema-signal-card__header">
        <div class="min-w-0">
          <h3
            id={"posture-title-#{inspect(@mod)}"}
            class="text-ops-h3 font-semibold text-base-content"
            title={inspect(@mod)}
            data-ops-identity
          >
            {@mod |> Module.split() |> List.last()} schema
          </h3>
          <dl class="ops-schema-identifiers">
            <div>
              <dt>Schema module</dt>
              <dd>
                <.ops_inline_code>{inspect(@mod)}</.ops_inline_code>
              </dd>
            </div>
            <div>
              <dt>Meilisearch index</dt>
              <dd>
                <.ops_inline_code>{@status.index}</.ops_inline_code>
              </dd>
            </div>
          </dl>
        </div>
        <div class="ops-schema-signal-card__badges">
          <.row_status_word status={Posture.row_status(@result)} />
          <.link
            :if={failed_work_present?(@status)}
            navigate={
              OperatorSelection.path(@recovery_mount_path || @mount_path, "failed-sync", @mod)
            }
            class="ops-text-action"
            data-testid="posture-failed-sync-link"
          >
            Review failed sync work <span aria-hidden="true">→</span>
          </.link>
        </div>
      </div>

      <ol
        class="ops-progress"
        role="list"
        data-testid="posture-progress"
        aria-label={"Sync progress for #{inspect(@mod)}"}
      >
        <li
          class="ops-progress__step"
          data-step="queue"
          data-reached={to_string(source_reached?(@status.queue))}
          data-tone={progress_tone(@status, @result, :queue)}
        >
          <.ops_slash_bar
            marker={if source_reached?(@status.queue), do: :filled, else: :hollow}
            class="ops-progress__marker"
          />
          <span class="ops-progress__text">
            <span class="ops-progress__label">Queue</span>
            <%= case @queue_detail do %>
              <% nil -> %>
              <% {:text, text} -> %>
                <span class="ops-progress__detail">{text}</span>
              <% {:condition, word} -> %>
                <span class="ops-progress__detail"><.ops_condition word={word} /></span>
            <% end %>
          </span>
        </li>
        <li
          class="ops-progress__step"
          data-step="meilisearch"
          data-reached={to_string(source_reached?(@status.backend))}
          data-next-reached={to_string(not is_nil(@success))}
          data-tone={progress_tone(@status, @result, :backend)}
        >
          <.ops_slash_bar
            marker={if source_reached?(@status.backend), do: :filled, else: :hollow}
            class="ops-progress__marker"
          />
          <span class="ops-progress__text">
            <span class="ops-progress__label">Meilisearch</span>
            <span :if={@backend_detail} class="ops-progress__detail">{@backend_detail}</span>
          </span>
        </li>
        <li
          class="ops-progress__step"
          data-step="last-succeeded"
          data-reached={to_string(not is_nil(@success))}
        >
          <.ops_slash_bar
            marker={if @success, do: :filled, else: :hollow}
            class="ops-progress__marker"
          />
          <span class="ops-progress__text">
            <span class="ops-progress__label">Last succeeded</span>
            <span class="ops-progress__detail">
              <.ops_time
                id={"posture-progress-time-#{inspect(@mod)}"}
                dt={@success && state_at(@success.state)}
                source_iso={@success && state_source_iso(@success.state)}
                snapshot_at={(@success && @success.snapshot_at) || @now}
                state_text={success_state_text(@success)}
                operational
              />
            </span>
          </span>
        </li>
      </ol>
      <div
        :for={source <- [:backend, :queue]}
        :if={source_missing?(Map.fetch!(@status, source))}
        class="mt-ops-2 text-ops-sm"
      >
        <span :if={Map.fetch!(@status, source).state in [:error, :unread]}>
          <.ops_condition word="Not observed" /> {source_gap(source, Map.fetch!(@status, source))}
        </span>
        <p :if={is_nil(source_ref(@summary, @mod, source))}>No successful observation recorded.</p>
        <div :if={source_ref(@summary, @mod, source)}>
          <span>{source_last_success_label(source)}:</span>
          <.ops_time
            id={"posture-time-partial-#{source}-#{inspect(@mod)}"}
            dt={retained_state_at(@summary, @mod, source)}
            source_iso={retained_source_iso(@summary, @mod, source)}
            snapshot_at={retained_snapshot_at(@summary, @mod, source) || @now}
            state_text={retained_state_text(@summary, @mod, source)}
            retained_text={retained_evidence_text(@summary, @mod, source)}
            operational
          />
        </div>
        <p :if={retained_failed_count(@summary, @mod, source) > 0}>
          Historical failures: {retained_count_text(@summary, @mod, source)}.
        </p>
        <p :if={partial_failure_text(@summary, @mod, source)}>
          {partial_failure_text(@summary, @mod, source)}
        </p>
      </div>
      <p
        :for={source <- [:backend, :queue]}
        :if={Map.fetch!(@status, source).success_cuts != []}
        class="mt-ops-2 text-ops-sm"
      >
        {source_name(source)} success history is partial.
      </p>
      <p class="ops-search-query-hint">
        <.ops_help_link href={"#{@mount_path}/help#sync"}>About sync stages</.ops_help_link>
      </p>
    </article>
    """
  end

  def health_schema_row(%{row: {mod, {:error, reason} = result}} = assigns) do
    assigns = assign(assigns, mod: mod, reason: reason, result: result)

    ~H"""
    <article
      data-testid="posture-row"
      id={"posture-#{inspect(@mod)}"}
      aria-labelledby={"posture-title-#{inspect(@mod)}"}
      class="ops-schema-signal-card"
    >
      <div class="ops-schema-signal-card__header">
        <div class="min-w-0">
          <h3
            id={"posture-title-#{inspect(@mod)}"}
            class="text-ops-h3 font-semibold text-base-content"
            title={inspect(@mod)}
            data-ops-identity
          >
            {@mod |> Module.split() |> List.last()} schema
          </h3>
          <p class="mt-ops-1 break-all text-ops-sm ops-muted">{inspect(@mod)}</p>
        </div>
        <div class="ops-schema-signal-card__badges">
          <.row_status_word status={Posture.row_status(@result)} />
        </div>
      </div>
      <p class="mt-ops-2 text-ops-body" data-testid="posture-row-error">
        Search health could not be checked: {fetch_error_copy(@reason)} Refresh health to try again.
      </p>
      <dl class="ops-signal-metrics ops-signal-metrics--retained mt-ops-2">
        <div :for={source <- [:backend, :queue]}>
          <dt>{source_last_success_label(source)}</dt>
          <dd>
            <%= if retained_unread_queue?(@summary, @mod, source) do %>
              Queue <.ops_condition word="Not observed" />
            <% else %>
              <.ops_time
                id={"posture-time-retained-#{source}-#{inspect(@mod)}"}
                dt={retained_state_at(@summary, @mod, source)}
                source_iso={retained_source_iso(@summary, @mod, source)}
                snapshot_at={retained_snapshot_at(@summary, @mod, source) || @now}
                state_text={retained_state_text(@summary, @mod, source)}
                retained_text={retained_evidence_text(@summary, @mod, source)}
                operational
              />
            <% end %>
            <span :if={retained_failed_count(@summary, @mod, source) > 0}>
              Historical failures: {retained_count_text(@summary, @mod, source)}.
            </span>
            <p :if={partial_failure_text(@summary, @mod, source)}>
              {partial_failure_text(@summary, @mod, source)}
            </p>
          </dd>
        </div>
      </dl>
    </article>
    """
  end

  # `rows` are the ranked rows the page was loaded with (see `ScrypathOps.Posture.sort_by_urgency/1`);
  # this component never sorts, so a card does not jump while an operator reads it. The Phase 173
  # fixture controls arrive through the `fixture_controls` slot, which the LiveView fills only for its
  # fixture route.
  @doc "The whole Search health page, with the app's header, the verdict and one card per schema."
  attr(:mount_path, :string, required: true)
  attr(:recovery_mount_path, :string, default: nil)
  attr(:flash, :map, required: true)
  attr(:shell, :atom, default: :ops)
  attr(:page_title, :string, default: "Search health")
  attr(:summary, Posture, required: true, doc: "The health summary the page shows.")

  attr(:rows, :list,
    required: true,
    doc: "One entry per schema, most urgent first."
  )

  attr(:now, DateTime,
    required: true,
    doc: "The moment the page treats as now. Times are measured from it."
  )

  attr(:refresh_disabled, :boolean, default: false)
  attr(:auto_refresh, :boolean, default: false)
  slot(:fixture_controls, doc: "Optional sample-data selector, shown under the breadcrumb.")

  def screen(assigns) do
    ~H"""
    <Layouts.app
      mount_path={@mount_path}
      flash={@flash}
      shell={@shell}
      page_title={@page_title}
      ops_main_width={:wide}
    >
      <.ops_toolbar class="items-end gap-ops-4">
        <.ops_page_header
          title="Search health"
          subtitle="Find sync failures and pending work by schema."
        />
        <.ops_refresh_control
          id="search-health-refresh"
          checked_at={@now}
          disabled={@refresh_disabled}
          phx-click="refresh"
          aria_label="Refresh search health"
        />
      </.ops_toolbar>

      <.ops_trail current={:posture} />

      {render_slot(@fixture_controls)}

      <.health_verdict summary={@summary} />

      <p :if={@auto_refresh} class="mt-ops-2 text-ops-body ops-muted">
        Auto-refresh is not enabled by default; only manual refresh runs in this build.
      </p>

      <section
        :if={@summary.state in [:ok, :degraded]}
        class="ops-schema-signal-list"
        aria-label="Per-schema search health"
      >
        <.health_schema_row
          :for={row <- @rows}
          row={row}
          summary={@summary}
          mount_path={@mount_path}
          recovery_mount_path={@recovery_mount_path}
          now={@now}
        />
      </section>
    </Layouts.app>
    """
  end

  # One status word per row: the most urgent sync status, or a condition word when the row could not be
  # observed. Never an icon beside a condition, never a status for a missing observation.
  defp row_status_word(%{status: {:condition, word}} = assigns) do
    assigns = assign(assigns, :word, word)

    ~H"""
    <.ops_condition word={@word} />
    """
  end

  defp row_status_word(assigns) do
    ~H"""
    <.ops_sync_status status={@status} />
    """
  end

  defp source_reached?(source),
    do: source.state == :observed and source.visibility == :verified and source.cuts == []

  defp source_name(:backend), do: "Meilisearch"
  defp source_name(:queue), do: "Queue"

  defp source_gap(:backend, %{history_hidden?: true}),
    do: "This key cannot read the index's task history."

  defp source_gap(:backend, %{state: :error}), do: "Could not connect to the search backend."

  defp source_gap(:backend, _),
    do: "Meilisearch task history could not be verified. Check access."

  defp source_gap(:queue, %{state: :error}), do: "Could not read the Oban queue."
  defp source_gap(:queue, _), do: "The Oban queue was not read."

  defp source_counts(source) do
    if source.counts do
      [:pending, :retrying, :failed]
      |> Enum.filter(&(source.counts[&1] > 0 or &1 in source.cuts))
      |> Enum.map_join(", ", fn category ->
        prefix = if category in source.cuts, do: "at least ", else: ""
        "#{prefix}#{source.counts[category]} #{category}"
      end)
    else
      ""
    end
  end

  defp queue_detail(%{queue: %{state: :unused}}), do: {:condition, "Queue not used"}

  defp queue_detail(%{queue: %{state: state}}) when state in [:error, :unread],
    do: {:condition, "Not observed"}

  defp queue_detail(%{queue: source}) do
    case source_counts(source) do
      "" -> nil
      text -> {:text, text}
    end
  end

  defp backend_detail(%{backend: source}) do
    text = source_counts(source)

    cond do
      source.state == :error -> nil
      source.visibility != :verified -> source_gap(:backend, source)
      text != "" -> text
      true -> nil
    end
  end

  defp queue_waiting?(status), do: source_counts(status.queue) != ""
  defp backend_waiting?(status), do: source_counts(status.backend) != ""
  defp progress_tone(status, result, :queue), do: if(queue_waiting?(status), do: row_tone(result))

  defp progress_tone(status, result, :backend),
    do: if(backend_waiting?(status), do: row_tone(result))

  defp row_tone(result) do
    case Posture.row_status(result) do
      status when status in [:failed, :retrying, :pending] -> status
      _other -> nil
    end
  end

  # The progress line's last step: the backend's most recent success, falling back to the queue's
  # when the backend has none, with the snapshot the source that produced it was checked at. The
  # backend was read for every row here; the queue only counts when it was read. A success whose
  # time could not be read is still a success, so `ops_time` says why it has no time.
  defp last_success(status, now) do
    sections =
      [
        {:backend, status.backend}
        | if(status.queue.state == :observed, do: [{:queue, status.queue}], else: [])
      ]

    Enum.find_value(sections, fn {_source, section} ->
      case section.last_succeeded do
        %Scrypath.Operator.State{} = state ->
          %{state: state, snapshot_at: now}

        _none ->
          nil
      end
    end)
  end

  defp success_state_text(nil), do: "No completed task in available history"
  defp success_state_text(%{state: state}), do: time_state_text(state)

  defp failed_work_present?(status) do
    (get_in(status, [:backend, :counts, :failed]) || 0) > 0 or
      (get_in(status, [:queue, :counts, :failed]) || 0) > 0
  end

  defp state_at(%Scrypath.Operator.State{at: at}), do: at
  defp state_at(_state), do: nil

  defp state_source_iso(%Scrypath.Operator.State{metadata: metadata}),
    do: Map.get(metadata, :source_iso)

  defp state_source_iso(_state), do: nil

  defp time_state_text(nil), do: "No completed task in available history"
  defp time_state_text(%Scrypath.Operator.State{at: nil}), do: "Completion time unavailable"
  defp time_state_text(%Scrypath.Operator.State{}), do: ""

  defp source_last_success_label(:backend), do: "Meilisearch last succeeded"
  defp source_last_success_label(:queue), do: "Queue last succeeded"

  defp source_ref(%Posture{last_success_refs: refs}, schema, source) do
    case get_in(refs, [schema, source]) do
      %{retained?: false} -> nil
      ref -> ref
    end
  end

  defp source_ref(_summary, _schema, _source), do: nil

  # The last check that read this row did not read its Oban queue, so there is no queue
  # evidence to retain.
  defp retained_unread_queue?(summary, schema, :queue),
    do: match?(%{unused?: false}, source_ref(summary, schema, :queue))

  defp retained_unread_queue?(_summary, _schema, :backend), do: false

  defp retained_state_at(summary, schema, source) do
    case source_ref(summary, schema, source) do
      %{state: %Scrypath.Operator.State{at: at}} -> at
      _other -> nil
    end
  end

  defp retained_source_iso(summary, schema, source) do
    case source_ref(summary, schema, source) do
      %{state: state} -> state_source_iso(state)
      _other -> nil
    end
  end

  defp retained_snapshot_at(summary, schema, source) do
    case source_ref(summary, schema, source) do
      %{checked_at: checked_at} -> checked_at
      _other -> nil
    end
  end

  defp retained_state_text(summary, schema, source) do
    case source_ref(summary, schema, source) do
      %{unused?: true} -> "Queue not used"
      %{state: state} -> time_state_text(state)
      nil -> "No successful observation recorded."
    end
  end

  defp fetch_error_copy({:http_error, status, _body}) when is_integer(status),
    do: "The search backend returned HTTP #{status}."

  defp fetch_error_copy({:transport_error, _exception}),
    do: "Could not connect to the search backend."

  defp fetch_error_copy({:invalid_task_payload, _details}),
    do: "The search backend returned an invalid task response."

  defp fetch_error_copy({:task_history_not_visible, _details}),
    do: "This key cannot read the index's task history."

  defp fetch_error_copy({:unsupported_operator_backend, _backend}),
    do: "The configured search backend is not supported."

  defp fetch_error_copy({:oban_queue_read_failed, _info}),
    do: "Could not read the Oban queue."

  defp fetch_error_copy({:oban_queue_not_observed, _reason}),
    do: "The Oban queue was not read."

  defp fetch_error_copy(_reason),
    do: "A configured search health source could not be read."

  defp source_missing?(%{state: :observed, visibility: :verified, cuts: cuts}),
    do: :failed in cuts

  defp source_missing?(%{state: :observed}), do: true
  defp source_missing?(%{state: state}), do: state in [:error, :unread]

  defp retained_count_text(summary, schema, source) do
    ref = source_ref(summary, schema, source)
    prefix = if Map.get(ref, :failed_lower_bound, false), do: "at least ", else: ""
    "#{prefix}#{ref.failed_count}"
  end

  defp partial_failure_text(%Posture{partial_failure_refs: refs}, schema, source) do
    case get_in(refs, [schema, source]) do
      %{retained?: true, checked_at: checked_at, failed_count: count} ->
        "Historical failures: at least #{count}, checked #{DateTime.to_iso8601(checked_at)}."

      _ ->
        nil
    end
  end

  defp retained_failed_count(summary, schema, source) do
    case source_ref(summary, schema, source) do
      %{failed_count: count} -> count
      _ -> 0
    end
  end

  defp retained_evidence_text(summary, schema, source) do
    case source_ref(summary, schema, source) do
      %{unused?: true} ->
        "Queue not used."

      %{checked_at: %DateTime{} = checked_at} ->
        checked_iso = checked_at |> DateTime.shift_zone!("Etc/UTC") |> DateTime.to_iso8601()

        "Current observation is incomplete; historical source-local evidence is retained from check #{checked_iso}."

      _other ->
        nil
    end
  end
end
