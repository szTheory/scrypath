defmodule Scrypath.Meilisearch.Tasks do
  @moduledoc false

  alias Scrypath.Config
  alias Scrypath.Meilisearch.Client
  alias Scrypath.Meilisearch.TaskPayload
  alias Scrypath.Operations
  alias Scrypath.Operations.Task
  alias Scrypath.Telemetry

  @queued_statuses [:enqueued, :processing]
  @default_task_history_limit 1_000

  @sync_types ["documentAdditionOrUpdate", "documentDeletion"]
  # `indexSwap` is left out on purpose: filtered by index, Meilisearch counts a swap against
  # `limit` and then drops it, so the page ends early and older tasks are never read.
  @index_types ["indexCreation", "settingsUpdate" | @sync_types]

  # Each window is its `statuses` filter and the task states it may keep. The order matters:
  # a task only moves from unfinished to one finished status, so reading the unfinished window
  # first sees a task that finishes mid-read twice, never zero times. The later window wins.
  # Failed and cancelled stay apart so that many cancelled tasks cannot hide a failure.
  @windows [
    pending: {"enqueued,processing", @queued_statuses},
    failed: {"failed", [:failed]},
    canceled: {"canceled", [:cancelled]},
    succeeded: {"succeeded", [:succeeded]}
  ]

  @type window :: :pending | :failed | :canceled | :succeeded
  @type history :: %{tasks: [Task.t()], cut_windows: [window()]}

  @spec list_sync_tasks(String.t(), keyword()) :: {:ok, [Task.t()]} | {:error, term()}
  def list_sync_tasks(index_uid, config) when is_binary(index_uid) do
    list_tasks(index_uid, config, @sync_types)
  end

  @spec list_index_tasks(String.t(), keyword()) :: {:ok, [Task.t()]} | {:error, term()}
  def list_index_tasks(index_uid, config) when is_binary(index_uid) do
    list_tasks(index_uid, config, @index_types)
  end

  defp list_tasks(index_uid, config, types) do
    with {:ok, %{tasks: tasks}} <- read_history(index_uid, config, types: types) do
      {:ok, tasks}
    end
  end

  @doc false
  # The newest tasks of each status for one index, newest first by uid, at most
  # `history_limit/1` per window. `cut_windows` names the windows that left older tasks
  # unread. Any HTTP or payload error fails the whole read.
  @spec read_history(String.t(), keyword(), keyword()) :: {:ok, history()} | {:error, term()}
  def read_history(index_uid, config, opts \\ []) when is_binary(index_uid) do
    query = [index_uids: [index_uid], types: Keyword.get(opts, :types, @sync_types)]
    diagnosis? = Keyword.get(opts, :diagnosis, false)
    limit = if diagnosis?, do: min(history_limit(config), 1_000), else: history_limit(config)

    @windows
    |> Enum.reduce_while({:ok, %{}, []}, fn {window, {statuses, states}}, {:ok, found, cut} ->
      window_query = query ++ [statuses: statuses]

      case read_window(
             index_uid,
             window_query,
             config,
             limit,
             nil,
             [],
             if(diagnosis?, do: states)
           ) do
        {:ok, tasks, cut?} ->
          # A stand-in or proxy may ignore the status filter.
          own = for task <- tasks, task.state in states, into: %{}, do: {task.id, task}
          cut = if cut?, do: cut ++ [window], else: cut

          merge_window(found, own, cut, diagnosis?)

        {:error, _reason} = error ->
          {:halt, error}
      end
    end)
    |> case do
      {:ok, found, cut_windows} ->
        tasks = found |> Map.values() |> Enum.sort_by(& &1.id, :desc)
        {:ok, %{tasks: tasks, cut_windows: cut_windows}}

      {:error, _reason} = error ->
        error
    end
  end

  @doc false
  # How many tasks of each status a history read keeps.
  @spec history_limit(keyword()) :: pos_integer()
  def history_limit(config) do
    case Keyword.get(config, :task_history_limit, @default_task_history_limit) do
      limit when is_integer(limit) and limit > 0 -> limit
      _ -> @default_task_history_limit
    end
  end

  defp merge_window(found, own, cut, diagnosis?) do
    if diagnosis? and conflicting_terminal_states?(found, own) do
      {:halt, {:error, :invalid_task_history_page}}
    else
      {:cont, {:ok, Map.merge(found, own), cut}}
    end
  end

  # An unfinished task can finish during a scan. A terminal task cannot finish again.
  defp conflicting_terminal_states?(found, incoming) do
    Enum.any?(incoming, fn {id, _task} ->
      case Map.get(found, id) do
        %{state: state} -> state not in @queued_statuses
        nil -> false
      end
    end)
  end

  defp read_window(index_uid, query, config, limit, from, acc, expected_states) do
    filters = maybe_put_from(query ++ [limit: limit - length(acc)], from)

    with {:ok, response} <- client(config).tasks(filters, config),
         :ok <-
           validate_page(response, index_uid, from, limit - length(acc), expected_states != nil),
         :ok <- ensure_visible(index_uid, response, from),
         {:ok, page} <- normalize_task_page(response),
         :ok <- validate_window(page, response, acc, expected_states) do
      tasks = acc ++ page
      next = response_field(response, :next)

      cond do
        is_nil(next) -> {:ok, tasks, false}
        length(tasks) >= limit -> {:ok, tasks, true}
        true -> read_window(index_uid, query, config, limit, next, tasks, expected_states)
      end
    end
  end

  defp validate_window(_, _, _, nil), do: :ok

  defp validate_window(page, response, acc, states) do
    total = response_field(response, :total)
    next = response_field(response, :next)

    cond do
      acc != [] and page == [] ->
        {:error, :invalid_task_history_page}

      is_nil(next) and is_integer(total) and total > length(acc) + length(page) ->
        {:error, :invalid_task_history_page}

      Enum.any?(page, &(&1.state not in states)) ->
        {:error, :invalid_task_history_page}

      true ->
        :ok
    end
  end

  defp validate_page(_response, _index, _from, _remaining, false), do: :ok

  defp validate_page(response, index, from, remaining, true) when is_map(response) do
    results = response_field(response, :results)
    next = response_field(response, :next)
    total = response_field(response, :total)

    if is_list(results) and length(results) <= remaining and valid_total?(total) and
         Enum.all?(results, &valid_target_task?(&1, index)) and valid_cursor?(next, from, results),
       do: :ok,
       else: {:error, :invalid_task_history_page}
  end

  defp validate_page(_, _, _, _, true), do: {:error, :invalid_task_history_page}

  defp valid_total?(nil), do: true
  defp valid_total?(total), do: is_integer(total) and total >= 0

  defp valid_target_task?(task, index) when is_map(task) do
    (task["indexUid"] || task[:indexUid]) == index and
      match?({:ok, %{uid: uid}} when uid >= 0, TaskPayload.normalize(task, :poll))
  end

  defp valid_target_task?(_, _), do: false

  defp valid_cursor?(nil, _, _), do: true

  defp valid_cursor?(next, from, [_ | _] = results) when is_integer(next) and next >= 0 do
    (is_nil(from) or next < from) and
      Enum.all?(results, fn task ->
        uid = task["uid"] || task[:uid] || task["taskUid"] || task[:taskUid]
        is_integer(uid) and uid >= next
      end)
  end

  defp valid_cursor?(_, _, _), do: false

  # A key that may not see this index still gets the number of matching tasks, with none of
  # them. Read as an empty history, that would report a clear index. Only the first page can
  # tell, and only when the answer carries a total.
  defp ensure_visible(index_uid, response, nil) do
    case {response_field(response, :results), response_field(response, :total)} do
      {[], total} when is_integer(total) and total > 0 ->
        {:error, {:task_history_not_visible, %{index_uid: index_uid}}}

      _visible ->
        :ok
    end
  end

  defp ensure_visible(_index_uid, _response, _from), do: :ok

  defp response_field(response, key) do
    Map.get(response, key, Map.get(response, Atom.to_string(key)))
  end

  defp normalize_task_page(response) do
    response
    |> Map.get(:results, Map.get(response, "results", []))
    |> Enum.reduce_while({:ok, []}, fn payload, {:ok, page} ->
      case TaskPayload.normalize(payload, :poll) do
        {:ok, normalized_task} ->
          task = Operations.task_from_backend(normalized_task, source: :meilisearch)
          {:cont, {:ok, [task | page]}}

        {:error, reason} ->
          {:halt, {:error, reason}}
      end
    end)
    |> then(fn
      {:ok, page} -> {:ok, Enum.reverse(page)}
      {:error, _reason} = error -> error
    end)
  end

  defp maybe_put_from(filters, nil), do: filters
  defp maybe_put_from(filters, from), do: Keyword.put(filters, :from, from)

  @spec wait_for_task(map() | Task.t(), keyword()) :: {:ok, Task.t()} | {:error, term()}
  def wait_for_task(task, config) when is_map(task) do
    started_at = System.monotonic_time(:millisecond)
    poll_interval = Config.inline_poll_interval(config)
    timeout = Config.inline_timeout(config)

    case normalize_initial_task(task) do
      {:ok, normalized_task} ->
        Telemetry.span(
          [:scrypath, :meilisearch, :task_wait],
          %{
            task_uid: normalized_task.id,
            initial_status: normalized_task.state,
            poll_interval_ms: poll_interval,
            timeout_ms: timeout
          },
          fn ->
            {result, polls} =
              do_wait_for_task(normalized_task, config, started_at, poll_interval, timeout, 0)

            {result, task_wait_metadata(result, polls)}
          end
        )

      {:error, {:invalid_task_payload, details}} = error ->
        Telemetry.span(
          [:scrypath, :meilisearch, :task_wait],
          %{
            task_uid: details.task_uid,
            initial_status: nil,
            poll_interval_ms: poll_interval,
            timeout_ms: timeout
          },
          fn ->
            {error, task_wait_metadata(error, 0)}
          end
        )
    end
  end

  defp do_wait_for_task(task, _config, _started_at, _poll_interval, _timeout, polls)
       when task.state == :succeeded do
    {{:ok, task}, polls}
  end

  defp do_wait_for_task(task, _config, _started_at, _poll_interval, _timeout, polls)
       when task.state == :failed do
    {{:error, {:task_failed, task}}, polls}
  end

  defp do_wait_for_task(task, _config, _started_at, _poll_interval, _timeout, polls)
       when task.state == :cancelled do
    {{:error, {:cancelled, task}}, polls}
  end

  defp do_wait_for_task(task, config, started_at, poll_interval, timeout, polls)
       when task.state in @queued_statuses do
    if polls > 0 and timed_out?(started_at, timeout) do
      {{:error, {:timeout, task}}, polls}
    else
      Process.sleep(poll_interval)

      case client(config).task(task.id, config) do
        {:ok, response} ->
          case TaskPayload.normalize(response, :poll) do
            {:ok, normalized_task} ->
              normalized_task
              |> Operations.task_from_backend(source: :meilisearch)
              |> then(
                &do_wait_for_task(&1, config, started_at, poll_interval, timeout, polls + 1)
              )

            {:error, reason} ->
              {{:error, reason}, polls + 1}
          end

        {:error, reason} ->
          {{:error, reason}, polls + 1}
      end
    end
  end

  defp do_wait_for_task(task, _config, _started_at, _poll_interval, _timeout, polls) do
    {{:error, {:invalid_task_payload, invalid_task_payload(task, :poll)}}, polls}
  end

  defp task_wait_metadata({:ok, task}, polls) do
    %{poll_count: polls, final_status: task.state}
  end

  defp task_wait_metadata({:error, {_reason, task}}, polls) when is_map(task) do
    %{poll_count: polls, final_status: Map.get(task, :state)}
  end

  defp task_wait_metadata({:error, reason}, polls) do
    %{poll_count: polls, error_kind: task_wait_error_kind(reason)}
  end

  defp task_wait_error_kind({:timeout, _}), do: :timeout
  defp task_wait_error_kind({:task_failed, _}), do: :task_failed
  defp task_wait_error_kind({:cancelled, _}), do: :cancelled
  defp task_wait_error_kind({:invalid_task_payload, _}), do: :invalid_task_payload
  defp task_wait_error_kind({:transport_error, _}), do: :transport
  defp task_wait_error_kind(_), do: :other

  defp timed_out?(started_at, timeout) do
    System.monotonic_time(:millisecond) - started_at >= timeout
  end

  defp client(config) do
    Keyword.get(config, :meilisearch_client) || Client
  end

  defp normalize_initial_task(%Task{} = task), do: {:ok, task}

  defp normalize_initial_task(task) when is_map(task) do
    case TaskPayload.normalize(task, :initial) do
      {:ok, normalized_task} ->
        {:ok, Operations.task_from_backend(normalized_task, source: :meilisearch)}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp invalid_task_payload(task, stage) do
    task_uid = Map.get(task, :id)

    %{
      stage: stage,
      task_uid: if(is_integer(task_uid), do: task_uid, else: nil),
      problems: [status: :unknown],
      payload: Map.get(task, :raw, task)
    }
  end
end
