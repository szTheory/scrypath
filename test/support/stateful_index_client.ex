defmodule Scrypath.TestSupport.StatefulIndexClient do
  @moduledoc false
  # A `meilisearch_client:` stand-in that keeps indexes and tasks, for reindex tests where
  # what the server holds between two requests matters. Each task is applied when it is
  # enqueued, so tasks run first in, first out, and `task/2` answers with the finished state.
  # An index is `%{"createdAt" => time, "primaryKey" => key}`. `createdAt` comes from a
  # counter, with nine fraction digits like the server's, and moves with the index on a swap.
  #
  # State and hooks belong to the calling test process; reindex runs in its caller.
  #
  #   * `start!/0` starts an empty server.
  #   * `put_index/2`, `drop_index/1`, `index/1` and `uids/0` plant and read indexes.
  #   * `Process.put({:after_get, uid}, fun)` runs `fun` once, after the answer to the next
  #     `get_index/2` of `uid` is fixed and before the caller sees it.
  #   * `Process.put({:delete_outcome, uid}, outcome)` changes what deleting `uid` does:
  #     `:timeout` leaves the task unfinished, `:unanswered` fails the request itself,
  #     `:already_gone` removes the index but fails the task with `index_not_found`, and
  #     `{:failed, code}` fails the task and keeps the index.
  #   * `requests/0` lists every request in order.

  @epoch ~U[2026-01-01 00:00:00Z]

  def start! do
    {:ok, server} =
      Agent.start_link(fn -> %{indexes: %{}, tasks: %{}, requests: [], clock: 0} end)

    Process.put(__MODULE__, server)
    server
  end

  # `created_at:` replaces the counter's time; `nil` plants an index without one.
  def put_index(uid, opts \\ []) do
    update(fn state ->
      {time, state} = tick(state)

      index =
        case Keyword.get(opts, :created_at, time) do
          nil -> %{}
          created_at -> %{"createdAt" => created_at}
        end

      put_in(state.indexes[uid], Map.put(index, "primaryKey", Keyword.get(opts, :primary_key)))
    end)
  end

  def drop_index(uid), do: update(&update_in(&1.indexes, fn all -> Map.delete(all, uid) end))

  def index(uid), do: read(& &1.indexes[uid])

  def uids, do: read(&(&1.indexes |> Map.keys() |> Enum.sort()))

  def requests, do: read(&Enum.reverse(&1.requests))

  # Client callbacks, shaped like `Scrypath.Meilisearch.Client`.

  def create_index(uid, primary_key, _config) do
    record({:create_index, uid})

    enqueue(uid, "indexCreation", fn state ->
      if Map.has_key?(state.indexes, uid) do
        {{:failed, "index_already_exists"}, state}
      else
        {:succeeded, add_index(state, uid, primary_key)}
      end
    end)
  end

  def get_index(uid, _config) do
    record({:get_index, uid})

    answer =
      case index(uid) do
        nil -> {:error, {:http_error, 404, %{"code" => "index_not_found"}}}
        index -> {:ok, Map.put(index, "uid", uid)}
      end

    if hook = Process.delete({:after_get, uid}), do: hook.()

    answer
  end

  def delete_index(uid, _config) do
    record({:delete_index, uid})

    case Process.get({:delete_outcome, uid}) do
      :unanswered ->
        {:error, {:transport_error, %RuntimeError{message: "connection closed"}}}

      :timeout ->
        enqueue(uid, "indexDeletion", &{:processing, &1})

      :already_gone ->
        enqueue(uid, "indexDeletion", fn state ->
          {{:failed, "index_not_found"}, update_in(state.indexes, &Map.delete(&1, uid))}
        end)

      {:failed, code} ->
        enqueue(uid, "indexDeletion", &{{:failed, code}, &1})

      nil ->
        enqueue(uid, "indexDeletion", fn state ->
          if Map.has_key?(state.indexes, uid) do
            {:succeeded, update_in(state.indexes, &Map.delete(&1, uid))}
          else
            {{:failed, "index_not_found"}, state}
          end
        end)
    end
  end

  def update_settings(uid, settings, _config) do
    record({:update_settings, uid})

    enqueue(uid, "settingsUpdate", fn state ->
      state =
        if Map.has_key?(state.indexes, uid), do: state, else: add_index(state, uid, nil)

      # The server answers with JSON, so declared atoms come back as strings.
      stored = settings |> Jason.encode!() |> Jason.decode!()

      {:succeeded, put_in(state.indexes[uid]["settings"], stored)}
    end)
  end

  def get_settings(uid, _config) do
    record({:get_settings, uid})

    case index(uid) do
      nil -> {:error, {:http_error, 404, %{"code" => "index_not_found"}}}
      index -> {:ok, Map.get(index, "settings", %{})}
    end
  end

  def swap_indexes({left, right}, _config) do
    record({:swap_indexes, {left, right}})

    enqueue(nil, "indexSwap", fn state ->
      case {state.indexes[left], state.indexes[right]} do
        {nil, _} ->
          {{:failed, "index_not_found"}, state}

        {_, nil} ->
          {{:failed, "index_not_found"}, state}

        {left_index, right_index} ->
          indexes = Map.merge(state.indexes, %{left => right_index, right => left_index})
          {:succeeded, %{state | indexes: indexes}}
      end
    end)
  end

  def upsert_documents(uid, _documents, config) do
    record({:upsert_documents, uid})

    enqueue(uid, "documentAdditionOrUpdate", fn state ->
      if Map.has_key?(state.indexes, uid) do
        {:succeeded, state}
      else
        {:succeeded, add_index(state, uid, Keyword.get(config, :document_id_field, :id))}
      end
    end)
  end

  def task(task_uid, _config) do
    record({:task, task_uid})

    {:ok, read(&Map.fetch!(&1.tasks, task_uid))}
  end

  defp add_index(state, uid, primary_key) do
    {time, state} = tick(state)
    primary_key = if primary_key, do: to_string(primary_key)

    put_in(state.indexes[uid], %{"createdAt" => time, "primaryKey" => primary_key})
  end

  defp tick(state) do
    clock = state.clock + 1

    seconds =
      @epoch |> DateTime.add(clock, :second) |> Calendar.strftime("%Y-%m-%dT%H:%M:%S")

    {seconds <> ".123456789Z", %{state | clock: clock}}
  end

  # Applies the task at once and keeps its finished form for `task/2`.
  defp enqueue(uid, type, apply_task) do
    Agent.get_and_update(server(), fn state ->
      {outcome, state} = apply_task.(state)
      task_uid = map_size(state.tasks) + 1

      task =
        case outcome do
          {:failed, code} ->
            %{"status" => "failed", "error" => %{"code" => code}}

          status ->
            %{"status" => Atom.to_string(status)}
        end
        |> Map.merge(%{"uid" => task_uid, "indexUid" => uid, "type" => type})

      accepted = %{
        "taskUid" => task_uid,
        "indexUid" => uid,
        "status" => "enqueued",
        "type" => type
      }

      {{:ok, accepted}, put_in(state.tasks[task_uid], task)}
    end)
  end

  defp record(request), do: update(&%{&1 | requests: [request | &1.requests]})

  defp read(fun), do: Agent.get(server(), fun)
  defp update(fun), do: Agent.update(server(), fun)
  defp server, do: Process.get(__MODULE__) || raise("call start!/0 in this test process first")
end
