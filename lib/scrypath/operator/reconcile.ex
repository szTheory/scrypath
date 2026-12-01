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
            {:ok, summarize_reindex(tasks, live_index, target_index)}

          {:error, reason} ->
            {:error, reason}
        end

      _other ->
        {:ok,
         %ReindexVisibility{
           live_index: live_index,
           target_index: target_index,
           observed?: false,
           task_state: :idle,
           cutover: :not_started,
           last_task: nil
         }}
    end
  end

  defp summarize_reindex(tasks, live_index, target_index) do
    last_task =
      tasks
      |> Enum.sort_by(& &1.id, :desc)
      |> List.first()

    %ReindexVisibility{
      live_index: live_index,
      target_index: target_index,
      observed?: tasks != [],
      task_state: reindex_task_state(tasks),
      cutover: reindex_cutover_state(tasks),
      last_task:
        if last_task do
          %{id: last_task.id, state: last_task.state, type: Map.get(last_task.metadata, :type)}
        end
    }
  end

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

  defp reindex_cutover_state(tasks) do
    cond do
      Enum.any?(tasks, &(Map.get(&1.metadata, :type) == "indexSwap" and &1.state == :succeeded)) ->
        :completed

      Enum.any?(tasks, &(Map.get(&1.metadata, :type) == "indexSwap")) ->
        :pending

      true ->
        :not_started
    end
  end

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

    repair_action =
      cond do
        reindex.cutover in [:pending, :completed] or reindex.task_state == :pending ->
          RecoveryAction.new(
            kind: :reindex,
            schema: schema_module,
            backend: Config.fetch_backend!(config),
            mode: Keyword.fetch!(config, :sync_mode),
            operation: :unknown,
            index: reindex.target_index
          )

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
