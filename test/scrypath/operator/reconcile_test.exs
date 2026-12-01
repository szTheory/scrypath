defmodule Scrypath.Operator.ReconcileTest do
  use ExUnit.Case, async: true

  alias Scrypath.Operator.Reconcile
  alias Scrypath.Operator.RecoveryAction
  alias Scrypath.Operator.ReasonClassCounts
  alias Scrypath.TestSupport.MeilisearchTaskHistory, as: History

  # Tasks are served as the server serves them; `get_index/2` answers what the test planted
  # and 404 for any other index.
  defmodule AgedIndexClient do
    defdelegate tasks(filters, config), to: History.Client

    def get_index(index, _config) do
      send(self(), {:index_read, index})

      Map.get(
        Process.get(:reconcile_test_indexes, %{}),
        index,
        {:error, {:http_error, 404, %{"code" => "index_not_found"}}}
      )
    end
  end

  defmodule ReconcileMeilisearchClient do
    def get_index(index, _config), do: History.index(index)

    def get_settings(_index, _config) do
      case Process.get(:reconcile_test_get_settings) do
        nil -> {:ok, %{}}
        resp -> resp
      end
    end

    def tasks(filters, config) do
      tasks =
        Keyword.get(config, :meilisearch_tasks, [])
        |> Enum.filter(fn task ->
          index_uid = task["indexUid"] || task[:indexUid] || task["index_uid"] || task[:index_uid]
          type = task["type"] || task[:type]
          index_uid in filters[:index_uids] and type in filters[:types]
        end)

      {:ok, %{results: tasks}}
    end
  end

  defmodule ReconcileObanInspector do
    def list_jobs(_schema_module, config) do
      {:ok, Keyword.get(config, :oban_jobs, [])}
    end
  end

  defmodule RecordingOban do
    def insert(changeset) do
      job = Ecto.Changeset.apply_changes(changeset)
      send(self(), {:oban_insert, job})
      {:ok, %{job | id: 1201, state: "available"}}
    end
  end

  test "reconcile_sync/2 returns a report-first view of failed work and reindex visibility" do
    assert {:ok, %Reconcile{} = report} =
             Scrypath.reconcile_sync(SearchablePost,
               backend: Scrypath.Meilisearch,
               sync_mode: :oban,
               index_prefix: "tenant",
               target_index: "tenant_searchable_post__reindex",
               meilisearch_url: "http://localhost:7700",
               meilisearch_client: ReconcileMeilisearchClient,
               meilisearch_tasks: [
                 %{
                   "uid" => 801,
                   "status" => "failed",
                   "type" => "documentAdditionOrUpdate",
                   "indexUid" => "tenant_searchable_post",
                   "error" => %{"message" => "write failed"}
                 },
                 %{
                   "uid" => 901,
                   "status" => "processing",
                   "type" => "documentAdditionOrUpdate",
                   "indexUid" => "tenant_searchable_post__reindex"
                 },
                 %{
                   "uid" => 902,
                   "status" => "succeeded",
                   "type" => "settingsUpdate",
                   "indexUid" => "tenant_searchable_post__reindex"
                 }
               ],
               oban: RecordingOban,
               oban_queue: :search_sync,
               oban_inspector: ReconcileObanInspector,
               oban_jobs: [
                 %{
                   id: 1001,
                   state: "retryable",
                   worker: "Scrypath.Oban.UpsertWorker",
                   queue: "search_sync",
                   args: %{
                     "operation" => "upsert",
                     "schema" => "Elixir.SearchablePost",
                     "backend" => "Elixir.Scrypath.Meilisearch",
                     "index" => "tenant_searchable_post",
                     "document_count" => 1,
                     "document_ids" => [1],
                     "documents" => [
                       %{"id" => 1, "data" => %{"title" => "One"}, "source" => "fields"}
                     ]
                   }
                 }
               ]
             )

    assert report.index == "tenant_searchable_post"
    assert Enum.member?(report.drift_signals, :failed_sync_work)
    assert Enum.member?(report.drift_signals, :reindex_in_progress)
    assert report.reindex.live_index == "tenant_searchable_post"
    assert report.reindex.target_index == "tenant_searchable_post__reindex"
    assert report.reindex.task_state == :pending
    # A pending rebuild offers the retries and no repair: never another rebuild.
    assert report.actions |> Enum.map(& &1.kind) |> Enum.uniq() == [:retry]
    assert %ReasonClassCounts{} = report.failed_work_counts
    assert report.failed_work_counts.total == length(report.failed_work)

    assert MapSet.equal?(
             MapSet.new(Map.keys(report.failed_work_counts.by_class)),
             MapSet.new([
               :transport,
               :validation,
               :backend_rejected,
               :queue_exhausted,
               :unknown
             ])
           )

    assert report.index_contract_drift == nil

    refute_received {:oban_insert, _}
  end

  test "reconcile target readiness stays unknown for cancelled and unknown tasks and sees deletions" do
    cases = [
      {"canceled", "indexCreation", :unknown},
      {"enqueued", "documentDeletion", :pending},
      {"failed", "documentDeletion", :failed}
    ]

    for {status, type, expected} <- cases do
      task = %{
        "uid" => 980,
        "status" => status,
        "type" => type,
        "indexUid" => "tenant_searchable_post__reindex"
      }

      assert {:ok, report} =
               Scrypath.reconcile_sync(SearchablePost,
                 backend: Scrypath.Meilisearch,
                 sync_mode: :manual,
                 index_prefix: "tenant",
                 target_index: "tenant_searchable_post__reindex",
                 meilisearch_url: "http://localhost:7700",
                 meilisearch_client: ReconcileMeilisearchClient,
                 meilisearch_tasks: [task]
               )

      assert report.reindex.task_state == expected
    end

    assert {:error, {:invalid_task_payload, %{problems: [status: :unknown]}}} =
             Scrypath.reconcile_sync(SearchablePost,
               backend: Scrypath.Meilisearch,
               sync_mode: :manual,
               index_prefix: "tenant",
               target_index: "tenant_searchable_post__reindex",
               meilisearch_url: "http://localhost:7700",
               meilisearch_client: ReconcileMeilisearchClient,
               meilisearch_tasks: [
                 %{
                   "uid" => 981,
                   "status" => "unrecognized-status",
                   "type" => "settingsUpdate",
                   "indexUid" => "tenant_searchable_post__reindex"
                 }
               ]
             )
  end

  test "reconcile_sync/2 only mutates when an explicit action is provided" do
    action =
      RecoveryAction.new(
        kind: :retry,
        schema: SearchablePost,
        backend: Scrypath.Meilisearch,
        mode: :oban,
        operation: :delete,
        index: "tenant_searchable_post",
        reference: %{
          queue: "search_sync",
          payload: %{
            "operation" => "delete",
            "document_count" => 1,
            "document_ids" => ["post:7"]
          }
        }
      )

    assert {:ok, result} =
             Scrypath.reconcile_sync(SearchablePost,
               action: action,
               backend: Scrypath.Meilisearch,
               sync_mode: :oban,
               index_prefix: "tenant",
               oban: RecordingOban,
               oban_queue: :search_sync
             )

    assert result.mode == :oban
    assert_received {:oban_insert, job}
    assert job.worker == "Scrypath.Oban.DeleteWorker"
  end

  describe "history past 1,000 tasks" do
    test "reconcile returns the older failure, flags its status and keeps the counts shape" do
      assert {:ok, %Reconcile{} = report} =
               history_reconcile(meilisearch_tasks: History.long_history())

      assert [%{id: 1, state: :failed}] = report.failed_work
      assert [%{id: 1}] = report.status.backend.failed
      assert %{truncated?: true, truncated_lists: []} = report.status.backend
      assert %ReasonClassCounts{total: 1} = report.failed_work_counts

      assert report.failed_work_counts |> Map.from_struct() |> Map.keys() |> Enum.sort() ==
               [:by_class, :total, :version]
    end

    test "reindex visibility reads one task per status, whatever the history limit" do
      target = "tenant_searchable_post__reindex"

      history = [
        History.task(1, "failed", index: target) | History.tasks(2..6, "succeeded", index: target)
      ]

      assert {:ok, %Reconcile{} = report} =
               history_reconcile(meilisearch_tasks: history, task_history_limit: 5_000)

      assert report.reindex.observed?
      assert report.reindex.task_state == :failed
      assert report.reindex.last_task.id == 6

      # Cutting these reads is how they work, so it never marks the report partial.
      assert %{truncated?: false, truncated_lists: []} = report.status.backend

      reads = Enum.filter(History.received_reads(), &(&1[:index_uids] == [target]))

      assert Enum.map(reads, &{&1[:statuses], &1[:limit]}) == [
               {"enqueued,processing", 1},
               {"failed", 1},
               {"canceled", 1},
               {"succeeded", 1}
             ]
    end

    defp history_reconcile(opts) do
      Scrypath.reconcile_sync(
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

  @live "tenant_searchable_post"
  @target "tenant_searchable_post__reindex"
  @earlier "2026-01-01T10:00:00.000000001Z"
  @later "2026-01-02T10:00:00.000000001Z"

  defp aged(live_created_at, target_created_at) do
    %{@live => index_answer(live_created_at), @target => index_answer(target_created_at)}
  end

  defp index_answer({:error, _reason} = error), do: error
  defp index_answer(nil), do: {:ok, %{}}
  defp index_answer(created_at), do: {:ok, %{"createdAt" => created_at}}

  defp target_task(uid, status, enqueued_at \\ nil) do
    task = History.task(uid, status, index: @target)
    if enqueued_at, do: Map.put(task, "enqueuedAt", enqueued_at), else: task
  end

  defp aged_reconcile(indexes, tasks, opts \\ []) do
    Process.put(:reconcile_test_indexes, indexes)

    assert {:ok, %Reconcile{} = report} =
             Scrypath.reconcile_sync(
               SearchablePost,
               Keyword.merge(
                 [
                   backend: Scrypath.Meilisearch,
                   sync_mode: :manual,
                   index_prefix: "tenant",
                   meilisearch_url: "http://localhost:7700",
                   meilisearch_client: AgedIndexClient,
                   meilisearch_tasks: tasks
                 ],
                 opts
               )
             )

    report
  end

  defp action_kinds(report), do: report.actions |> Enum.map(& &1.kind) |> Enum.uniq()

  describe "cutover by index age" do
    test "a prepared index older than the live index reads as cut over" do
      report = aged_reconcile(aged(@later, @earlier), [target_task(10, "succeeded")])

      assert %{observed?: true, task_state: :completed, cutover: :completed} = report.reindex
      assert :reindex_visibility_available in report.drift_signals
      assert report.actions == []
    end

    test "a prepared index created at the same moment as live counts as not newer" do
      report = aged_reconcile(aged(@earlier, @earlier), [target_task(10, "succeeded")])

      assert report.reindex.cutover == :completed
    end

    test "a prepared index newer than live has not been cut over" do
      report = aged_reconcile(aged(@earlier, @later), [target_task(10, "succeeded")])

      assert %{observed?: true, task_state: :completed, cutover: :not_started} = report.reindex
    end

    test "a prepared index that no longer exists is unobserved" do
      indexes = %{@live => index_answer(@later)}
      report = aged_reconcile(indexes, [target_task(10, "succeeded")])

      assert %{observed?: false, task_state: :idle, cutover: :not_started} = report.reindex
      refute :reindex_visibility_available in report.drift_signals
    end

    test "a pending task stays pending when the prepared index cannot be read" do
      indexes = %{@live => index_answer(@later)}
      report = aged_reconcile(indexes, [target_task(10, "processing")])

      assert %{observed?: false, task_state: :pending, cutover: :not_started} = report.reindex
      assert :reindex_in_progress in report.drift_signals
      assert report.actions == []
    end

    test "a failed index read or an unreadable creation time is unobserved" do
      offline = {:error, {:transport_error, %RuntimeError{message: "connection closed"}}}

      cases = [
        {"the prepared index cannot be read", aged(@later, offline)},
        {"the live index cannot be read", aged(offline, @earlier)},
        {"there is no live index", %{@target => index_answer(@earlier)}},
        {"the live index has no creation time", aged(nil, @earlier)},
        {"the prepared index has an unreadable creation time", aged(@later, "yesterday")}
      ]

      for {label, indexes} <- cases do
        report = aged_reconcile(indexes, [target_task(10, "succeeded")])

        assert %{observed?: false, cutover: :not_started} = report.reindex, label
      end
    end

    test "no index is read when the prepared index has no task history" do
      report = aged_reconcile(aged(@earlier, @later), [])

      assert %{observed?: false, task_state: :idle, cutover: :not_started} = report.reindex
      refute_received {:index_read, _}
    end
  end

  describe "task state belongs to the index that holds the name" do
    @before "2026-01-02T09:59:59.999999999Z"
    @after_creation "2026-01-02T10:00:05.000000001Z"

    test "a failed task from before the prepared index was created does not count" do
      tasks = [target_task(10, "failed", @before), target_task(11, "succeeded", @after_creation)]

      assert aged_reconcile(aged(@earlier, @later), tasks).reindex.task_state == :completed
    end

    test "a failed task enqueued at or after the creation counts" do
      for enqueued_at <- [@later, @after_creation] do
        tasks = [target_task(10, "failed", enqueued_at)]

        assert aged_reconcile(aged(@earlier, @later), tasks).reindex.task_state == :failed
      end
    end

    test "a task with a missing or unreadable enqueue time counts" do
      for enqueued_at <- [nil, "yesterday"] do
        tasks = [target_task(10, "failed", enqueued_at)]

        assert aged_reconcile(aged(@earlier, @later), tasks).reindex.task_state == :failed
      end
    end

    test "only tasks from before the creation leave the prepared index idle" do
      report = aged_reconcile(aged(@earlier, @later), [target_task(10, "succeeded", @before)])

      assert %{observed?: true, task_state: :idle, last_task: %{id: 10}} = report.reindex
    end
  end

  describe "no rebuild is offered" do
    test "a cut over index with failed live work offers a backfill, never a reindex" do
      tasks = [History.task(1, "failed", index: @live), target_task(10, "succeeded")]
      report = aged_reconcile(aged(@later, @earlier), tasks)

      assert report.reindex.cutover == :completed
      assert action_kinds(report) == [:backfill]
    end

    test "a cut over index with a retryable job offers the retry and a backfill" do
      job = %{
        id: 1001,
        state: "retryable",
        worker: "Scrypath.Oban.UpsertWorker",
        queue: "search_sync",
        args: %{
          "operation" => "upsert",
          "schema" => "Elixir.SearchablePost",
          "index" => @live,
          "repo" => "Elixir.Scrypath.TestSupport.FakeRepo",
          "document_ids" => [1],
          "document_count" => 1
        }
      }

      report =
        aged_reconcile(aged(@later, @earlier), [target_task(10, "succeeded")],
          sync_mode: :oban,
          oban: RecordingOban,
          oban_queue: :search_sync,
          oban_inspector: ReconcileObanInspector,
          oban_jobs: [job]
        )

      assert report.reindex.cutover == :completed
      assert action_kinds(report) == [:retry, :backfill]
    end

    test "a cut over index with nothing failed offers nothing" do
      report = aged_reconcile(aged(@later, @earlier), [target_task(10, "succeeded")])

      assert report.reindex.cutover == :completed
      assert report.actions == []
    end
  end

  describe "index_contract_drift opt-in (Phase 27)" do
    alias Scrypath.Meilisearch.Settings
    alias Scrypath.Operator.IndexContractDrift.Report

    setup do
      on_exit(fn -> Process.delete(:reconcile_test_get_settings) end)
      :ok
    end

    test "default path leaves index_contract_drift nil (027-CONTEXT D-05)" do
      assert {:ok, %Reconcile{index_contract_drift: nil}} =
               Scrypath.reconcile_sync(SearchablePost,
                 backend: Scrypath.Meilisearch,
                 sync_mode: :manual,
                 index_prefix: "tenant",
                 meilisearch_url: "http://localhost:7700",
                 meilisearch_client: ReconcileMeilisearchClient,
                 meilisearch_tasks: []
               )
    end

    test "include_index_contract_drift: true attaches report from live settings stub" do
      config =
        Scrypath.Config.resolve!(
          backend: Scrypath.Meilisearch,
          sync_mode: :manual,
          index_prefix: "tenant",
          meilisearch_url: "http://localhost:7700",
          meilisearch_client: ReconcileMeilisearchClient
        )

      declared_wire =
        Settings.resolve(SearchablePost, config)
        |> Settings.translate_settings()

      applied =
        Map.merge(declared_wire, %{
          "searchableAttributes" =>
            SearchablePost |> Scrypath.schema_fields() |> Enum.map(&Atom.to_string/1),
          "filterableAttributes" =>
            SearchablePost.__scrypath__(:filterable) |> Enum.map(&Atom.to_string/1),
          "sortableAttributes" =>
            SearchablePost.__scrypath__(:sortable) |> Enum.map(&Atom.to_string/1),
          "faceting" => %{}
        })

      Process.put(:reconcile_test_get_settings, {:ok, applied})

      assert {:ok, %Reconcile{index_contract_drift: %Report{version: 1} = drift}} =
               Scrypath.reconcile_sync(SearchablePost,
                 backend: Scrypath.Meilisearch,
                 sync_mode: :manual,
                 index_prefix: "tenant",
                 meilisearch_url: "http://localhost:7700",
                 meilisearch_client: ReconcileMeilisearchClient,
                 meilisearch_tasks: [],
                 include_index_contract_drift: true
               )

      assert drift.dimensions.settings.match
    end

    test "include_index_contract_drift: true propagates index read failures" do
      Process.put(:reconcile_test_get_settings, {:error, {:http_error, 404, %{}}})

      assert {:error, :index_not_found} =
               Scrypath.reconcile_sync(SearchablePost,
                 backend: Scrypath.Meilisearch,
                 sync_mode: :manual,
                 index_prefix: "tenant",
                 meilisearch_url: "http://localhost:7700",
                 meilisearch_client: ReconcileMeilisearchClient,
                 meilisearch_tasks: [],
                 include_index_contract_drift: true
               )
    end
  end
end
