defmodule Mix.Tasks.Scrypath.Reconcile do
  use Mix.Task

  alias Scrypath.CLI.OperatorTask

  @shortdoc "Prints a report-first Scrypath reconcile view or applies one explicit action"

  @moduledoc """
  Shows a report-first reconcile view for one schema. Pass `--action` to apply one
  explicit recovery action from that report.

  A backfill also needs `--repo <Repo>` (or a repo in your configured defaults) and
  `--batch-size <positive integer>`. The task stops with a message naming a missing one.

  ## Read next

  - [guides/golden-path.md](guides/golden-path.md) — first-hour checklist from dependencies through search.
  - [guides/sync-modes-and-visibility.md](guides/sync-modes-and-visibility.md) — authority on sync modes, eventual consistency, and operator lifecycle language.
  """

  @switches [action: :string, id: :string, target_index: :string, batch_size: :integer]

  @impl true
  def run(args) do
    Mix.Task.run("app.start")

    {opts, argv} = OperatorTask.parse!(args, @switches)
    schema = OperatorTask.schema_from_argv!(argv)
    runtime_opts = OperatorTask.runtime_opts(opts) ++ OperatorTask.test_operator_opts()
    operator_opts = OperatorTask.target_index_opt(opts) ++ OperatorTask.task_history_opt(opts)

    case Keyword.get(opts, :action) do
      nil ->
        run_report(schema, runtime_opts, operator_opts)

      "backfill" ->
        batch_size = OperatorTask.batch_size!(opts)
        require_repo!(resolve(runtime_opts))
        run_action(schema, opts, runtime_opts, operator_opts, batch_size)

      _value ->
        run_action(schema, opts, runtime_opts, operator_opts, nil)
    end
  end

  defp resolve(runtime_opts) do
    Scrypath.Config.resolve!(
      Keyword.drop(runtime_opts, [:meilisearch_tasks, :oban_jobs, :oban_inspector])
    )
  end

  defp require_repo!(resolved) do
    if is_nil(Keyword.get(resolved, :repo)) do
      Mix.raise("a backfill needs `--repo <Repo>` (or a configured `:repo`)")
    end
  end

  defp run_report(schema, runtime_opts, operator_opts) do
    opts = runtime_opts ++ operator_opts

    case Scrypath.reconcile_sync(schema, opts) do
      {:ok, report} ->
        render_opts = OperatorTask.history_limit_opt(opts)
        Mix.shell().info(OperatorTask.render_reconcile_report(report, render_opts))

      {:error, reason} ->
        OperatorTask.error!("scrypath.reconcile", reason)
    end
  end

  defp run_action(schema, opts, runtime_opts, operator_opts, batch_size) do
    with {:ok, report} <- Scrypath.reconcile_sync(schema, runtime_opts ++ operator_opts),
         action <- select_action(report, opts),
         resolved_runtime_opts <- resolve(runtime_opts),
         {:ok, result} <-
           Scrypath.reconcile_sync(
             schema,
             action_opts(action, resolved_runtime_opts, batch_size) ++ [action: action]
           ) do
      Mix.shell().info(OperatorTask.render_action_result(action.kind, result))
    else
      {:error, reason} -> OperatorTask.error!("scrypath.reconcile", reason)
    end
  end

  defp action_opts(%{kind: :backfill}, resolved, batch_size),
    do: OperatorTask.backfill_opts(resolved, batch_size)

  defp action_opts(_action, resolved, _batch_size), do: resolved

  defp select_action(report, opts) do
    case OperatorTask.action!(opts) do
      :retry -> OperatorTask.retry_action_from_report!(report, OperatorTask.id!(opts))
      kind -> OperatorTask.repair_action_from_report!(report, kind)
    end
  end
end
