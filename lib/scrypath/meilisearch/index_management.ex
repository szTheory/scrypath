defmodule Scrypath.Meilisearch.IndexManagement do
  @moduledoc false

  alias Scrypath.Meilisearch.Client
  alias Scrypath.Meilisearch.Naming
  alias Scrypath.Meilisearch.TaskPayload

  @spec live_index_name(module(), keyword()) :: String.t()
  def live_index_name(schema_module, config) do
    Naming.index_name(schema_module, config)
  end

  @spec target_index_name(module(), keyword()) :: String.t()
  def target_index_name(schema_module, config) do
    Keyword.get(config, :target_index) || "#{live_index_name(schema_module, config)}__reindex"
  end

  @spec create_index(module(), String.t() | atom() | nil, keyword()) ::
          {:ok, map()} | {:error, term()}
  def create_index(schema_module, primary_key, config) do
    live_index = live_index_name(schema_module, config)
    target_index = target_index_name(schema_module, config)

    with {:ok, response} <- client(config).create_index(target_index, primary_key, config),
         {:ok, task} <- TaskPayload.normalize(response) do
      {:ok,
       %{
         live_index: live_index,
         target_index: target_index,
         task: task
       }}
    end
  end

  # `{:ok, :present}` when the live index exists. When it does not, it is created under the live
  # name and the result carries the create task for the caller to wait on. A create that another
  # caller won fails that task with `index_already_exists`; nothing here ignores it.
  @spec ensure_live_index(module(), String.t() | atom() | nil, keyword()) ::
          {:ok, :present} | {:ok, map()} | {:error, term()}
  def ensure_live_index(schema_module, primary_key, config) do
    live_index = live_index_name(schema_module, config)

    case client(config).get_index(live_index, config) do
      {:ok, _index} ->
        {:ok, :present}

      {:error, {:http_error, 404, _body}} ->
        create_index(schema_module, primary_key, Keyword.put(config, :target_index, live_index))

      {:error, reason} ->
        {:error, reason}
    end
  end

  # Whether `target` was created no later than `live`, from the `createdAt` the server gives
  # each index. A swap moves `createdAt` with the documents, so a prepared index that is not
  # newer than the live one holds older data. `:unknown` when either time is missing or
  # unreadable.
  # Takes what a read returned, so anything that is not an index with a time is `:unknown`.
  @spec not_newer?(term(), term()) :: {:ok, boolean()} | :unknown
  def not_newer?(target, live) do
    with %{"createdAt" => target} <- target,
         %{"createdAt" => live} <- live,
         {:ok, target} <- timestamp(target),
         {:ok, live} <- timestamp(live) do
      {:ok, DateTime.compare(target, live) != :gt}
    else
      _missing_or_unreadable -> :unknown
    end
  end

  # One server time. Nanoseconds are cut to microseconds.
  @spec timestamp(term()) :: {:ok, DateTime.t()} | :unknown
  def timestamp(value) when is_binary(value) do
    case DateTime.from_iso8601(value) do
      {:ok, time, _offset} -> {:ok, time}
      {:error, _reason} -> :unknown
    end
  end

  def timestamp(_value), do: :unknown

  @spec swap_indexes(module(), keyword()) :: {:ok, map()} | {:error, term()}
  def swap_indexes(schema_module, config) do
    live_index = live_index_name(schema_module, config)
    target_index = target_index_name(schema_module, config)

    with {:ok, response} <- client(config).swap_indexes({live_index, target_index}, config),
         {:ok, task} <- TaskPayload.normalize(response) do
      {:ok,
       %{
         live_index: live_index,
         target_index: target_index,
         task: task
       }}
    end
  end

  defp client(config) do
    Keyword.get(config, :meilisearch_client) || Client
  end
end
