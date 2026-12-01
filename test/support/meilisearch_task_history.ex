defmodule Scrypath.TestSupport.MeilisearchTaskHistory do
  @moduledoc false
  # A stand-in for `GET /tasks`, shared by the task history tests. `page/2` answers the way
  # Meilisearch v1.15 does: filtered by index, type and status, newest first by uid, cut to
  # `limit`, with `total` counting every match and `next` naming the first task left out.

  @index "tenant_searchable_post"

  def task(uid, status, opts \\ []) do
    %{
      "uid" => uid,
      "status" => status,
      "type" => Keyword.get(opts, :type, "documentAdditionOrUpdate"),
      "indexUid" => Keyword.get(opts, :index, @index)
    }
  end

  # One older failure under 1,200 successes: more than one read of 1,000 can reach.
  def long_history(opts \\ []) do
    [task(1, "failed", opts) | tasks(2..1_201, "succeeded", opts)]
  end

  def tasks(uids, status, opts \\ []), do: Enum.map(uids, &task(&1, status, opts))

  def page(tasks, filters) do
    limit = Keyword.get(filters, :limit, 20)
    from = Keyword.get(filters, :from)

    wanted = [
      {"indexUid", Keyword.get(filters, :index_uids)},
      {"type", Keyword.get(filters, :types)},
      {"status", statuses(filters)}
    ]

    matching =
      tasks
      |> Enum.filter(fn task ->
        Enum.all?(wanted, fn {key, allowed} -> matches?(task[key], allowed) end)
      end)
      |> Enum.sort_by(& &1["uid"], :desc)

    remaining = if from, do: Enum.filter(matching, &(&1["uid"] <= from)), else: matching
    {results, rest} = Enum.split(remaining, limit)

    %{
      "results" => results,
      "total" => length(matching),
      "limit" => limit,
      "from" => uid_of(List.first(results)),
      "next" => uid_of(List.first(rest))
    }
  end

  # What `GET /indexes/{uid}` answers when a test does not care about index ages: every index
  # exists, and a `__reindex` one is newer than the others, so it has not been cut over.
  def index(uid) do
    day = if String.ends_with?(uid, "__reindex"), do: "02", else: "01"

    {:ok, %{"uid" => uid, "createdAt" => "2026-01-#{day}T00:00:00.000000000Z"}}
  end

  # Every task read this process has made so far, oldest first.
  def received_reads(acc \\ []) do
    receive do
      {:task_read, filters} -> received_reads([filters | acc])
    after
      0 -> Enum.reverse(acc)
    end
  end

  defp statuses(filters) do
    case Keyword.get(filters, :statuses) do
      nil -> nil
      value -> value |> List.wrap() |> Enum.flat_map(&String.split(to_string(&1), ","))
    end
  end

  defp matches?(_value, nil), do: true
  defp matches?(value, allowed), do: value in allowed

  defp uid_of(nil), do: nil
  defp uid_of(task), do: task["uid"]

  defmodule Client do
    @moduledoc false
    # The task list comes from `:meilisearch_tasks`. A list is served like the server serves
    # it. A map scripts one fixed answer per `statuses` value, for answers a consistent server
    # would not give.

    alias Scrypath.TestSupport.MeilisearchTaskHistory

    def get_index(uid, _config), do: MeilisearchTaskHistory.index(uid)

    def tasks(filters, config) do
      send(self(), {:task_read, filters})

      case Keyword.get(config, :meilisearch_tasks, []) do
        scripted when is_map(scripted) ->
          {:ok, Map.get(scripted, Keyword.get(filters, :statuses), %{"results" => []})}

        tasks when is_list(tasks) ->
          {:ok, MeilisearchTaskHistory.page(tasks, filters)}
      end
    end
  end
end
