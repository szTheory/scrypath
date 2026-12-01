defmodule Scrypath.Operator.FailedWork.Retrieval do
  @moduledoc false

  alias Scrypath.Config
  alias Scrypath.Meilisearch.Tasks
  alias Scrypath.Oban.Inspect

  @spec fetch(module(), keyword(), keyword()) ::
          {:ok, %{history: Tasks.history(), queue: Inspect.observation()}} | {:error, term()}
  def fetch(schema_module, config, operator_opts) do
    backend = Config.fetch_backend!(config)
    index = backend.index_name(schema_module, config)

    with {:ok, history} <- backend_history(config, operator_opts, index),
         {:ok, queue} <- Inspect.read(schema_module, config, operator_opts) do
      {:ok, %{history: history, queue: queue}}
    end
  end

  defp backend_history(config, operator_opts, index) do
    case Config.fetch_backend!(config) do
      Scrypath.Meilisearch ->
        task_config =
          Keyword.merge(
            config,
            Keyword.take(operator_opts, [:meilisearch_tasks, :task_history_limit])
          )

        Tasks.read_history(index, task_config)

      backend ->
        {:error, {:unsupported_operator_backend, backend}}
    end
  end
end
