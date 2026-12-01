defmodule Mix.Tasks.Scrypath.Failed do
  use Mix.Task

  alias Scrypath.CLI.OperatorTask
  alias Scrypath.Operator.FailedSyncWorkInspection

  @shortdoc "Lists failed or retrying sync work for one Scrypath schema"

  @moduledoc """
  Lists Scrypath-owned failed-work entries for one searchable schema.

  ## Read next

  - [guides/golden-path.md](guides/golden-path.md) — first-hour checklist from dependencies through search.
  - [guides/sync-modes-and-visibility.md](guides/sync-modes-and-visibility.md) — authority on sync modes, eventual consistency, and operator lifecycle language.

  ## Flags

  - **`--json`** — print a single JSON document to stdout (no `Mix` shell lines). Its
    `backend` object says whether the Meilisearch task history was cut, and its `queue`
    object says whether the Oban queue was read and whether its history was cut.
  - **`--no-class-summary`** — hide the per-class rollup header on the default human path.
  """

  @extra_switches [json: :boolean, no_class_summary: :boolean]

  @impl true
  def run(args) do
    Mix.Task.run("app.start")

    {opts, argv} = OperatorTask.parse!(args, @extra_switches)
    schema = OperatorTask.schema_from_argv!(argv)

    json? = Keyword.get(opts, :json, false)
    no_class_summary? = Keyword.get(opts, :no_class_summary, false)

    runtime_opts =
      opts
      |> Keyword.drop([:json, :no_class_summary])
      |> OperatorTask.runtime_opts()

    history_opts = OperatorTask.task_history_opt(opts) ++ OperatorTask.test_operator_opts()
    full_opts = runtime_opts ++ history_opts

    # The detailed call keeps the Meilisearch rows when the Oban queue was not read, and
    # says that it was not, or that the task history was cut.
    case Scrypath.failed_sync_work(schema, full_opts ++ [reason_class_counts: true]) do
      {:ok, %FailedSyncWorkInspection{} = found} when json? ->
        IO.puts(
          OperatorTask.failed_work_cli_json(schema, found.entries, found.backend, found.queue)
        )

      {:ok, %FailedSyncWorkInspection{} = found} ->
        render_opts =
          [
            include_class_summary: not no_class_summary?,
            backend: found.backend,
            queue: found.queue
          ] ++ OperatorTask.history_limit_opt(history_opts)

        Mix.shell().info(OperatorTask.render_failed_work(schema, found.entries, render_opts))

      {:error, reason} ->
        OperatorTask.error!("scrypath.failed", reason)
    end
  end
end
