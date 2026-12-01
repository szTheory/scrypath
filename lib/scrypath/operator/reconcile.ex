defmodule Scrypath.Operator.Reconcile do
  @moduledoc """
  Report-first reconciliation returned by `Scrypath.reconcile_sync/2`.

  A reconcile report combines sync visibility, failed work, drift signals, and
  rebuild visibility before any recovery action is executed. Per-class failed-work
  pileup counts (`failed_work_counts`) use the same taxonomy as `FailedWork` rows
  for triage at a glance.

  A long Meilisearch task history does not fail the report.
  `status.backend.truncated?` says that older tasks were not read; when
  `status.backend.truncated_lists` names `:failed`, `failed_work` may hold only
  the newest failures and `failed_work_counts` may be a lower bound.

  When `include_index_contract_drift: true` is passed in operator options,
  `index_contract_drift` is populated from the same builder as
  `Scrypath.index_contract_drift/2`, adding one live `get_settings` read. If that
  read fails, the entire reconcile returns `{:error, reason}` so operators are
  not shown a false-green report.
  """

  alias Scrypath.Config
  alias Scrypath.Meilisearch.IndexManagement
  alias Scrypath.Meilisearch.Tasks
  alias Scrypath.Operator.FailedWork
  alias Scrypath.Operator.IndexContractDrift
  alias Scrypath.Operator.ReasonClassCounts
  alias Scrypath.Operator.RecoveryAction
  alias Scrypath.Operator.Status

  defmodule ReindexVisibility do
    @moduledoc """
    Reindex visibility embedded in a reconcile report.

    This struct reports the live index, the observed target index, whether
    rebuild task history is visible, the current task state, and cutover
    posture where the backend exposes it.

      * `observed?` — true when the target has task history and both the target
        and the live index could be read, with the time each was created. A
        missing index, a failed read or a missing time leaves it false, and
        `cutover` is then `:not_started`.
      * `task_state` — the tasks queued since the index that now holds the target
        name was created; older history under the same name does not count. When
        `observed?` is false it is `:pending` if a task is still queued and
        `:idle` otherwise.
      * `cutover` — `:completed` when the target index is not newer than the live
        one: it holds the previous data, or it was never newer than what is live.
        `:not_started` when it is newer. Promoting a `:completed` target would put
        older data back.
      * `last_task` — the newest task under the target name.
    """

    @enforce_keys [:live_index, :target_index, :observed?]
    defstruct [:live_index, :target_index, :observed?, :task_state, :cutover, :last_task]

    @type t :: %__MODULE__{
            live_index: String.t(),
            target_index: String.t(),
            observed?: boolean(),
            task_state: :pending | :completed | :failed | :idle | :unknown,
            cutover: :not_started | :pending | :completed,
            last_task: map() | nil
          }
  end

  @enforce_keys [
    :schema,
    :mode,
    :index,
    :status,
    :failed_work,
    :drift_signals,
    :actions,
    :reindex
  ]
  defstruct [
    :schema,
    :mode,
    :index,
    :status,
    :failed_work,
    :drift_signals,
    :actions,
    :reindex,
    :failed_work_counts,
    index_contract_drift: nil
  ]

  @type t :: %__MODULE__{
          schema: module(),
          mode: :inline | :manual | :oban | atom(),
          index: String.t(),
          status: Status.t(),
          failed_work: [FailedWork.t()],
          drift_signals: [atom()],
          actions: [RecoveryAction.t()],
          reindex: ReindexVisibility.t(),
          failed_work_counts: ReasonClassCounts.t(),
          index_contract_drift: IndexContractDrift.Report.t() | nil
        }

  @spec run(module(), keyword(), keyword()) :: {:ok, t()} | {:error, term()}
  def run(schema_module, config, operator_opts) do
    backend = Config.fetch_backend!(config)
    index = backend.index_name(schema_module, config)
    target_index = Keyword.get(operator_opts, :target_index) || "#{index}__reindex"

    include_drift? = Keyword.get(operator_opts, :include_index_contract_drift, false)

    with {:ok, status} <- Status.fetch(schema_module, config, operator_opts),
         {:ok, failed_work} <- FailedWork.list(schema_module, config, operator_opts),
         {:ok, reindex} <- reindex_visibility(config, operator_opts, index, target_index),
         {:ok, drift_report} <- maybe_index_contract_drift(schema_module, config, include_drift?) do
      actions = recommended_actions(schema_module, config, failed_work, reindex)
      failed_work_counts = FailedWork.reason_class_counts(failed_work)

      {:ok,
       %__MODULE__{
         schema: schema_module,
         mode: Keyword.fetch!(config, :sync_mode),
         index: index,
         status: status,
         failed_work: failed_work,
         drift_signals: drift_signals(status, failed_work, reindex),
         actions: actions,
         reindex: reindex,
         failed_work_counts: failed_work_counts,
         index_contract_drift: drift_report
       }}
    end
  end

  defp maybe_index_contract_drift(_schema_module, _config, false), do: {:ok, nil}

  defp maybe_index_contract_drift(schema_module, config, true) do
    IndexContractDrift.build(schema_module, config)
  end

  @spec apply_action(RecoveryAction.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def apply_action(%RecoveryAction{} = action, opts) do
    RecoveryAction.retry(action, opts)
  end

  defp reindex_visibility(config, operator_opts, live_index, target_index) do
    case Config.fetch_backend!(config) do
      Scrypath.Meilisearch ->
        # Visibility depends only on which statuses are present and on the newest uid, so a
        # limit of one task per status gives the same answer at any history size.
        # `task_history_limit` does not apply here, and these reads are not reported as cut.
        target_config =
          config
          |> Keyword.merge(Keyword.take(operator_opts, [:meilisearch_tasks]))
          |> Keyword.put(:task_history_limit, 1)

        case Tasks.list_index_tasks(target_index, target_config) do
          {:ok, tasks} ->
            {:ok, summarize_reindex(tasks, config, live_index, target_index)}

          {:error, reason} ->
            {:error, reason}
        end

      _other ->
        {:ok, unobserved(live_index, target_index, :idle)}
    end
  end

  defp unobserved(live_index, target_index, task_state) do
    %ReindexVisibility{
      live_index: live_index,
      target_index: target_index,
      observed?: false,
      task_state: task_state,
      cutover: :not_started,
      last_task: nil
    }
  end

  # With no task history there is nothing to place in time, so no index is read.
  defp summarize_reindex([], _config, live_index, target_index),
    do: unobserved(live_index, target_index, :idle)

  defp summarize_reindex(tasks, config, live_index, target_index) do
    case index_ages(config, live_index, target_index) do
      {:ok, created_at, not_newer?} ->
        last_task = Enum.max_by(tasks, & &1.id)

        %ReindexVisibility{
          live_index: live_index,
          target_index: target_index,
          observed?: true,
          task_state: tasks |> Enum.filter(&since?(&1, created_at)) |> reindex_task_state(),
          cutover: reindex_cutover_state(tasks, not_newer?),
          last_task: %{
            id: last_task.id,
            state: last_task.state,
            type: Map.get(last_task.metadata, :type)
          }
        }

      :unknown ->
        pending? = reindex_task_state(tasks) == :pending

        unobserved(live_index, target_index, if(pending?, do: :pending, else: :idle))
    end
  end

  # When the prepared index was created, and whether it is no newer than the live one. A
  # missing or unreadable index, or a time that cannot be read, leaves both unknown.
  defp index_ages(config, live_index, target_index) do
    with {:ok, live} <- Scrypath.Meilisearch.get_index(live_index, config),
         {:ok, target} <- Scrypath.Meilisearch.get_index(target_index, config),
         {:ok, not_newer?} <- IndexManagement.not_newer?(target, live),
         {:ok, created_at} <- IndexManagement.timestamp(target["createdAt"]) do
      {:ok, created_at, not_newer?}
    else
      _unknown -> :unknown
    end
  end

  # Task history stays under a name when its index is deleted, and moves with a swap. Only the
  # tasks queued since the index that now holds the name was created describe it. A task whose
  # time cannot be read counts.
  defp since?(task, created_at) do
    case IndexManagement.timestamp(enqueued_at(task.raw)) do
      {:ok, enqueued_at} -> DateTime.compare(enqueued_at, created_at) != :lt
      :unknown -> true
    end
  end

  defp enqueued_at(%{"enqueuedAt" => enqueued_at}), do: enqueued_at
  defp enqueued_at(%{enqueuedAt: enqueued_at}), do: enqueued_at
  defp enqueued_at(_raw), do: nil

  defp reindex_task_state(tasks) do
    cond do
      Enum.any?(tasks, &(&1.state in [:enqueued, :processing])) -> :pending
      Enum.any?(tasks, &(&1.state == :failed)) -> :failed
      Enum.any?(tasks, &(&1.state in [:cancelled, :unknown])) -> :unknown
      tasks == [] -> :idle
      Enum.all?(tasks, &(&1.state == :succeeded)) -> :completed
      true -> :unknown
    end
  end

  # A swap moves each index's creation time with its documents, so a prepared index that is
  # not newer than the live one has been cut over. Meilisearch leaves swap tasks out of a
  # history read by index; one that does show up unfinished still reads as pending.
  defp reindex_cutover_state(tasks, not_newer?) do
    cond do
      Enum.any?(tasks, &unfinished_swap?/1) -> :pending
      not_newer? -> :completed
      true -> :not_started
    end
  end

  defp unfinished_swap?(task),
    do: Map.get(task.metadata, :type) == "indexSwap" and task.state != :succeeded

  defp drift_signals(status, failed_work, reindex) do
    []
    |> maybe_add_signal(status.backend.pending != [], :pending_backend_work)
    |> maybe_add_signal(
      status.queue.pending != [] or status.queue.retrying != [],
      :pending_queue_work
    )
    |> maybe_add_signal(failed_work != [], :failed_sync_work)
    |> maybe_add_signal(reindex.observed?, :reindex_visibility_available)
    |> maybe_add_signal(reindex.task_state == :pending, :reindex_in_progress)
    |> maybe_add_signal(reindex.cutover == :pending, :reindex_cutover_pending)
  end

  defp recommended_actions(schema_module, config, failed_work, reindex) do
    retry_actions =
      failed_work
      |> Enum.map(&FailedWork.recovery_action/1)
      |> Enum.reject(&is_nil/1)

    # A rebuild is never recommended: while one is running, or its cutover is pending, there
    # is nothing to repair, and afterwards failed work is repaired in the live index.
    repair_action =
      cond do
        reindex.task_state == :pending or reindex.cutover == :pending ->
          nil

        failed_work != [] ->
          RecoveryAction.new(
            kind: :backfill,
            schema: schema_module,
            backend: Config.fetch_backend!(config),
            mode: Keyword.fetch!(config, :sync_mode),
            operation: :unknown,
            index: reindex.live_index
          )

        true ->
          nil
      end

    retry_actions ++ List.wrap(repair_action)
  end

  defp maybe_add_signal(signals, true, signal), do: signals ++ [signal]
  defp maybe_add_signal(signals, false, _signal), do: signals
end
