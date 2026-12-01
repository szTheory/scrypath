defmodule Scrypath.Operator.FailedWorkTest do
  use ExUnit.Case, async: false

  alias Scrypath.Operator.FailedSyncWorkInspection
  alias Scrypath.Operator.FailedWork
  alias Scrypath.Operator.ReasonClassCounts
  alias Scrypath.Operator.RecoveryAction
  alias Scrypath.TestSupport.MeilisearchTaskHistory, as: History

  defmodule FailedWorkMeilisearchClient do
    def tasks(_filters, config) do
      {:ok, %{results: Keyword.get(config, :meilisearch_tasks, [])}}
    end
  end

  defmodule FailedWorkObanInspector do
    def list_jobs(_schema_module, config) do
      {:ok, Keyword.get(config, :oban_jobs, [])}
    end
  end

  defmodule RecordingOban do
    def insert(changeset) do
      job = Ecto.Changeset.apply_changes(changeset)
      send(self(), {:oban_insert, job})
      {:ok, %{job | id: 991, state: "available"}}
    end
  end

  def fw_observed_handler(_event, measurements, metadata, parent) do
    send(parent, {:failed_work_observed, measurements, metadata})
  end

  test "failed_sync_work/2 returns Scrypath-owned entries for backend and queue failures" do
    parent = self()
    handler_id = "failed-work-telemetry-#{System.unique_integer([:positive])}"

    :telemetry.attach(
      handler_id,
      [:scrypath, :operator, :failed_work, :observed],
      &__MODULE__.fw_observed_handler/4,
      parent
    )

    on_exit(fn -> :telemetry.detach(handler_id) end)

    assert {:ok, failed_work} =
             Scrypath.failed_sync_work(SearchablePost,
               backend: Scrypath.Meilisearch,
               sync_mode: :oban,
               index_prefix: "tenant",
               meilisearch_url: "http://localhost:7700",
               meilisearch_client: FailedWorkMeilisearchClient,
               meilisearch_tasks: [
                 %{
                   "uid" => 401,
                   "status" => "failed",
                   "type" => "documentAdditionOrUpdate",
                   "indexUid" => "tenant_searchable_post",
                   "error" => %{"message" => "index missing"}
                 }
               ],
               oban: RecordingOban,
               oban_queue: :search_sync,
               oban_inspector: FailedWorkObanInspector,
               oban_jobs: [
                 %{
                   id: 501,
                   state: "retryable",
                   scheduled_at: ~U[2026-01-02 03:04:05Z],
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
                 },
                 %{
                   id: 502,
                   state: "discarded",
                   scheduled_at: ~U[2026-01-01 00:00:00Z],
                   worker: "Scrypath.Oban.DeleteWorker",
                   queue: "search_sync",
                   args: %{
                     "operation" => "delete",
                     "schema" => "Elixir.SearchablePost",
                     "backend" => "Elixir.Scrypath.Meilisearch",
                     "index" => "tenant_searchable_post",
                     "document_count" => 1,
                     "document_ids" => ["post:7"]
                   }
                 }
               ]
             )

    assert [
             %FailedWork{} = backend_failure,
             %FailedWork{} = retryable_job,
             %FailedWork{} = discarded_job
           ] =
             failed_work

    assert backend_failure.source == :meilisearch
    assert backend_failure.operation == :upsert
    assert backend_failure.state == :failed
    assert backend_failure.retryable? == false
    assert backend_failure.reason == "index missing"
    refute Map.has_key?(backend_failure.metadata, :raw)

    assert retryable_job.source == :oban
    assert retryable_job.state == :retrying
    assert retryable_job.retryable? == true
    assert %RecoveryAction{} = retryable_job.recovery
    assert retryable_job.next_attempt_at == ~U[2026-01-02 03:04:05Z]

    assert discarded_job.source == :oban
    assert discarded_job.state == :failed
    assert discarded_job.next_attempt_at == nil
    assert backend_failure.next_attempt_at == nil
    assert discarded_job.retryable? == true
    assert %RecoveryAction{} = discarded_job.recovery

    for _ <- 1..3 do
      assert_receive {:failed_work_observed, %{count: 1}, meta}

      assert meta.reason_class in [
               :validation,
               :backend_rejected,
               :transport,
               :queue_exhausted,
               :unknown
             ]

      assert meta.schema == SearchablePost
      assert meta.mode in [:inline, :oban, :manual]
      assert Map.has_key?(meta, :operation)
      assert Map.has_key?(meta, :retryable?)
    end

    refute_receive {:failed_work_observed, _, _}
  end

  test "backend rows keep attempt fields nil and classify Meilisearch error.type" do
    assert {:ok, [%FailedWork{} = row]} =
             Scrypath.failed_sync_work(SearchablePost,
               backend: Scrypath.Meilisearch,
               sync_mode: :inline,
               index_prefix: "tenant",
               meilisearch_url: "http://localhost:7700",
               meilisearch_client: FailedWorkMeilisearchClient,
               meilisearch_tasks: [
                 %{
                   "uid" => 801,
                   "status" => "failed",
                   "type" => "documentAdditionOrUpdate",
                   "indexUid" => "tenant_searchable_post",
                   "error" => %{
                     "type" => "invalid_request",
                     "code" => "invalid_document_id",
                     "message" => "bad id"
                   }
                 }
               ]
             )

    assert row.reason_class == :validation
    assert row.attempt == nil
    assert row.max_attempts == nil
    assert row.last_attempt_at == row.failed_at
  end

  test "internal and auth backend errors map to backend_rejected and transport" do
    assert {:ok, [%FailedWork{reason_class: :backend_rejected}]} =
             Scrypath.failed_sync_work(SearchablePost,
               backend: Scrypath.Meilisearch,
               sync_mode: :inline,
               index_prefix: "tenant",
               meilisearch_url: "http://localhost:7700",
               meilisearch_client: FailedWorkMeilisearchClient,
               meilisearch_tasks: [
                 %{
                   "uid" => 802,
                   "status" => "failed",
                   "type" => "documentDeletion",
                   "indexUid" => "tenant_searchable_post",
                   "error" => %{"type" => "internal", "message" => "disk"}
                 }
               ]
             )

    assert {:ok, [%FailedWork{reason_class: :transport}]} =
             Scrypath.failed_sync_work(SearchablePost,
               backend: Scrypath.Meilisearch,
               sync_mode: :inline,
               index_prefix: "tenant",
               meilisearch_url: "http://localhost:7700",
               meilisearch_client: FailedWorkMeilisearchClient,
               meilisearch_tasks: [
                 %{
                   "uid" => 803,
                   "status" => "failed",
                   "type" => "documentDeletion",
                   "indexUid" => "tenant_searchable_post",
                   "error" => %{"type" => "auth", "message" => "nope"}
                 }
               ]
             )
  end

  test "backend error without type classifies as unknown" do
    assert {:ok, [%FailedWork{reason_class: :unknown}]} =
             Scrypath.failed_sync_work(SearchablePost,
               backend: Scrypath.Meilisearch,
               sync_mode: :inline,
               index_prefix: "tenant",
               meilisearch_url: "http://localhost:7700",
               meilisearch_client: FailedWorkMeilisearchClient,
               meilisearch_tasks: [
                 %{
                   "uid" => 804,
                   "status" => "failed",
                   "type" => "documentAdditionOrUpdate",
                   "indexUid" => "tenant_searchable_post",
                   "error" => %{"message" => "no type field"}
                 }
               ]
             )
  end

  test "discarded Oban job without classifiable error is queue_exhausted" do
    assert {:ok, [%FailedWork{reason_class: :queue_exhausted, reason: "queue job failed"} = row]} =
             Scrypath.failed_sync_work(SearchablePost,
               backend: Scrypath.Meilisearch,
               sync_mode: :oban,
               index_prefix: "tenant",
               meilisearch_url: "http://localhost:7700",
               meilisearch_client: FailedWorkMeilisearchClient,
               meilisearch_tasks: [],
               oban: RecordingOban,
               oban_queue: :search_sync,
               oban_inspector: FailedWorkObanInspector,
               oban_jobs: [
                 %{
                   id: 901,
                   state: "discarded",
                   worker: "Scrypath.Oban.DeleteWorker",
                   queue: "search_sync",
                   args: %{
                     "operation" => "delete",
                     "schema" => "Elixir.SearchablePost",
                     "backend" => "Elixir.Scrypath.Meilisearch",
                     "index" => "tenant_searchable_post",
                     "document_count" => 1,
                     "document_ids" => ["post:1"]
                   }
                 }
               ]
             )

    assert row.attempt == nil
    assert row.max_attempts == nil
  end

  test "discarded job with validation-shaped error prefers validation over queue_exhausted" do
    legacy_error = "** (Ecto.CastError) cast failed"

    assert {:ok, [%FailedWork{reason_class: :validation, reason: ^legacy_error}]} =
             Scrypath.failed_sync_work(SearchablePost,
               backend: Scrypath.Meilisearch,
               sync_mode: :oban,
               index_prefix: "tenant",
               meilisearch_url: "http://localhost:7700",
               meilisearch_client: FailedWorkMeilisearchClient,
               meilisearch_tasks: [],
               oban: RecordingOban,
               oban_queue: :search_sync,
               oban_inspector: FailedWorkObanInspector,
               oban_jobs: [
                 %{
                   id: 902,
                   state: "discarded",
                   worker: "Scrypath.Oban.UpsertWorker",
                   queue: "search_sync",
                   errors: [legacy_error],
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
  end

  test "Oban map-shaped errors surface the latest actionable cause" do
    latest = "HTTP 503 from Meilisearch: search index is temporarily unavailable"

    assert {:ok, [%FailedWork{reason: ^latest, reason_class: :transport}]} =
             Scrypath.failed_sync_work(SearchablePost,
               backend: Scrypath.Meilisearch,
               sync_mode: :oban,
               index_prefix: "tenant",
               meilisearch_url: "http://localhost:7700",
               meilisearch_client: FailedWorkMeilisearchClient,
               meilisearch_tasks: [],
               oban: RecordingOban,
               oban_queue: :search_sync,
               oban_inspector: FailedWorkObanInspector,
               oban_jobs: [
                 %{
                   id: 904,
                   state: "discarded",
                   worker: "Scrypath.Oban.UpsertWorker",
                   queue: "search_sync",
                   errors: [
                     %{attempt: 1, error: "** (Ecto.CastError) old validation failure"},
                     %{attempt: 2, error: latest}
                   ],
                   args: %{
                     "operation" => "upsert",
                     "schema" => "Elixir.SearchablePost",
                     "backend" => "Elixir.Scrypath.Meilisearch",
                     "index" => "tenant_searchable_post",
                     "document_count" => 1,
                     "document_ids" => [1],
                     "documents" => [%{"id" => 1, "data" => %{"title" => "One"}}]
                   }
                 }
               ]
             )
  end

  test "Oban queue reason bounds an oversized map-shaped error" do
    long_message = String.duplicate("backend unavailable ", 40)

    assert {:ok, [%FailedWork{reason: reason}]} =
             Scrypath.failed_sync_work(SearchablePost,
               backend: Scrypath.Meilisearch,
               sync_mode: :oban,
               index_prefix: "tenant",
               meilisearch_url: "http://localhost:7700",
               meilisearch_client: FailedWorkMeilisearchClient,
               meilisearch_tasks: [],
               oban: RecordingOban,
               oban_queue: :search_sync,
               oban_inspector: FailedWorkObanInspector,
               oban_jobs: [
                 %{
                   id: 905,
                   state: "discarded",
                   worker: "Scrypath.Oban.UpsertWorker",
                   queue: "search_sync",
                   errors: [%{attempt: 2, error: long_message}],
                   args: %{
                     "operation" => "upsert",
                     "schema" => "Elixir.SearchablePost",
                     "backend" => "Elixir.Scrypath.Meilisearch",
                     "index" => "tenant_searchable_post",
                     "document_count" => 1,
                     "document_ids" => [1],
                     "documents" => [%{"id" => 1, "data" => %{"title" => "One"}}]
                   }
                 }
               ]
             )

    assert String.length(reason) <= 500
    assert String.starts_with?(reason, "backend unavailable")
  end

  test "Oban rows populate attempt and max_attempts when present" do
    assert {:ok, [%FailedWork{} = row]} =
             Scrypath.failed_sync_work(SearchablePost,
               backend: Scrypath.Meilisearch,
               sync_mode: :oban,
               index_prefix: "tenant",
               meilisearch_url: "http://localhost:7700",
               meilisearch_client: FailedWorkMeilisearchClient,
               meilisearch_tasks: [],
               oban: RecordingOban,
               oban_queue: :search_sync,
               oban_inspector: FailedWorkObanInspector,
               oban_jobs: [
                 %{
                   id: 903,
                   state: "retryable",
                   attempt: 3,
                   max_attempts: 20,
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

    assert row.attempt == 3
    assert row.max_attempts == 20
  end

  test "retry_sync_work/2 replays retryable Oban work through enqueue helpers" do
    [retryable_job] =
      Scrypath.failed_sync_work(SearchablePost,
        backend: Scrypath.Meilisearch,
        sync_mode: :oban,
        index_prefix: "tenant",
        meilisearch_url: "http://localhost:7700",
        meilisearch_client: FailedWorkMeilisearchClient,
        meilisearch_tasks: [],
        oban: RecordingOban,
        oban_queue: :search_sync,
        oban_inspector: FailedWorkObanInspector,
        oban_jobs: [
          %{
            id: 601,
            state: "retryable",
            worker: "Scrypath.Oban.UpsertWorker",
            queue: "search_sync",
            args: %{
              "operation" => "upsert",
              "schema" => "Elixir.SearchablePost",
              "backend" => "Elixir.Scrypath.Meilisearch",
              "index" => "tenant_searchable_post",
              "document_count" => 1,
              "document_ids" => [9],
              "documents" => [
                %{"id" => 9, "data" => %{"title" => "Replay"}, "source" => "fields"}
              ]
            }
          }
        ]
      )
      |> elem(1)

    assert {:ok, result} =
             Scrypath.retry_sync_work(retryable_job,
               backend: Scrypath.Meilisearch,
               sync_mode: :oban,
               index_prefix: "tenant",
               repo: Scrypath.TestSupport.FakeRepo,
               oban: RecordingOban,
               oban_queue: :search_sync
             )

    assert result.mode == :oban
    assert result.status == :accepted

    # The retry queues the same ids without the stored copy; the job loads
    # current records when it runs, so it cannot roll back newer data.
    assert_received {:oban_insert, job}
    assert job.worker == "Scrypath.Oban.UpsertWorker"
    assert job.args["document_ids"] == [9]
    refute Map.has_key?(job.args, "documents")
  end

  test "retry_sync_work/2 uses the repo recorded on the failed job" do
    action =
      RecoveryAction.new(
        schema: SearchablePost,
        backend: Scrypath.Meilisearch,
        mode: :oban,
        operation: :upsert,
        index: "tenant_searchable_post",
        reference: %{
          queue: "search_sync",
          payload: %{
            "operation" => "upsert",
            "document_count" => 1,
            "document_ids" => [9],
            "repo" => "Elixir.Scrypath.TestSupport.FakeRepo"
          }
        }
      )

    assert {:ok, _result} =
             Scrypath.retry_sync_work(action,
               backend: Scrypath.Meilisearch,
               sync_mode: :oban,
               index_prefix: "tenant",
               oban: RecordingOban,
               oban_queue: :search_sync
             )

    assert_received {:oban_insert, job}
    assert job.args["repo"] == "Elixir.Scrypath.TestSupport.FakeRepo"
  end

  # WR-09: enqueue raises for nil, float and boolean ids, so a stored job holding one
  # must come back as an error tuple, which the ScrypathOps retry handler shows as a flash.
  for {operation, ids} <- [{:upsert, [1, nil]}, {:delete, [1.5]}, {:upsert, [true]}] do
    test "retry_sync_work/2 returns an error for stored #{operation} ids #{inspect(ids)}" do
      action =
        RecoveryAction.new(
          schema: SearchablePost,
          backend: Scrypath.Meilisearch,
          mode: :oban,
          operation: unquote(operation),
          index: "tenant_searchable_post",
          reference: %{
            queue: "search_sync",
            payload: %{
              "operation" => unquote(to_string(operation)),
              "document_ids" => unquote(Macro.escape(ids)),
              "repo" => "Elixir.Scrypath.TestSupport.FakeRepo"
            }
          }
        )

      assert {:error, {:invalid_retry_input, :document_ids}} =
               Scrypath.retry_sync_work(action,
                 backend: Scrypath.Meilisearch,
                 sync_mode: :oban,
                 index_prefix: "tenant",
                 oban: RecordingOban,
                 oban_queue: :search_sync
               )

      refute_received {:oban_insert, _job}
    end
  end

  test "retry_sync_work/2 rejects non-retryable failed work" do
    assert {:error, :not_retryable} =
             Scrypath.retry_sync_work(
               %FailedWork{
                 id: 701,
                 schema: SearchablePost,
                 mode: :manual,
                 source: :meilisearch,
                 operation: :upsert,
                 state: :failed,
                 retryable?: false
               },
               []
             )
  end

  test "retry_sync_work/2 rejects mismatched recovery references" do
    action =
      RecoveryAction.new(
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

    assert {:error, :index_mismatch} =
             Scrypath.retry_sync_work(action,
               backend: Scrypath.Meilisearch,
               sync_mode: :oban,
               index_prefix: "wrong",
               oban: RecordingOban,
               oban_queue: :search_sync
             )
  end

  describe "reason_class_counts and failed_sync_work rollups (OPS14-01)" do
    @classes [:transport, :validation, :backend_rejected, :queue_exhausted, :unknown]

    defp fw_row(id, class) do
      %FailedWork{
        id: id,
        schema: SearchablePost,
        mode: :inline,
        source: :meilisearch,
        operation: :upsert,
        state: :failed,
        retryable?: false,
        reason_class: class
      }
    end

    test "reason_class_counts/1 is dense, totals rows, and matches filled frequencies" do
      rows = [
        fw_row(1, :transport),
        fw_row(2, :validation),
        fw_row(3, :validation),
        fw_row(4, :unknown)
      ]

      counts = FailedWork.reason_class_counts(rows)

      assert %ReasonClassCounts{} = counts
      assert counts.version == 1
      assert counts.total == length(rows)
      assert Enum.sum(Map.values(counts.by_class)) == counts.total

      assert MapSet.new(Map.keys(counts.by_class)) == MapSet.new(@classes)

      filled =
        rows
        |> Enum.frequencies_by(& &1.reason_class)
        |> then(fn freqs ->
          Map.new(@classes, fn k -> {k, Map.get(freqs, k, 0)} end)
        end)

      assert counts.by_class == filled
    end

    test "reason_class_counts/1 maps nil reason_class to :unknown (D-18 — unknown bucket)" do
      row = %{fw_row(9, :transport) | reason_class: nil}
      counts = FailedWork.reason_class_counts([row])
      assert counts.by_class.unknown == 1
      assert counts.total == 1
    end

    test "failed_sync_work/2 default path still returns a bare row list" do
      assert {:ok, list} =
               Scrypath.failed_sync_work(SearchablePost,
                 backend: Scrypath.Meilisearch,
                 sync_mode: :inline,
                 index_prefix: "tenant",
                 meilisearch_url: "http://localhost:7700",
                 meilisearch_client: FailedWorkMeilisearchClient,
                 meilisearch_tasks: []
               )

      assert is_list(list)
      refute is_struct(list, FailedSyncWorkInspection)
    end

    test "failed_sync_work/2 with reason_class_counts: true returns inspection tuple" do
      assert {:ok, %FailedSyncWorkInspection{entries: es, counts: c}} =
               Scrypath.failed_sync_work(SearchablePost,
                 backend: Scrypath.Meilisearch,
                 sync_mode: :oban,
                 index_prefix: "tenant",
                 meilisearch_url: "http://localhost:7700",
                 meilisearch_client: FailedWorkMeilisearchClient,
                 meilisearch_tasks: [],
                 oban: RecordingOban,
                 oban_queue: :search_sync,
                 oban_inspector: FailedWorkObanInspector,
                 oban_jobs: [
                   %{
                     id: 501,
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
                 ],
                 reason_class_counts: true
               )

      assert length(es) == c.total
      assert c.version == 1
    end
  end

  describe "history past 1,000 tasks" do
    test "the detailed result returns the older failure and says the history is partial" do
      assert {:ok, %FailedSyncWorkInspection{} = inspection} =
               history_failed_work(
                 meilisearch_tasks: History.long_history(),
                 reason_class_counts: true
               )

      assert [%FailedWork{id: 1, state: :failed}] = inspection.entries

      assert %{backend: %{truncated?: true, truncated_lists: []}} =
               Map.from_struct(inspection)
    end

    test "the plain list returns the older failure" do
      assert {:ok, [%FailedWork{id: 1, state: :failed}]} =
               history_failed_work(meilisearch_tasks: History.long_history())
    end

    test "a cut failed window is named even when no row is left in the list" do
      pages = %{
        "failed" => %{"results" => [History.task(5, "failed")], "next" => 4},
        "canceled" => %{"results" => [History.task(5, "canceled")], "next" => nil}
      }

      assert {:ok, %FailedSyncWorkInspection{entries: []} = inspection} =
               history_failed_work(
                 meilisearch_tasks: pages,
                 task_history_limit: 1,
                 reason_class_counts: true
               )

      assert %{backend: backend} = Map.from_struct(inspection)
      assert backend.truncated?
      assert :failed in backend.truncated_lists
    end

    test "cancelled tasks never count toward the failed list" do
      history = [History.task(1, "failed") | History.tasks(2..1_002, "canceled")]

      assert {:ok, %FailedSyncWorkInspection{} = inspection} =
               history_failed_work(meilisearch_tasks: history, reason_class_counts: true)

      assert [%FailedWork{id: 1}] = inspection.entries

      assert %{backend: %{truncated?: true, truncated_lists: []}} =
               Map.from_struct(inspection)
    end

    test "a history that was read in full is not flagged" do
      assert {:ok, %FailedSyncWorkInspection{} = inspection} =
               history_failed_work(
                 meilisearch_tasks: History.tasks(1..2, "failed"),
                 reason_class_counts: true
               )

      assert %{backend: %{truncated?: false, truncated_lists: []}} =
               Map.from_struct(inspection)
    end

    test "a hand-built inspection defaults to a complete backend history" do
      inspection = %FailedSyncWorkInspection{
        entries: [],
        counts: FailedWork.reason_class_counts([])
      }

      assert %{backend: %{truncated?: false, truncated_lists: []}} =
               Map.from_struct(inspection)
    end

    defp history_failed_work(opts) do
      Scrypath.failed_sync_work(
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

  describe "queue observation on the detailed result" do
    test "a hand-built inspection defaults to an observed, complete queue" do
      inspection = %FailedSyncWorkInspection{
        entries: [],
        counts: FailedWork.reason_class_counts([])
      }

      assert %{
               queue: %{
                 observed?: true,
                 not_observed_reason: nil,
                 truncated?: false,
                 truncated_lists: []
               }
             } = Map.from_struct(inspection)
    end

    test "manual mode says the queue was not observed because of the sync mode" do
      assert {:ok, %FailedSyncWorkInspection{} = inspection} =
               Scrypath.failed_sync_work(SearchablePost,
                 backend: Scrypath.Meilisearch,
                 sync_mode: :manual,
                 index_prefix: "tenant",
                 meilisearch_url: "http://localhost:7700",
                 meilisearch_client: FailedWorkMeilisearchClient,
                 meilisearch_tasks: [],
                 reason_class_counts: true
               )

      assert %{queue: %{observed?: false, not_observed_reason: :sync_mode}} =
               Map.from_struct(inspection)
    end

    test "an inspector's rows come with an observed queue" do
      assert {:ok, %FailedSyncWorkInspection{} = inspection} =
               Scrypath.failed_sync_work(SearchablePost,
                 backend: Scrypath.Meilisearch,
                 sync_mode: :oban,
                 index_prefix: "tenant",
                 meilisearch_url: "http://localhost:7700",
                 meilisearch_client: FailedWorkMeilisearchClient,
                 meilisearch_tasks: [],
                 oban: RecordingOban,
                 oban_queue: :search_sync,
                 oban_inspector: FailedWorkObanInspector,
                 oban_jobs: [],
                 reason_class_counts: true
               )

      assert %{queue: %{observed?: true, not_observed_reason: nil, truncated?: false}} =
               Map.from_struct(inspection)
    end
  end
end
