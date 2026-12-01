# Real Oban facades, as host apps define them: `oban:` must name a loaded module.
defmodule Scrypath.ObanInspectTest.Oban do
  @moduledoc false
  use Oban, otp_app: :scrypath
end

defmodule Scrypath.ObanInspectTest.InlineOban do
  @moduledoc false
  use Oban, otp_app: :scrypath
end

defmodule Scrypath.ObanInspectTest.DolphinOban do
  @moduledoc false
  use Oban, otp_app: :scrypath
end

defmodule Scrypath.ObanInspectTest.StoppedRepoOban do
  @moduledoc false
  use Oban, otp_app: :scrypath
end

defmodule Scrypath.ObanInspectTest.ExitingRepoOban do
  @moduledoc false
  use Oban, otp_app: :scrypath
end

# Defined and never started.
defmodule Scrypath.ObanInspectTest.NotStartedOban do
  @moduledoc false
  use Oban, otp_app: :scrypath
end

defmodule Scrypath.ObanInspectTest do
  # The default queue reader against a real Oban instance (Lite engine on SQLite). The
  # "default reader" cases pass no inspector and no job list: a fake `oban:` module with a
  # stand-in would bypass the reader and prove nothing.
  use ExUnit.Case, async: false

  alias Scrypath.Operator.FailedSyncWorkInspection
  alias Scrypath.Operator.FailedWork
  alias Scrypath.TestSupport.FakeRepo
  alias Scrypath.TestSupport.ObanSQLiteMigration
  alias Scrypath.TestSupport.ObanSQLiteRepo, as: Repo

  @oban Scrypath.ObanInspectTest.Oban
  @inline_oban Scrypath.ObanInspectTest.InlineOban
  @dolphin_oban Scrypath.ObanInspectTest.DolphinOban
  @stopped_repo_oban Scrypath.ObanInspectTest.StoppedRepoOban
  @exiting_repo_oban Scrypath.ObanInspectTest.ExitingRepoOban
  @not_started_oban Scrypath.ObanInspectTest.NotStartedOban

  @index "tenant_searchable_post"
  @upsert "Scrypath.Oban.UpsertWorker"
  @delete "Scrypath.Oban.DeleteWorker"
  @related "Scrypath.Sync.RelatedWorker"
  @queried_states ~w(scheduled available executing retryable cancelled discarded completed)

  defmodule MeilisearchClient do
    def tasks(_filters, config) do
      {:ok, %{results: Keyword.get(config, :meilisearch_tasks, [])}}
    end
  end

  defmodule FixedInspector do
    def list_jobs(_schema_module, _config) do
      {:ok,
       [
         %{
           id: 9_001,
           state: "discarded",
           worker: "Scrypath.Oban.UpsertWorker",
           queue: "search_sync"
         }
       ]}
    end
  end

  setup_all do
    adapter = Repo.__adapter__()
    config = Repo.config()

    {:ok, _apps} = Application.ensure_all_started(:ecto_sql)
    {:ok, _apps} = Application.ensure_all_started(:ecto_sqlite3)

    _ = adapter.storage_down(config)

    case adapter.storage_up(config) do
      :ok -> :ok
      {:error, :already_up} -> :ok
    end

    start_supervised!(Repo)

    :ok = Ecto.Migrator.up(Repo, 1, ObanSQLiteMigration, log: false)
    :ok = Ecto.Adapters.SQL.Sandbox.mode(Repo, :manual)

    database = Keyword.fetch!(config, :database)

    on_exit(fn ->
      Enum.each(["", "-wal", "-shm"], &File.rm("#{database}#{&1}"))
    end)

    start_oban!(@oban, [])
    start_oban!(@inline_oban, testing: :inline)
    start_oban!(@dolphin_oban, engine: Oban.Engines.Dolphin)

    start_oban!(@stopped_repo_oban,
      get_dynamic_repo: fn -> :scrypath_oban_inspect_stopped_repo end
    )

    start_oban!(@exiting_repo_oban,
      get_dynamic_repo: fn -> exit(:scrypath_oban_inspect_exit) end
    )

    :ok
  end

  setup do
    :ok = Ecto.Adapters.SQL.Sandbox.checkout(Repo)
    Ecto.Adapters.SQL.Sandbox.mode(Repo, {:shared, self()})
    :ok
  end

  describe "default reader" do
    test "a discarded upsert job is returned by failed_sync_work/2 and counted by sync_status/2" do
      # The job is enqueued by Scrypath itself, so its args are the ones adopters have.
      assert {:ok, %{job: %{id: id}}} =
               Scrypath.sync_records(
                 SearchablePost,
                 [%SearchablePost{id: 7, title: "T", body: "B"}],
                 Keyword.delete(opts(repo: FakeRepo), :meilisearch_tasks)
               )

      Oban.Job
      |> Repo.get!(id)
      |> Ecto.Changeset.change(
        state: "discarded",
        attempt: 8,
        attempted_at: ~U[2026-11-30 10:00:00.000000Z],
        errors: [error_entry("** (RuntimeError) write failed")]
      )
      |> Repo.update!()

      assert {:ok,
              [
                %FailedWork{
                  id: ^id,
                  source: :oban,
                  state: :failed,
                  operation: :upsert,
                  retryable?: true
                }
              ]} = Scrypath.failed_sync_work(SearchablePost, opts())

      assert {:ok, status} = Scrypath.sync_status(SearchablePost, opts())
      assert status.queue.observed? == true
      assert [%{id: ^id, state: :failed}] = status.queue.failed
    end

    test "with no running instance the status says the queue was not observed" do
      insert_job!()

      assert {:ok, status} =
               Scrypath.sync_status(SearchablePost, opts(oban: @not_started_oban))

      assert %{
               observed?: false,
               not_observed_reason: :no_running_instance,
               pending: [],
               retrying: [],
               failed: [],
               last_succeeded: nil
             } = status.queue
    end

    test "reconcile_sync/2 stays ok and carries the not-observed queue" do
      insert_job!()

      assert {:ok, report} =
               Scrypath.reconcile_sync(SearchablePost, opts(oban: @not_started_oban))

      assert %{observed?: false} = report.status.queue
      assert report.failed_work == []
      refute :failed_sync_work in report.drift_signals
    end

    test "returns this schema's upsert and delete jobs for the current index only" do
      upsert = insert_job!()

      delete =
        insert_job!(
          worker: @delete,
          state: "retryable",
          args: job_args(%{"operation" => "delete"})
        )

      insert_job!(args: job_args(%{"schema" => "Elixir.ConfiguredSearchablePost"}))
      insert_job!(args: job_args(%{"index" => "other_searchable_post"}))
      insert_job!(worker: @delete, args: job_args(%{"index" => "other_searchable_post"}))
      insert_job!(worker: "MyApp.OtherWorker")

      assert {:ok, rows} = Scrypath.failed_sync_work(SearchablePost, opts())
      assert Enum.sort(Enum.map(rows, & &1.id)) == Enum.sort([upsert.id, delete.id])
    end

    test "returns related-worker jobs by owner schema, whatever index they carry" do
      related_args = %{
        "schema" => "Elixir.SearchablePost",
        "document_ids" => [1],
        "fan_out" => "posts",
        "opts" => %{}
      }

      without_index = insert_job!(worker: @related, args: related_args)

      other_index =
        insert_job!(worker: @related, args: Map.put(related_args, "index", "other_index"))

      insert_job!(
        worker: @related,
        args: Map.put(related_args, "schema", "Elixir.ConfiguredSearchablePost")
      )

      assert {:ok, rows} = Scrypath.failed_sync_work(SearchablePost, opts())

      assert Enum.sort(Enum.map(rows, & &1.id)) ==
               Enum.sort([without_index.id, other_index.id])
    end

    test "reports pending, retrying, failed and last succeeded jobs and ignores suspended ones" do
      scheduled = insert_job!(state: "scheduled", errors: [])
      available = insert_job!(state: "available", errors: [])
      executing = insert_job!(state: "executing", errors: [])
      retryable = insert_job!(state: "retryable")
      cancelled = insert_job!(state: "cancelled")
      completed = insert_job!(state: "completed", completed_at: ~U[2026-11-30 09:00:00.000000Z])
      insert_job!(state: "suspended", errors: [])

      assert {:ok, status} = Scrypath.sync_status(SearchablePost, opts())

      assert Enum.sort(Enum.map(status.queue.pending, & &1.id)) ==
               Enum.sort([scheduled.id, available.id, executing.id])

      assert Enum.map(status.queue.retrying, & &1.id) == [retryable.id]
      assert Enum.map(status.queue.failed, & &1.id) == [cancelled.id]

      completed_id = completed.id
      assert %{id: ^completed_id, state: :completed} = status.queue.last_succeeded
    end

    test "keeps the newest 500 of a longer failed list and says it was cut" do
      ids = insert_many!(501, "discarded")

      assert {:ok, status} = Scrypath.sync_status(SearchablePost, opts())
      assert length(status.queue.failed) == 500
      assert %{truncated?: true, truncated_lists: [:failed]} = status.queue
      refute Enum.min(ids) in Enum.map(status.queue.failed, & &1.id)

      assert {:ok, rows} = Scrypath.failed_sync_work(SearchablePost, opts())
      assert length(rows) == 500
    end

    test "an instance on an engine other than Basic or Lite is not observed" do
      insert_job!()

      assert {:ok, status} = Scrypath.sync_status(SearchablePost, opts(oban: @dolphin_oban))

      assert %{observed?: false, not_observed_reason: :unsupported_engine, failed: []} =
               status.queue
    end

    test "an instance in inline testing mode counts as observed" do
      job = insert_job!()

      assert {:ok, status} = Scrypath.sync_status(SearchablePost, opts(oban: @inline_oban))
      assert status.queue.observed? == true
      assert Enum.map(status.queue.failed, & &1.id) == [job.id]
    end
  end

  describe "precedence" do
    test "an oban_inspector answers instead of the table" do
      insert_job!()
      inspected = opts(oban_inspector: FixedInspector)

      assert {:ok, [%FailedWork{id: 9_001}]} =
               Scrypath.failed_sync_work(SearchablePost, inspected)

      assert {:ok, status} = Scrypath.sync_status(SearchablePost, inspected)
      assert status.queue.observed? == true
    end

    test "an oban_jobs list, even an empty one, answers instead of the table" do
      insert_job!()

      assert {:ok, []} = Scrypath.failed_sync_work(SearchablePost, opts(oban_jobs: []))
      assert {:ok, status} = Scrypath.sync_status(SearchablePost, opts(oban_jobs: []))
      assert status.queue.observed? == true
    end

    test "a nil oban_inspector and a nil oban_jobs fall through to the table" do
      job = insert_job!()
      id = job.id

      assert {:ok, [%FailedWork{id: ^id}]} =
               Scrypath.failed_sync_work(
                 SearchablePost,
                 opts(oban_inspector: nil, oban_jobs: nil)
               )
    end

    test "inline and manual mode never read the table" do
      insert_job!()

      for mode <- [:inline, :manual] do
        assert {:ok, []} = Scrypath.failed_sync_work(SearchablePost, opts(sync_mode: mode))

        assert {:ok, status} = Scrypath.sync_status(SearchablePost, opts(sync_mode: mode))
        assert status.queue.observed? == false
        assert status.queue.failed == []
      end
    end
  end

  describe "plain failed list" do
    test "errors when no instance is running, even though Meilisearch has a failed task" do
      options = opts(oban: @not_started_oban, meilisearch_tasks: [failed_task()])

      assert {:error, {:oban_queue_not_observed, :no_running_instance}} =
               Scrypath.failed_sync_work(SearchablePost, options)
    end

    test "errors with the reason for an unsupported engine" do
      assert {:error, {:oban_queue_not_observed, :unsupported_engine}} =
               Scrypath.failed_sync_work(SearchablePost, opts(oban: @dolphin_oban))
    end

    test "the detailed call keeps the Meilisearch rows and says the queue was not read" do
      options =
        opts(
          oban: @not_started_oban,
          meilisearch_tasks: [failed_task()],
          reason_class_counts: true
        )

      assert {:ok, %FailedSyncWorkInspection{entries: [row]} = inspection} =
               Scrypath.failed_sync_work(SearchablePost, options)

      assert row.source == :meilisearch

      assert %{
               queue: %{
                 observed?: false,
                 not_observed_reason: :no_running_instance,
                 truncated?: false,
                 truncated_lists: []
               }
             } = Map.from_struct(inspection)
    end

    test "the detailed call over a read queue says so and names a cut list" do
      insert_many!(501, "discarded")

      assert {:ok, %FailedSyncWorkInspection{} = inspection} =
               Scrypath.failed_sync_work(SearchablePost, opts(reason_class_counts: true))

      assert length(inspection.entries) == 500

      assert %{
               queue: %{
                 observed?: true,
                 not_observed_reason: nil,
                 truncated?: true,
                 truncated_lists: [:failed]
               }
             } = Map.from_struct(inspection)
    end
  end

  describe "bounds, errors and safe fields" do
    test "a longer pending list is cut and named" do
      insert_many!(501, "available")

      assert {:ok, status} = Scrypath.sync_status(SearchablePost, opts())
      assert length(status.queue.pending) == 500
      assert %{truncated?: true, truncated_lists: [:pending]} = status.queue
    end

    test "the last success is read inside the newest 100,000 ids" do
      insert_job!(id: 3, state: "completed", completed_at: ~U[2026-11-30 09:00:00.000000Z])
      insert_job!(id: 100_002)

      assert {:ok, status} = Scrypath.sync_status(SearchablePost, opts())
      assert %{id: 3} = status.queue.last_succeeded
      assert %{truncated?: false, truncated_lists: []} = status.queue
    end

    test "a success older than the newest 100,000 ids is not read and the history says partial" do
      insert_job!(id: 2, state: "completed", completed_at: ~U[2026-11-30 09:00:00.000000Z])
      insert_job!(id: 100_002)

      assert {:ok, status} = Scrypath.sync_status(SearchablePost, opts())
      assert status.queue.last_succeeded == nil
      assert %{truncated?: true, truncated_lists: []} = status.queue
    end

    test "reads one state at a time, never suspended, and counts a job that moves once" do
      job = insert_job!(state: "scheduled", errors: [])
      handler = "oban-inspect-#{System.unique_integer([:positive])}"

      :ok =
        :telemetry.attach(
          handler,
          Keyword.fetch!(Repo.config(), :telemetry_prefix) ++ [:query],
          &__MODULE__.move_after_first_read/4,
          job.id
        )

      on_exit(fn -> :telemetry.detach(handler) end)

      assert {:ok, status} = Scrypath.sync_status(SearchablePost, opts())

      # The scheduled read saw the job before it moved; the retryable read saw it after.
      assert Enum.map(status.queue.retrying, & &1.id) == [job.id]
      assert status.queue.pending == []
      assert read_states() == @queried_states
    end

    test "an exhausted time budget returns the timeout error" do
      insert_job!()
      Process.put({Scrypath.Oban.Inspect, :total_budget_ms}, 0)

      assert {:error, {:oban_queue_read_failed, %{exception: nil, code: :timeout}}} =
               Scrypath.sync_status(SearchablePost, opts())
    end

    test "a stopped repo is a read error that carries no exception message" do
      options = opts(oban: @stopped_repo_oban)

      assert {:error, {:oban_queue_read_failed, info}} =
               Scrypath.sync_status(SearchablePost, options)

      assert info == %{exception: RuntimeError, code: nil}

      assert {:error, {:oban_queue_read_failed, ^info}} =
               Scrypath.failed_sync_work(SearchablePost, options)

      assert {:error, {:oban_queue_read_failed, ^info}} =
               Scrypath.failed_sync_work(
                 SearchablePost,
                 Keyword.put(options, :reason_class_counts, true)
               )

      assert {:error, {:oban_queue_read_failed, ^info}} =
               Scrypath.reconcile_sync(SearchablePost, options)
    end

    test "a missing oban_jobs table is a read error" do
      Repo.query!("DROP TABLE oban_jobs")

      assert {:error, {:oban_queue_read_failed, info}} =
               Scrypath.sync_status(SearchablePost, opts())

      assert %{exception: Exqlite.Error, code: nil} = info
      assert Enum.sort(Map.keys(info)) == [:code, :exception]
    end

    test "an exit while reading is a read error" do
      assert {:error, {:oban_queue_read_failed, %{exception: nil, code: :exit}}} =
               Scrypath.sync_status(SearchablePost, opts(oban: @exiting_repo_oban))
    end

    test "returns only the safe args keys and the first line of the last error" do
      unseen_key = "scrypath_unseen_#{System.unique_integer([:positive])}"

      insert_job!(
        state: "retryable",
        args:
          job_args(%{
            "meilisearch_url" => "http://admin:hunter2@search.internal:7700",
            "documents" => [%{"id" => 1, "data" => %{"title" => "snapshot title"}}],
            "index_prefix" => "tenant",
            "sync_mode" => "oban",
            unseen_key => true
          }),
        errors: [
          error_entry("an older failure"),
          error_entry(
            "** (RuntimeError) write failed\n    (my_app 0.1.0) lib/post.ex:1: MyApp.index/1"
          )
        ]
      )

      assert {:ok, [row]} = Scrypath.failed_sync_work(SearchablePost, opts())

      assert Enum.sort(Map.keys(row.recovery.reference.payload)) ==
               ~w(backend document_count document_ids index operation repo schema)

      assert row.reason == "** (RuntimeError) write failed"

      printed = inspect(row, limit: :infinity, printable_limit: :infinity)
      refute printed =~ "hunter2"
      refute printed =~ "snapshot title"
      refute printed =~ "lib/post.ex"

      assert_raise ArgumentError, fn -> String.to_existing_atom(unseen_key) end
    end

    test "a retry built from the safe args enqueues the same ids" do
      insert_job!(args: job_args(%{"document_ids" => [4, 5], "document_count" => 2}))

      assert {:ok, [row]} = Scrypath.failed_sync_work(SearchablePost, opts())

      assert {:ok, %{task: %{id: new_id}}} =
               Scrypath.retry_sync_work(row,
                 index_prefix: "tenant",
                 meilisearch_url: "http://localhost:7700",
                 oban: @oban
               )

      assert new_id != row.id
      assert %{worker: @upsert, args: %{"document_ids" => [4, 5]}} = Repo.get!(Oban.Job, new_id)
    end
  end

  @doc false
  # A telemetry handler runs in the querying process, between two of the reader's queries.
  def move_after_first_read(_event, _measurements, %{params: params}, job_id) do
    case Enum.find(params, &(&1 in ["suspended" | @queried_states])) do
      nil ->
        :ok

      state ->
        send(self(), {:state_read, state})

        if state == "scheduled" do
          Repo.query!("UPDATE oban_jobs SET state = 'retryable' WHERE id = ?", [job_id])
        end
    end
  end

  defp read_states do
    receive do
      {:state_read, state} -> [state | read_states()]
    after
      0 -> []
    end
  end

  defp start_oban!(name, extra) do
    options =
      Keyword.merge(
        [
          repo: Repo,
          engine: Oban.Engines.Lite,
          testing: :manual,
          notifier: Oban.Notifiers.PG,
          queues: false,
          plugins: false
        ],
        extra
      )

    start_supervised!({name, options})
  end

  defp opts(extra \\ []) do
    Keyword.merge(
      [
        backend: Scrypath.Meilisearch,
        sync_mode: :oban,
        index_prefix: "tenant",
        meilisearch_url: "http://localhost:7700",
        meilisearch_client: MeilisearchClient,
        meilisearch_tasks: [],
        oban: @oban,
        oban_queue: :search_sync
      ],
      extra
    )
  end

  defp insert_job!(attrs \\ []) do
    defaults = %{
      worker: @upsert,
      queue: "search_sync",
      state: "discarded",
      args: job_args(),
      errors: [error_entry("** (RuntimeError) write failed")],
      attempt: 8,
      max_attempts: 8,
      scheduled_at: ~U[2026-11-30 08:00:00.000000Z]
    }

    %Oban.Job{}
    |> Ecto.Changeset.change(Map.merge(defaults, Map.new(attrs)))
    |> Repo.insert!()
  end

  defp insert_many!(count, state) do
    rows =
      for n <- 1..count do
        %{
          worker: @upsert,
          queue: "search_sync",
          state: state,
          args: job_args(%{"document_ids" => [n]}),
          errors: [],
          attempt: 1,
          max_attempts: 8,
          scheduled_at: ~U[2026-11-30 08:00:00.000000Z]
        }
      end

    {^count, inserted} = Repo.insert_all(Oban.Job, rows, returning: [:id])
    Enum.map(inserted, & &1.id)
  end

  defp job_args(overrides \\ %{}) do
    Map.merge(
      %{
        "operation" => "upsert",
        "schema" => "Elixir.SearchablePost",
        "backend" => "Elixir.Scrypath.Meilisearch",
        "index" => @index,
        "repo" => "Elixir.Scrypath.TestSupport.FakeRepo",
        "document_ids" => [1],
        "document_count" => 1
      },
      overrides
    )
  end

  defp error_entry(text) do
    %{"at" => "2026-11-30T10:00:00.000000Z", "attempt" => 1, "error" => text}
  end

  defp failed_task do
    %{
      "uid" => 403,
      "status" => "failed",
      "type" => "documentAdditionOrUpdate",
      "indexUid" => @index,
      "error" => %{"message" => "write failed"}
    }
  end
end
