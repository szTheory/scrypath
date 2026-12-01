defmodule Scrypath.Meilisearch.TasksTest do
  use ExUnit.Case, async: true

  alias Scrypath.Operations.Task, as: OperationTask
  alias Scrypath.Meilisearch.Tasks
  alias Scrypath.TestSupport.MeilisearchTaskHistory, as: History

  @posts "tenant_posts"

  defmodule SequencedClient do
    def task(task_uid, config) do
      agent = Keyword.fetch!(config, :task_responses)
      send(self(), {:client_task, task_uid, config})

      Agent.get_and_update(agent, fn
        [next | rest] -> {next, rest}
        [] -> {{:ok, %{"uid" => task_uid, "status" => "succeeded"}}, []}
      end)
    end

    # Ignores the status filter, like an older stand-in or a proxy that drops it.
    def tasks(filters, config) do
      send(self(), {:client_tasks, filters, config})
      {:ok, %{results: Keyword.get(config, :task_history, [])}}
    end
  end

  # The task being watched fails right after the first window request is answered.
  defmodule FinishingClient do
    alias Scrypath.TestSupport.MeilisearchTaskHistory

    def tasks(filters, config) do
      send(self(), {:task_read, filters})

      Agent.get_and_update(Keyword.fetch!(config, :history), fn tasks ->
        answer = MeilisearchTaskHistory.page(tasks, filters)
        {{:ok, answer}, Enum.map(tasks, &%{&1 | "status" => "failed"})}
      end)
    end
  end

  # A server that returns one task per page, whatever limit was asked for.
  defmodule OnePerPageClient do
    alias Scrypath.TestSupport.MeilisearchTaskHistory

    def tasks(filters, config) do
      tasks = Keyword.fetch!(config, :meilisearch_tasks)
      {:ok, MeilisearchTaskHistory.page(tasks, Keyword.put(filters, :limit, 1))}
    end
  end

  # What a key scoped to other indexes gets: the total, and none of the tasks.
  defmodule HiddenHistoryClient do
    def tasks(_filters, _config),
      do: {:ok, %{"results" => [], "total" => 3, "from" => nil, "next" => nil}}
  end

  setup do
    {:ok, agent} = Agent.start_link(fn -> [] end)
    %{task_responses: agent}
  end

  test "accepted tasks poll to terminal success and preserve task metadata", %{
    task_responses: agent
  } do
    Agent.update(agent, fn _ ->
      [
        {:ok, %{"uid" => 101, "status" => "processing", "type" => "documentAdditionOrUpdate"}},
        {:ok,
         %{
           "uid" => 101,
           "status" => "succeeded",
           "type" => "documentAdditionOrUpdate",
           "indexUid" => "tenant_posts"
         }}
      ]
    end)

    assert {:ok, %OperationTask{id: 101, state: :succeeded, raw: raw} = task} =
             Tasks.wait_for_task(
               %{uid: 101, status: "enqueued", type: "documentAdditionOrUpdate"},
               meilisearch_client: SequencedClient,
               task_responses: agent,
               inline_poll_interval: 1,
               inline_timeout: 1_000
             )

    assert task.source == :meilisearch
    assert task.kind == :backend_task
    assert task.reference == %{task_uid: 101, index_uid: "tenant_posts"}
    assert task.metadata.type == "documentAdditionOrUpdate"
    assert raw["status"] == "succeeded"
    assert_received {:client_task, 101, _}
  end

  test "list_sync_tasks/2 filters history through seam-owned operation tasks" do
    task_history = [
      %{
        "uid" => 401,
        "status" => "enqueued",
        "type" => "documentAdditionOrUpdate",
        "indexUid" => "tenant_posts"
      },
      %{
        "uid" => 402,
        "status" => "failed",
        "type" => "documentDeletion",
        "indexUid" => "tenant_posts",
        "error" => %{"code" => "index_not_found"}
      }
    ]

    assert {:ok, tasks} =
             Tasks.list_sync_tasks("tenant_posts",
               meilisearch_client: SequencedClient,
               task_history: task_history
             )

    assert [%OperationTask{} = first, %OperationTask{} = second] = Enum.sort_by(tasks, & &1.id)
    assert first.id == 401
    assert first.state == :enqueued
    assert first.reference.index_uid == "tenant_posts"
    assert second.id == 402
    assert second.state == :failed
    assert second.raw["error"]["code"] == "index_not_found"

    assert_received {:client_tasks, filters, _config}
    assert filters[:index_uids] == ["tenant_posts"]
    assert filters[:types] == ["documentAdditionOrUpdate", "documentDeletion"]
  end

  test "list_index_tasks/2 keeps reindex visibility on explicit Meilisearch task reads" do
    task_history = [
      %{
        "uid" => 501,
        "status" => "processing",
        "type" => "indexCreation",
        "indexUid" => "tenant_posts__reindex"
      },
      %{
        "uid" => 502,
        "status" => "succeeded",
        "type" => "settingsUpdate",
        "indexUid" => "tenant_posts__reindex"
      },
      %{
        "uid" => 503,
        "status" => "failed",
        "type" => "documentDeletion",
        "indexUid" => "tenant_posts__reindex"
      }
    ]

    assert {:ok, tasks} =
             Tasks.list_index_tasks("tenant_posts__reindex",
               meilisearch_client: SequencedClient,
               task_history: task_history
             )

    assert [%OperationTask{} = first, %OperationTask{} = second, %OperationTask{} = third] =
             Enum.sort_by(tasks, & &1.id)

    assert first.metadata.type == "indexCreation"
    assert second.metadata.type == "settingsUpdate"
    assert third.id == 503
    assert third.state == :failed
    assert third.metadata.type == "documentDeletion"

    assert_received {:client_tasks, filters, _config}
    assert filters[:index_uids] == ["tenant_posts__reindex"]
    assert "indexCreation" in filters[:types]
    assert "settingsUpdate" in filters[:types]
    assert "documentDeletion" in filters[:types]
  end

  describe "history windows" do
    test "a task that finishes between two window requests appears exactly once" do
      {:ok, history} = Agent.start_link(fn -> [History.task(5, "processing", index: @posts)] end)

      assert {:ok, [%OperationTask{id: 5, state: :failed}]} =
               Tasks.list_sync_tasks(@posts,
                 meilisearch_client: FinishingClient,
                 history: history
               )

      # Task state only moves forward, so the unfinished window has to be read first.
      assert Enum.map(History.received_reads(), & &1[:statuses]) ==
               ["enqueued,processing", "failed", "canceled", "succeeded"]
    end

    test "1,001 newer cancelled tasks never hide one older failure" do
      history = [
        History.task(1, "failed", index: @posts)
        | History.tasks(2..1_002, "canceled", index: @posts)
      ]

      assert {:ok, tasks} =
               Tasks.list_sync_tasks(@posts,
                 meilisearch_client: History.Client,
                 meilisearch_tasks: history
               )

      assert %OperationTask{state: :failed} = Enum.find(tasks, &(&1.id == 1))
      assert Enum.count(tasks, &(&1.state == :cancelled)) == 1_000
    end

    test "each window follows next until it reaches its cap" do
      assert {:ok, [%OperationTask{id: 3}, %OperationTask{id: 2}]} =
               Tasks.list_sync_tasks(@posts,
                 meilisearch_client: OnePerPageClient,
                 meilisearch_tasks: History.tasks(1..3, "succeeded", index: @posts),
                 task_history_limit: 2
               )
    end

    test "a cut failed window marks the history partial and names :failed" do
      assert {:ok, status} =
               Scrypath.sync_status(SearchablePost,
                 backend: Scrypath.Meilisearch,
                 sync_mode: :manual,
                 index_prefix: "tenant",
                 meilisearch_url: "http://localhost:7700",
                 meilisearch_client: History.Client,
                 meilisearch_tasks: History.tasks(1..2, "failed"),
                 task_history_limit: 1
               )

      assert %{truncated?: true, truncated_lists: [:failed]} = status.backend
      assert [%{id: 2}] = status.backend.failed
    end

    test "no read asks for index swap tasks" do
      assert {:ok, []} =
               Tasks.list_index_tasks(@posts,
                 meilisearch_client: History.Client,
                 meilisearch_tasks: []
               )

      reads = History.received_reads()

      refute Enum.any?(reads, &("indexSwap" in &1[:types]))
      assert length(reads) == 4
    end

    test "a first page with no results but a total above zero is hidden history, not empty" do
      assert {:error, {:task_history_not_visible, %{index_uid: @posts}}} =
               Tasks.list_sync_tasks(@posts,
                 meilisearch_client: HiddenHistoryClient
               )
    end

    test "hidden history in a later window is not reported as empty either" do
      assert {:error, {:task_history_not_visible, %{index_uid: @posts}}} =
               Tasks.list_sync_tasks(@posts,
                 meilisearch_client: History.Client,
                 meilisearch_tasks: %{"succeeded" => %{"results" => [], "total" => 2}}
               )
    end

    test "an empty answer without a total is an empty history" do
      assert {:ok, []} =
               Tasks.list_sync_tasks(@posts,
                 meilisearch_client: History.Client,
                 meilisearch_tasks: %{}
               )
    end

    test "a task outside a window's own statuses is dropped" do
      stray = History.task(9, "succeeded", index: @posts)

      assert {:ok, []} =
               Tasks.list_sync_tasks(@posts,
                 meilisearch_client: History.Client,
                 meilisearch_tasks: %{"failed" => %{"results" => [stray], "next" => nil}}
               )
    end
  end

  test "backend task failure returns a distinct failure shape", %{task_responses: agent} do
    Agent.update(agent, fn _ ->
      [
        {:ok,
         %{
           "uid" => 102,
           "status" => "failed",
           "error" => %{"code" => "index_not_found", "message" => "missing index"}
         }}
      ]
    end)

    assert {:error, {:task_failed, %OperationTask{id: 102, state: :failed, raw: raw} = task}} =
             Tasks.wait_for_task(
               %{uid: 102, status: "enqueued"},
               meilisearch_client: SequencedClient,
               task_responses: agent,
               inline_poll_interval: 1,
               inline_timeout: 400
             )

    assert task.source == :meilisearch
    assert raw["error"]["code"] == "index_not_found"
  end

  test "malformed initial payload returns an explicit invalid-task error", %{
    task_responses: agent
  } do
    assert {:error,
            {:invalid_task_payload,
             %{
               stage: :initial,
               task_uid: nil,
               problems: [uid: :missing_or_invalid],
               payload: payload
             }}} =
             Tasks.wait_for_task(
               %{"status" => "enqueued"},
               meilisearch_client: SequencedClient,
               task_responses: agent,
               inline_poll_interval: 1,
               inline_timeout: 50
             )

    assert payload == %{"status" => "enqueued"}
    refute_received {:client_task, _, _}
  end

  test "unknown status in a polled payload returns an explicit invalid-task error", %{
    task_responses: agent
  } do
    Agent.update(agent, fn _ ->
      [
        {:ok, %{"uid" => 301, "status" => "weird"}}
      ]
    end)

    assert {:error,
            {:invalid_task_payload,
             %{stage: :poll, task_uid: 301, problems: [status: :unknown], payload: payload}}} =
             Tasks.wait_for_task(
               %{uid: 301, status: "enqueued"},
               meilisearch_client: SequencedClient,
               task_responses: agent,
               inline_poll_interval: 1,
               inline_timeout: 50
             )

    assert payload == %{"uid" => 301, "status" => "weird"}
  end

  test "missing uid on a polled terminal task stays invalid instead of surfacing terminal tuples",
       %{
         task_responses: agent
       } do
    Agent.update(agent, fn _ ->
      [
        {:ok, %{"uid" => nil, "status" => "failed"}}
      ]
    end)

    assert {:error,
            {:invalid_task_payload,
             %{
               stage: :poll,
               task_uid: nil,
               problems: [uid: :missing_or_invalid],
               payload: payload
             }}} =
             Tasks.wait_for_task(
               %{uid: 301, status: "enqueued"},
               meilisearch_client: SequencedClient,
               task_responses: agent,
               inline_poll_interval: 1,
               inline_timeout: 50
             )

    assert payload == %{"uid" => nil, "status" => "failed"}
  end

  test "timeout while polling returns a distinct timeout error", %{task_responses: agent} do
    Agent.update(agent, fn _ ->
      List.duplicate({:ok, %{"uid" => 103, "status" => "processing"}}, 6)
    end)

    assert {:error, {:timeout, %OperationTask{id: 103, state: status, raw: raw}}} =
             Tasks.wait_for_task(
               %{uid: 103, status: "enqueued"},
               meilisearch_client: SequencedClient,
               task_responses: agent,
               inline_poll_interval: 5,
               inline_timeout: 10
             )

    assert status in [:enqueued, :processing]
    assert (raw["status"] || raw[:status]) in ["enqueued", "processing"]
  end

  test "cancelled backend tasks return a distinct cancellation error", %{task_responses: agent} do
    Agent.update(agent, fn _ ->
      [
        {:ok,
         %{
           "uid" => 104,
           "status" => "canceled",
           "type" => "documentDeletion",
           "canceledBy" => %{"uid" => 7}
         }}
      ]
    end)

    assert {:error, {:cancelled, %OperationTask{id: 104, state: :cancelled, raw: raw} = task}} =
             Tasks.wait_for_task(
               %{uid: 104, status: "enqueued", type: "documentDeletion"},
               meilisearch_client: SequencedClient,
               task_responses: agent,
               inline_poll_interval: 1,
               inline_timeout: 50
             )

    assert task.metadata.type == "documentDeletion"
    assert raw["canceledBy"]["uid"] == 7
  end

  test "transport errors from polling propagate unchanged", %{task_responses: agent} do
    Agent.update(agent, fn _ ->
      [
        {:error, :econnrefused}
      ]
    end)

    assert {:error, :econnrefused} =
             Tasks.wait_for_task(
               %{uid: 105, status: "enqueued"},
               meilisearch_client: SequencedClient,
               task_responses: agent,
               inline_poll_interval: 1,
               inline_timeout: 50
             )
  end

  defmodule RecordingClient do
    def upsert_documents(index, documents, config) do
      send(self(), {:client_upsert, index, documents, config})

      {:ok,
       %{
         "taskUid" => 17,
         "indexUid" => index,
         "status" => "enqueued",
         "type" => "documentAdditionOrUpdate"
       }}
    end
  end

  test "Scrypath.Meilisearch keeps the public namespace while delegating writes through operations" do
    documents = [%Scrypath.Document{id: 1, data: %{title: "One"}, source: :fields}]

    assert {:ok,
            %{
              index: "tenant_searchable_post",
              document_ids: [1],
              task: %{uid: 17, status: :enqueued}
            }} =
             Scrypath.Meilisearch.upsert_documents(SearchablePost, documents,
               index_prefix: "tenant",
               meilisearch_client: RecordingClient
             )

    assert {:ok, %Scrypath.Operations.Result{} = result} =
             Scrypath.Meilisearch.Operations.upsert_documents(SearchablePost, documents,
               index_prefix: "tenant",
               meilisearch_client: RecordingClient
             )

    assert %OperationTask{id: 17, state: :enqueued} = result.task
    assert_received {:client_upsert, "tenant_searchable_post", ^documents, _}
  end
end
