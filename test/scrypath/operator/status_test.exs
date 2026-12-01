defmodule Scrypath.Operator.StatusTest do
  use ExUnit.Case, async: true

  alias Scrypath.Operator.State
  alias Scrypath.Operator.Status
  alias Scrypath.TestSupport.MeilisearchTaskHistory, as: History

  defmodule StatusMeilisearchClient do
    def tasks(filters, config) do
      send(self(), {:meilisearch_tasks, filters, config})
      {:ok, %{results: Keyword.get(config, :meilisearch_tasks, [])}}
    end
  end

  defmodule StatusObanInspector do
    def list_jobs(schema_module, config) do
      send(self(), {:oban_jobs, schema_module, config})
      {:ok, Keyword.get(config, :oban_jobs, [])}
    end
  end

  test "Scrypath.sync_status/2 returns a Scrypath-owned status struct without raw backend or queue payloads" do
    assert {:ok, %Status{} = status} =
             Scrypath.sync_status(SearchablePost,
               backend: Scrypath.Meilisearch,
               sync_mode: :manual,
               index_prefix: "tenant",
               meilisearch_url: "http://localhost:7700",
               meilisearch_client: StatusMeilisearchClient,
               meilisearch_tasks: [
                 %{
                   "uid" => 101,
                   "status" => "enqueued",
                   "type" => "documentAdditionOrUpdate",
                   "indexUid" => "tenant_searchable_post"
                 },
                 %{
                   "uid" => 102,
                   "status" => "failed",
                   "type" => "documentDeletion",
                   "indexUid" => "tenant_searchable_post",
                   "error" => %{"code" => "index_not_found"}
                 },
                 %{
                   "uid" => 103,
                   "status" => "succeeded",
                   "type" => "documentAdditionOrUpdate",
                   "indexUid" => "tenant_searchable_post",
                   "finishedAt" => "2026-04-16T18:00:00Z"
                 }
               ]
             )

    assert status.schema == SearchablePost
    assert status.mode == :manual
    assert status.index == "tenant_searchable_post"
    assert [%State{id: 101, state: :pending, source: :meilisearch}] = status.backend.pending
    assert [%State{id: 102, state: :failed, source: :meilisearch}] = status.backend.failed

    assert %State{id: 103, state: :completed, source: :meilisearch} =
             status.backend.last_succeeded

    assert status.queue.observed? == false
    assert status.queue.pending == []
    assert status.queue.retrying == []
    assert status.queue.failed == []
    assert status.queue.last_succeeded == nil

    refute Map.has_key?(Map.from_struct(hd(status.backend.pending)), :raw)
    refute Map.has_key?(Map.from_struct(status.backend.last_succeeded), :raw)

    assert_received {:meilisearch_tasks, filters, _config}
    assert filters[:index_uids] == ["tenant_searchable_post"]
  end

  test "oban mode reports queue state separately from backend state" do
    assert {:ok, %Status{} = status} =
             Scrypath.sync_status(SearchablePost,
               backend: Scrypath.Meilisearch,
               sync_mode: :oban,
               index_prefix: "tenant",
               meilisearch_url: "http://localhost:7700",
               meilisearch_client: StatusMeilisearchClient,
               meilisearch_tasks: [
                 %{
                   "uid" => 201,
                   "status" => "processing",
                   "type" => "documentAdditionOrUpdate",
                   "indexUid" => "tenant_searchable_post"
                 }
               ],
               oban: Scrypath.SyncTest.ReadyOban,
               oban_queue: :search_sync,
               oban_inspector: StatusObanInspector,
               oban_jobs: [
                 %{
                   id: 301,
                   state: "available",
                   worker: "Scrypath.Oban.UpsertWorker",
                   queue: "search_sync"
                 },
                 %{
                   id: 302,
                   state: "retryable",
                   worker: "Scrypath.Oban.UpsertWorker",
                   queue: "search_sync",
                   attempted_at: ~U[2026-04-16 18:10:00Z]
                 },
                 %{
                   id: 303,
                   state: "discarded",
                   worker: "Scrypath.Oban.DeleteWorker",
                   queue: "search_sync"
                 }
               ]
             )

    assert [%State{id: 201, state: :pending}] = status.backend.pending
    assert status.backend.failed == []
    assert status.backend.last_succeeded == nil

    assert status.queue.observed? == true
    assert [%State{id: 301, state: :queued, source: :oban}] = status.queue.pending
    assert [%State{id: 302, state: :retrying, source: :oban}] = status.queue.retrying
    assert [%State{id: 303, state: :failed, source: :oban}] = status.queue.failed
    assert status.queue.last_succeeded == nil

    assert_received {:oban_jobs, SearchablePost, _config}
  end

  test "an empty successful Oban inspection is observed without implying queue use or success" do
    assert {:ok, %Status{} = status} =
             Scrypath.sync_status(SearchablePost,
               backend: Scrypath.Meilisearch,
               sync_mode: :oban,
               index_prefix: "tenant",
               meilisearch_url: "http://localhost:7700",
               meilisearch_client: StatusMeilisearchClient,
               meilisearch_tasks: [],
               oban: Scrypath.SyncTest.ReadyOban,
               oban_queue: :search_sync,
               oban_inspector: StatusObanInspector,
               oban_jobs: []
             )

    assert status.queue.observed? == true
    assert status.queue.last_succeeded == nil
    assert status.queue.pending == []
    assert status.queue.retrying == []
    assert status.queue.failed == []
  end

  test "last success stays nil when Scrypath cannot observe it for the chosen mode" do
    assert {:ok, %Status{} = status} =
             Scrypath.sync_status(SearchablePost,
               backend: Scrypath.Meilisearch,
               sync_mode: :inline,
               index_prefix: "tenant",
               meilisearch_url: "http://localhost:7700",
               meilisearch_client: StatusMeilisearchClient,
               meilisearch_tasks: []
             )

    assert status.backend.pending == []
    assert status.backend.failed == []
    assert status.backend.last_succeeded == nil
    assert status.queue.observed? == false
    assert status.queue.last_succeeded == nil
  end

  test "a hand-built status carries the queue read keys with defaults" do
    status =
      Status.new(schema: SearchablePost, mode: :oban, index: "tenant_searchable_post")

    assert %{
             observed?: false,
             not_observed_reason: nil,
             truncated?: false,
             truncated_lists: []
           } = status.queue
  end

  test "inline and manual status say the queue was not observed because of the sync mode" do
    for mode <- [:inline, :manual] do
      assert {:ok, status} =
               Scrypath.sync_status(SearchablePost,
                 backend: Scrypath.Meilisearch,
                 sync_mode: mode,
                 index_prefix: "tenant",
                 meilisearch_url: "http://localhost:7700",
                 meilisearch_client: StatusMeilisearchClient,
                 meilisearch_tasks: []
               )

      assert %{
               observed?: false,
               not_observed_reason: :sync_mode,
               truncated?: false,
               truncated_lists: []
             } = status.queue
    end
  end

  test "an inspector's queue answer is observed, gives no reason and is not marked cut" do
    assert {:ok, status} =
             Scrypath.sync_status(SearchablePost,
               backend: Scrypath.Meilisearch,
               sync_mode: :oban,
               index_prefix: "tenant",
               meilisearch_url: "http://localhost:7700",
               meilisearch_client: StatusMeilisearchClient,
               meilisearch_tasks: [],
               oban: Scrypath.SyncTest.ReadyOban,
               oban_queue: :search_sync,
               oban_inspector: StatusObanInspector,
               oban_jobs: []
             )

    assert %{
             observed?: true,
             not_observed_reason: nil,
             truncated?: false,
             truncated_lists: []
           } = status.queue
  end

  describe "history past 1,000 tasks" do
    test "status returns the older failure and flags the history partial" do
      assert {:ok, status} = history_status(meilisearch_tasks: History.long_history())

      assert [%State{id: 1, state: :failed}] = status.backend.failed
      assert %{truncated?: true, truncated_lists: []} = status.backend
      assert status.backend.pending == []
      assert %State{id: 1_201, state: :completed} = status.backend.last_succeeded
    end

    test "a history that was read in full is not flagged" do
      assert {:ok, status} =
               history_status(meilisearch_tasks: History.tasks(1..2, "failed"))

      assert %{truncated?: false, truncated_lists: []} = status.backend
    end

    test "a cut pending window stays named when its task finished before the read ended" do
      pages = %{
        "enqueued,processing" => %{"results" => [History.task(5, "processing")], "next" => 4},
        "succeeded" => %{"results" => [History.task(5, "succeeded")], "next" => nil}
      }

      assert {:ok, status} =
               history_status(meilisearch_tasks: pages, task_history_limit: 1)

      assert status.backend.pending == []
      assert %{truncated?: true, truncated_lists: [:pending]} = status.backend
    end

    test "a cut canceled window names the failed list" do
      assert {:ok, status} =
               history_status(
                 meilisearch_tasks: History.tasks(1..2, "canceled"),
                 task_history_limit: 1
               )

      assert [%State{id: 2, state: :failed}] = status.backend.failed
      assert %{truncated?: true, truncated_lists: [:failed]} = status.backend
    end

    test "a hand-built status says its history is complete" do
      status = Status.new(schema: SearchablePost, mode: :manual, index: "tenant_searchable_post")

      assert %{truncated?: false, truncated_lists: []} = status.backend
    end

    defp history_status(opts) do
      Scrypath.sync_status(
        SearchablePost,
        Keyword.merge(
          [
            backend: Scrypath.Meilisearch,
            sync_mode: :manual,
            index_prefix: "tenant",
            meilisearch_url: "http://localhost:7700",
            meilisearch_client: History.Client
          ],
          opts
        )
      )
    end
  end

  test "completed task state preserves validated source ISO precision and offset" do
    source_iso = "2026-10-04T13:02:05.123456-04:00"

    assert %State{at: at, metadata: %{source_iso: ^source_iso}} =
             State.from_backend_task(%{
               "uid" => 401,
               "status" => "succeeded",
               "type" => "documentAdditionOrUpdate",
               "indexUid" => "tenant_searchable_post",
               "finishedAt" => source_iso
             })

    {:ok, parsed_source, _offset} = DateTime.from_iso8601(source_iso)
    assert DateTime.compare(at, parsed_source) == :eq
  end

  test "queue completion state serializes its actual DateTime precision and offset" do
    {:ok, completed_at, _offset} = DateTime.from_iso8601("2026-10-05T11:12:13.456-04:00")

    assert %State{at: ^completed_at, metadata: %{source_iso: source_iso}} =
             State.from_queue_job(%{
               id: 402,
               state: "completed",
               worker: "Scrypath.Oban.UpsertWorker",
               queue: "search_sync",
               completed_at: completed_at
             })

    assert source_iso == DateTime.to_iso8601(completed_at)
  end
end
