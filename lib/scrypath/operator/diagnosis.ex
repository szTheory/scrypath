defmodule Scrypath.Operator.Diagnosis do
  @moduledoc false

  alias Scrypath.Oban.Inspect
  alias Scrypath.Config
  alias Scrypath.Operator.Status

  def collect_schema(schema, opts) do
    if Keyword.keyword?(opts) do
      {collector, runtime} =
        Keyword.split(opts, [:meilisearch_tasks, :task_history_limit, :oban_jobs, :oban_inspector])

      collect(schema, Config.resolve!(runtime), collector)
    else
      {:error, :invalid_invocation}
    end
  rescue
    _ -> {:error, :invalid_invocation}
  catch
    _, _ -> {:error, :invalid_invocation}
  end

  def collect(schema, config, opts) do
    with {:ok, mode, index} <- invocation(schema, config, opts) do
      backend =
        read(fn ->
          with {:ok, history} <- Status.backend_history(config, opts, index, diagnosis: true),
               do: {:ok, backend_observation({:ok, history})}
        end)

      queue =
        read(fn ->
          with {:ok, jobs} <- Inspect.read(schema, config, Keyword.put(opts, :diagnosis, true)),
               do: {:ok, queue_observation({:ok, jobs})}
        end)

      {:ok,
       %{
         schema: schema,
         mode: mode,
         index: index,
         backend: unwrap(backend, &backend_observation/1),
         queue: unwrap(queue, &queue_observation/1)
       }}
    end
  end

  def verdict(%{backend: backend, queue: queue}) do
    priority =
      Enum.find([:failed, :retrying, :pending], fn category ->
        has_work?(backend, category) or has_work?(queue, category)
      end)

    cond do
      priority != nil -> {:problem, priority}
      complete?(backend) and complete?(queue) -> {:clear, nil}
      true -> {:incomplete, nil}
    end
  end

  defp has_work?(%{state: :observed, summary: summary}, category),
    do: Map.get(summary, category, []) != []

  defp has_work?(_, _), do: false

  defp complete?(%{state: :unused}), do: true
  defp complete?(%{state: :observed, visibility: :verified, cuts: []}), do: true
  defp complete?(_), do: false

  defp invocation(schema, config, opts) do
    with true <- valid_schema?(schema),
         true <- Keyword.keyword?(config) and Keyword.keyword?(opts),
         true <- valid_config?(config, opts),
         index when is_binary(index) and index != "" <-
           Scrypath.Meilisearch.index_name(schema, config) do
      {:ok, config[:sync_mode], index}
    else
      _ -> {:error, :invalid_invocation}
    end
  rescue
    _ -> {:error, :invalid_invocation}
  end

  defp valid_schema?(schema) when is_atom(schema) and not is_nil(schema),
    do: Code.ensure_loaded?(schema) and function_exported?(schema, :__scrypath__, 1)

  defp valid_schema?(_), do: false

  defp valid_limit?(nil), do: true
  defp valid_limit?(limit), do: is_integer(limit) and limit > 0
  defp valid_prefix?(nil), do: true
  defp valid_prefix?(prefix), do: is_binary(prefix) and prefix != ""

  defp valid_config?(config, opts) do
    config[:sync_mode] in [:inline, :manual, :oban] and
      config[:backend] == Scrypath.Meilisearch and
      valid_limit?(Keyword.get(opts, :task_history_limit, config[:task_history_limit])) and
      valid_prefix?(config[:index_prefix]) and
      valid_read_options?(config, opts)
  end

  defp valid_read_options?(config, opts) do
    Enum.all?([:meilisearch_url, :meilisearch_api_key], fn key ->
      value = Keyword.get(config, key)
      is_nil(value) or is_binary(value)
    end) and
      Enum.all?([:meilisearch_client, :oban_inspector, :oban], fn key ->
        value = Keyword.get(opts, key, Keyword.get(config, key))
        is_nil(value) or is_atom(value)
      end) and
      Enum.all?([:oban_jobs, :meilisearch_tasks], fn key ->
        value = Keyword.get(opts, key, Keyword.get(config, key))
        is_nil(value) or is_list(value)
      end) and
      (is_nil(Keyword.get(config, :req_options)) or Keyword.keyword?(config[:req_options]))
  end

  defp read(fun) do
    fun.()
  rescue
    _ -> {:error, :read_exception}
  catch
    _, _ -> {:error, :read_exception}
  end

  defp unwrap({:ok, value}, _error), do: value
  defp unwrap({:error, _} = error, build), do: build.(error)

  defp backend_observation({:error, reason}),
    do: %{
      state: :error,
      reason: reason,
      visibility: :unverified,
      cuts: [],
      success_cuts: [],
      summary: nil,
      inputs: nil
    }

  defp backend_observation({:ok, history}) do
    summary = Status.summarize_backend(history)

    %{
      state: :observed,
      reason: nil,
      visibility: if(history.tasks == [], do: :unverified, else: :verified),
      cuts: summary.truncated_lists,
      success_cuts: Enum.filter(history.cut_windows, &(&1 == :succeeded)),
      summary: summary,
      inputs: history.tasks
    }
  end

  defp queue_observation({:error, reason}),
    do: %{
      state: :error,
      reason: reason,
      visibility: :unverified,
      cuts: [],
      success_cuts: [],
      summary: nil,
      inputs: nil
    }

  defp queue_observation({:ok, %{observed?: false, not_observed_reason: reason}}) do
    %{
      state: if(reason == :sync_mode, do: :unused, else: :unread),
      reason: reason,
      visibility: :unverified,
      cuts: [],
      success_cuts: [],
      summary: nil,
      inputs: nil
    }
  end

  defp queue_observation({:ok, queue}) do
    %{
      state: :observed,
      reason: nil,
      visibility: :verified,
      cuts: queue.truncated_lists,
      success_cuts:
        Map.get(
          queue,
          :success_cuts,
          if(queue.truncated? and queue.truncated_lists == [], do: [:older_completed], else: [])
        ),
      summary: Status.summarize_queue(queue),
      inputs: queue.jobs
    }
  end
end
