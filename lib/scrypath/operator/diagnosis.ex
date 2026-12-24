defmodule Scrypath.Operator.Diagnosis do
  @moduledoc false

  alias Scrypath.Oban.Inspect
  alias Scrypath.Operator.Status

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
    work =
      Enum.flat_map([backend, queue], fn source ->
        case source do
          %{state: :observed, summary: summary} ->
            Enum.flat_map([:failed, :retrying, :pending], fn key ->
              if Map.get(summary, key, []) == [], do: [], else: [key]
            end)

          _ ->
            []
        end
      end)

    cond do
      :failed in work -> {:problem, :failed}
      :retrying in work -> {:problem, :retrying}
      :pending in work -> {:problem, :pending}
      complete?(backend) and complete?(queue) -> {:clear, nil}
      true -> {:incomplete, nil}
    end
  end

  defp complete?(%{state: :unused}), do: true
  defp complete?(%{state: :observed, visibility: :verified, cuts: []}), do: true
  defp complete?(_), do: false

  defp invocation(schema, config, opts) do
    if is_atom(schema) and not is_nil(schema) and Code.ensure_loaded?(schema) and
         function_exported?(schema, :__scrypath__, 1) and Keyword.keyword?(config) and
         Keyword.keyword?(opts) and Keyword.get(config, :sync_mode) in [:inline, :manual, :oban] and
         Keyword.get(config, :backend) == Scrypath.Meilisearch and
         valid_limit?(
           Keyword.get(opts, :task_history_limit, Keyword.get(config, :task_history_limit))
         ) and
         valid_prefix?(Keyword.get(config, :index_prefix)) and valid_config?(config, opts) do
      index = Scrypath.Meilisearch.index_name(schema, config)

      if is_binary(index) and index != "",
        do: {:ok, config[:sync_mode], index},
        else: {:error, :invalid_invocation}
    else
      {:error, :invalid_invocation}
    end
  rescue
    _ -> {:error, :invalid_invocation}
  end

  defp valid_limit?(nil), do: true
  defp valid_limit?(limit), do: is_integer(limit) and limit > 0
  defp valid_prefix?(nil), do: true
  defp valid_prefix?(prefix), do: is_binary(prefix) and prefix != ""

  defp valid_config?(config, opts) do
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
    try do
      case fun.() do
        {:ok, value} -> {:ok, value}
        {:error, reason} -> {:error, reason}
        _ -> {:error, :invalid_read}
      end
    rescue
      _ -> {:error, :read_exception}
    catch
      _, _ -> {:error, :read_exception}
    end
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
