defmodule Scrypath.Operator.FailedWork.Retrieval do
  @moduledoc false

  alias Scrypath.Config
  alias Scrypath.Meilisearch.Tasks
  alias Scrypath.Oban.Inspect

  @spec fetch(module(), keyword(), keyword()) ::
          {:ok, %{backend_tasks: [map()], queue: Inspect.observation()}} | {:error, term()}
  def fetch(schema_module, config, operator_opts) do
    backend = Config.fetch_backend!(config)
    index = backend.index_name(schema_module, config)

    with {:ok, backend_tasks} <- backend_tasks(config, operator_opts, index),
         {:ok, queue} <- Inspect.read(schema_module, config, operator_opts) do
      {:ok, %{backend_tasks: backend_tasks, queue: queue}}
    end
  end

  defp backend_tasks(config, operator_opts, index) do
    case Config.fetch_backend!(config) do
      Scrypath.Meilisearch ->
        task_config =
          Keyword.merge(
            config,
            Keyword.take(operator_opts, [:meilisearch_tasks, :task_history_limit])
          )

        Tasks.list_sync_tasks(index, task_config)

      backend ->
        {:error, {:unsupported_operator_backend, backend}}
    end
  end
end
