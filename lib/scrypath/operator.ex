defmodule Scrypath.Operator do
  @moduledoc false

  alias Scrypath.Config
  alias Scrypath.Operator.FailedSyncWorkInspection
  alias Scrypath.Operator.FailedWork
  alias Scrypath.Operator.IndexContractDrift
  alias Scrypath.Operator.Reconcile
  alias Scrypath.Operator.RecoveryAction
  alias Scrypath.Operator.Status

  @operator_only_opts [
    :meilisearch_tasks,
    :task_history_limit,
    :oban_jobs,
    :oban_inspector,
    :target_index,
    :reason_class_counts,
    :include_index_contract_drift
  ]

  @spec index_contract_drift(module(), keyword()) ::
          {:ok, IndexContractDrift.Report.t()} | {:error, term()}
  def index_contract_drift(schema_module, opts \\ []) do
    config = Config.resolve!(opts)
    IndexContractDrift.build(schema_module, config)
  end

  @spec sync_status(module(), keyword()) :: {:ok, Status.t()} | {:error, term()}
  def sync_status(schema_module, opts \\ []) do
    {operator_opts, runtime_opts} = Keyword.split(opts, @operator_only_opts)
    config = Config.resolve!(runtime_opts)
    Status.fetch(schema_module, config, operator_opts)
  end

  @spec failed_sync_work(module(), keyword()) ::
          {:ok, [FailedWork.t()]}
          | {:ok, FailedSyncWorkInspection.t()}
          | {:error, term()}
  def failed_sync_work(schema_module, opts \\ []) do
    {operator_opts, runtime_opts} = Keyword.split(opts, @operator_only_opts)
    {rollup?, operator_opts} = Keyword.pop(operator_opts, :reason_class_counts, false)
    config = Config.resolve!(runtime_opts)

    with {:ok, found} <- FailedWork.fetch(schema_module, config, operator_opts) do
      failed_sync_work_result(found, rollup? == true, Keyword.fetch!(config, :sync_mode))
    end
  end

  defp failed_sync_work_result(%{rows: rows} = found, true, _mode) do
    {:ok,
     %FailedSyncWorkInspection{
       entries: rows,
       counts: FailedWork.reason_class_counts(rows),
       backend: found.backend,
       queue: found.queue
     }}
  end

  # A plain list cannot say that the queue was not read, and in `:oban` mode a list
  # without the queue's rows would read as "no queued work failed".
  defp failed_sync_work_result(
         %{queue: %{observed?: false, not_observed_reason: reason}},
         false,
         :oban
       ),
       do: {:error, {:oban_queue_not_observed, reason}}

  defp failed_sync_work_result(%{rows: rows}, false, _mode), do: {:ok, rows}

  @spec retry_sync_work(FailedWork.t() | RecoveryAction.t(), keyword()) ::
          {:ok, map()} | {:error, term()}
  def retry_sync_work(work_or_action, opts \\ [])

  def retry_sync_work(%FailedWork{} = work, opts), do: FailedWork.retry(work, opts)
  def retry_sync_work(%RecoveryAction{} = action, opts), do: RecoveryAction.retry(action, opts)

  @spec reconcile_sync(module(), keyword()) :: {:ok, Reconcile.t()} | {:error, term()}
  def reconcile_sync(schema_module, opts \\ []) do
    {operator_opts, runtime_opts} = Keyword.split(opts, @operator_only_opts)

    case Keyword.pop(runtime_opts, :action) do
      {nil, runtime_opts} ->
        config = Config.resolve!(runtime_opts)
        Reconcile.run(schema_module, config, operator_opts)

      {%RecoveryAction{} = action, runtime_opts} ->
        Reconcile.apply_action(action, runtime_opts)
    end
  end
end
