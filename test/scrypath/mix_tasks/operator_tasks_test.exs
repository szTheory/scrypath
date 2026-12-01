defmodule Scrypath.MixTasks.OperatorTasksTest do
  use ExUnit.Case, async: false

  import ExUnit.CaptureIO

  alias Scrypath.CLI.OperatorTask
  alias Scrypath.Meilisearch.Settings
  alias Scrypath.Operator.FailedWork
  alias Scrypath.Operator.State
  alias Scrypath.Operator.Status
  alias Scrypath.TestSupport.Guides
  alias Scrypath.TestSupport.MeilisearchTaskHistory, as: History

  defmodule TaskMeilisearchClient do
    alias Scrypath.TestSupport.MeilisearchTaskHistory

    def tasks(filters, _config) do
      tasks = Application.get_env(:scrypath, :operator_task_test_meilisearch_tasks, [])
      {:ok, MeilisearchTaskHistory.page(tasks, filters)}
    end

    def get_index(uid, _config), do: MeilisearchTaskHistory.index(uid)

    def upsert_documents(index, documents, _config) do
      send(self(), {:backfill_upsert, index, documents})
      {:ok, %{"taskUid" => 7001, "indexUid" => index, "status" => "enqueued"}}
    end
  end

  defmodule BackfillPost do
    use Ecto.Schema

    use Scrypath, fields: [:title]

    schema "backfill_posts" do
      field(:title, :string)
    end
  end

  # Answers the first page with the rows the test set and every later page with none.
  defmodule BackfillRepo do
    def all(_query), do: Process.delete(:backfill_rows) || []
  end

  defmodule TaskObanInspector do
    def list_jobs(_schema_module, _config) do
      {:ok, Application.get_env(:scrypath, :operator_task_test_oban_jobs, [])}
    end
  end

  defmodule FailingObanInspector do
    def list_jobs(_schema_module, _config) do
      code = Application.fetch_env!(:scrypath, :operator_task_test_read_failure)
      {:error, {:oban_queue_read_failed, %{exception: Postgrex.Error, code: code}}}
    end
  end

  defmodule ContractDriftStub do
    @moduledoc false
    def get_settings(_index, _config) do
      Application.fetch_env!(:scrypath, :contract_drift_stub_get_settings)
    end
  end

  defmodule RecordingOban do
    def insert(changeset) do
      job = Ecto.Changeset.apply_changes(changeset)
      send(self(), {:oban_insert, job})
      {:ok, %{job | id: 4401, state: "available"}}
    end
  end

  setup do
    original_defaults = Application.get_env(:scrypath, :defaults)
    original_operator_opts = Application.get_env(:scrypath, :operator_task_test_opts)

    Application.put_env(:scrypath, :defaults,
      backend: Scrypath.Meilisearch,
      sync_mode: :oban,
      index_prefix: "tenant",
      meilisearch_url: "http://localhost:7700",
      meilisearch_client: TaskMeilisearchClient,
      oban: RecordingOban,
      oban_queue: :search_sync,
      oban_max_attempts: 8
    )

    on_exit(fn ->
      put_env_or_delete(:defaults, original_defaults)
      put_env_or_delete(:operator_task_test_opts, original_operator_opts)
      Application.delete_env(:scrypath, :operator_task_test_meilisearch_tasks)
      Application.delete_env(:scrypath, :operator_task_test_oban_jobs)
      Application.delete_env(:scrypath, :operator_task_test_read_failure)
      Application.delete_env(:scrypath, :contract_drift_stub_get_settings)
    end)

    :ok
  end

  test "scrypath.status and scrypath.failed delegate through the root operator APIs and print stable output" do
    Application.put_env(:scrypath, :operator_task_test_meilisearch_tasks, [
      %{
        "uid" => 401,
        "status" => "processing",
        "type" => "documentAdditionOrUpdate",
        "indexUid" => "tenant_searchable_post"
      },
      %{
        "uid" => 402,
        "status" => "succeeded",
        "type" => "documentDeletion",
        "indexUid" => "tenant_searchable_post",
        "finishedAt" => "2026-04-16T22:00:00Z"
      },
      %{
        "uid" => 403,
        "status" => "failed",
        "type" => "documentAdditionOrUpdate",
        "indexUid" => "tenant_searchable_post",
        "error" => %{"message" => "write failed"}
      }
    ])

    Application.put_env(:scrypath, :operator_task_test_oban_jobs, [
      %{
        id: 501,
        state: "retryable",
        worker: "Scrypath.Oban.UpsertWorker",
        queue: "search_sync",
        args: %{
          "operation" => "upsert",
          "index" => "tenant_searchable_post",
          "repo" => "Elixir.Scrypath.TestSupport.FakeRepo",
          "documents" => [%{"id" => 1, "data" => %{"title" => "One"}, "source" => "fields"}],
          "document_ids" => [1]
        }
      }
    ])

    Application.put_env(:scrypath, :operator_task_test_opts,
      meilisearch_tasks: Application.fetch_env!(:scrypath, :operator_task_test_meilisearch_tasks),
      oban_inspector: TaskObanInspector,
      oban_jobs: Application.fetch_env!(:scrypath, :operator_task_test_oban_jobs)
    )

    status_output =
      capture_io(fn ->
        Mix.Task.reenable("scrypath.status")
        Mix.Task.run("scrypath.status", ["SearchablePost"])
      end)

    assert status_output =~ "Schema: SearchablePost"
    assert status_output =~ "Mode: oban"
    assert status_output =~ "Backend pending: 1"
    assert status_output =~ "Backend failed: 1"
    assert status_output =~ "Queue retrying: 1"

    failed_output =
      capture_io(fn ->
        Mix.Task.reenable("scrypath.failed")
        Mix.Task.run("scrypath.failed", ["SearchablePost"])
      end)

    assert failed_output =~ "Schema: SearchablePost"
    assert failed_output =~ "Failed work: 2"
    assert failed_output =~ "Failed work by class:"

    assert failed_output =~
             "id=403 source=meilisearch state=failed operation=upsert retryable=no reason_class=unknown reason=write failed"

    assert failed_output =~
             "id=501 source=oban state=retrying operation=upsert retryable=yes reason_class=unknown"
  end

  test "scrypath.failed --json emits one JSON document without Mix shell noise" do
    Application.put_env(:scrypath, :operator_task_test_meilisearch_tasks, [
      %{
        "uid" => 403,
        "status" => "failed",
        "type" => "documentAdditionOrUpdate",
        "indexUid" => "tenant_searchable_post",
        "error" => %{"message" => "write failed"}
      }
    ])

    Application.put_env(:scrypath, :operator_task_test_oban_jobs, [])

    Application.put_env(:scrypath, :operator_task_test_opts,
      meilisearch_tasks: Application.fetch_env!(:scrypath, :operator_task_test_meilisearch_tasks),
      oban_inspector: TaskObanInspector,
      oban_jobs: []
    )

    json =
      capture_io(fn ->
        Mix.Task.reenable("scrypath.failed")
        Mix.Task.run("scrypath.failed", ["SearchablePost", "--json"])
      end)

    decoded = Jason.decode!(json)
    assert decoded["schema"] == "SearchablePost"
    assert [%{"id" => 403, "reason_class" => _} | _] = decoded["entries"]
    assert %{"version" => 1, "total" => 1, "by_class" => by} = decoded["counts"]
    assert Map.keys(by) |> MapSet.new() == MapSet.new(~w(
      transport validation backend_rejected queue_exhausted unknown
    ))
  end

  test "scrypath.failed --no-class-summary hides the rollup header" do
    Application.put_env(:scrypath, :operator_task_test_meilisearch_tasks, [
      %{
        "uid" => 403,
        "status" => "failed",
        "type" => "documentAdditionOrUpdate",
        "indexUid" => "tenant_searchable_post",
        "error" => %{"message" => "write failed"}
      }
    ])

    Application.put_env(:scrypath, :operator_task_test_oban_jobs, [])

    Application.put_env(:scrypath, :operator_task_test_opts,
      meilisearch_tasks: Application.fetch_env!(:scrypath, :operator_task_test_meilisearch_tasks),
      oban_inspector: TaskObanInspector,
      oban_jobs: []
    )

    out =
      capture_io(fn ->
        Mix.Task.reenable("scrypath.failed")
        Mix.Task.run("scrypath.failed", ["SearchablePost", "--no-class-summary"])
      end)

    refute out =~ "Failed work by class:"
    assert out =~ "reason_class="
  end

  test "scrypath.retry requires an explicit failed-work id and replays through Scrypath.retry_sync_work/2" do
    Application.put_env(:scrypath, :operator_task_test_meilisearch_tasks, [])

    Application.put_env(:scrypath, :operator_task_test_oban_jobs, [
      %{
        id: 601,
        state: "retryable",
        worker: "Scrypath.Oban.UpsertWorker",
        queue: "search_sync",
        args: %{
          "operation" => "upsert",
          "index" => "tenant_searchable_post",
          "repo" => "Elixir.Scrypath.TestSupport.FakeRepo",
          "documents" => [%{"id" => 9, "data" => %{"title" => "Replay"}, "source" => "fields"}],
          "document_ids" => [9]
        }
      }
    ])

    Application.put_env(:scrypath, :operator_task_test_opts,
      meilisearch_tasks: [],
      oban_inspector: TaskObanInspector,
      oban_jobs: Application.fetch_env!(:scrypath, :operator_task_test_oban_jobs)
    )

    output =
      capture_io(fn ->
        Mix.Task.reenable("scrypath.retry")
        Mix.Task.run("scrypath.retry", ["SearchablePost", "--id", "601"])
      end)

    assert output =~ "Retried failed work 601"
    assert output =~ "Status: accepted"
    assert output =~ "Mode: oban"

    assert_received {:oban_insert, job}
    assert job.worker == "Scrypath.Oban.UpsertWorker"
    assert job.args["document_ids"] == [9]
  end

  test "scrypath.retry surfaces non-retryable failures instead of inventing recovery semantics" do
    Application.put_env(:scrypath, :operator_task_test_meilisearch_tasks, [
      %{
        "uid" => 701,
        "status" => "failed",
        "type" => "documentAdditionOrUpdate",
        "indexUid" => "tenant_searchable_post",
        "error" => %{"message" => "index missing"}
      }
    ])

    Application.put_env(:scrypath, :operator_task_test_oban_jobs, [])

    Application.put_env(:scrypath, :operator_task_test_opts,
      meilisearch_tasks: Application.fetch_env!(:scrypath, :operator_task_test_meilisearch_tasks),
      oban_inspector: TaskObanInspector,
      oban_jobs: []
    )

    assert_raise Mix.Error, ~r/scrypath.retry failed: not_retryable/, fn ->
      Mix.Task.reenable("scrypath.retry")
      Mix.Task.run("scrypath.retry", ["SearchablePost", "--id", "701"])
    end
  end

  test "scrypath.reconcile stays report-first unless an explicit action is requested" do
    Application.put_env(:scrypath, :operator_task_test_meilisearch_tasks, [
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
      }
    ])

    Application.put_env(:scrypath, :operator_task_test_oban_jobs, [
      %{
        id: 1001,
        state: "retryable",
        worker: "Scrypath.Oban.UpsertWorker",
        queue: "search_sync",
        args: %{
          "operation" => "upsert",
          "index" => "tenant_searchable_post",
          "repo" => "Elixir.Scrypath.TestSupport.FakeRepo",
          "documents" => [%{"id" => 1, "data" => %{"title" => "One"}, "source" => "fields"}],
          "document_ids" => [1]
        }
      }
    ])

    Application.put_env(:scrypath, :operator_task_test_opts,
      meilisearch_tasks: Application.fetch_env!(:scrypath, :operator_task_test_meilisearch_tasks),
      oban_inspector: TaskObanInspector,
      oban_jobs: Application.fetch_env!(:scrypath, :operator_task_test_oban_jobs)
    )

    report_output =
      capture_io(fn ->
        Mix.Task.reenable("scrypath.reconcile")

        Mix.Task.run("scrypath.reconcile", [
          "SearchablePost",
          "--target-index",
          "tenant_searchable_post__reindex"
        ])
      end)

    assert report_output =~
             "Drift signals: pending_queue_work, failed_sync_work, reindex_visibility_available, reindex_in_progress"

    assert report_output =~ "Failed work by class:"
    # The prepared index has pending work, so the retry is the only action.
    assert "Recommended actions: retry(ids=1001)" in String.split(report_output, "\n")
    refute_received {:oban_insert, _job}

    action_output =
      capture_io(fn ->
        Mix.Task.reenable("scrypath.reconcile")

        Mix.Task.run("scrypath.reconcile", [
          "SearchablePost",
          "--target-index",
          "tenant_searchable_post__reindex",
          "--action",
          "retry",
          "--id",
          "1001"
        ])
      end)

    assert action_output =~ "Applied action: retry"
    assert action_output =~ "Status: accepted"
    assert action_output =~ "Mode: oban"

    assert_received {:oban_insert, job}
    assert job.worker == "Scrypath.Oban.UpsertWorker"
  end

  test "scrypath.index.contract_drift prints Index contract OK and supports --json parity" do
    base = [
      backend: Scrypath.Meilisearch,
      sync_mode: :manual,
      index_prefix: "tenant",
      meilisearch_url: "http://localhost:7700",
      meilisearch_client: ContractDriftStub
    ]

    Application.put_env(:scrypath, :defaults, base)

    full = Scrypath.Config.resolve!(base)

    declared_wire =
      SearchablePost
      |> Settings.resolve(full)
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

    Application.put_env(:scrypath, :contract_drift_stub_get_settings, {:ok, applied})

    Application.put_env(:scrypath, :operator_task_test_opts,
      meilisearch_client: ContractDriftStub
    )

    human =
      capture_io(fn ->
        Mix.Task.reenable("scrypath.index.contract_drift")
        Mix.Task.run("scrypath.index.contract_drift", ["SearchablePost"])
      end)

    assert human =~ "Index contract OK"

    json =
      capture_io(fn ->
        Mix.Task.reenable("scrypath.index.contract_drift")
        Mix.Task.run("scrypath.index.contract_drift", ["SearchablePost", "--json"])
      end)

    decoded = Jason.decode!(json)
    assert Map.has_key?(decoded, "version")
    assert Map.has_key?(decoded, "dimensions")
  end

  test "scrypath.index.contract_drift exits 2 on drift (subprocess; avoids System.halt/1 in ExUnit)" do
    root = Path.expand("../../..", __DIR__)

    {out, code} =
      System.cmd("mix", ["run", "test/support/contract_drift_cli_drift.exs"],
        cd: root,
        env: [{"MIX_ENV", "test"}]
      )

    assert code == 2
    assert out =~ "INDEX CONTRACT DRIFT"
    assert out =~ "fields"
  end

  describe "retry by id when rows share an id" do
    test "scrypath.retry retries the Oban job when a Meilisearch task has the same id" do
      Application.put_env(:scrypath, :operator_task_test_meilisearch_tasks, [failed_task(429)])
      Application.put_env(:scrypath, :operator_task_test_oban_jobs, [retryable_job(429)])

      Application.put_env(:scrypath, :operator_task_test_opts,
        meilisearch_tasks: [],
        oban_inspector: TaskObanInspector
      )

      output = run_task("scrypath.retry", ["SearchablePost", "--id", "429"])

      assert output =~ "Retried failed work 429"
      assert_received {:oban_insert, job}
      assert job.args["document_ids"] == [9]
    end

    test "the one retryable row wins whatever the order" do
      backend = row(:meilisearch, false)
      queue = row(:oban, true)

      assert OperatorTask.find_failed_work!([backend, queue], "429") == queue
      assert OperatorTask.find_failed_work!([queue, backend], "429") == queue
    end

    test "two retryable rows with one id raise and name both sources" do
      rows = [row(:meilisearch, true), row(:oban, true)]

      assert_raise Mix.Error, ~r/429.*meilisearch, oban/, fn ->
        OperatorTask.find_failed_work!(rows, "429")
      end
    end

    test "with no retryable row the first match is kept" do
      first = row(:meilisearch, false)
      second = row(:oban, false)

      assert OperatorTask.find_failed_work!([first, second], "429") == first
    end
  end

  describe "queue observation in Mix output" do
    test "scrypath.status says the queue was not observed and gives unknown counts" do
      without_a_running_queue()

      output = run_task("scrypath.status", ["SearchablePost"])

      assert output =~ "Queue observed: no (no running Oban instance)\n"
      assert output =~ "Queue pending: unknown\n"
      assert output =~ "Queue retrying: unknown\n"
      assert output =~ "Queue failed: unknown\n"
      assert output =~ "Queue last succeeded: unknown"
      refute output =~ "Queue history:"
    end

    test "scrypath.status keeps its queue lines in manual mode" do
      without_a_running_queue()

      output = run_task("scrypath.status", ["SearchablePost", "--sync-mode", "manual"])

      assert output =~ "Queue observed: no\n"
      assert output =~ "Queue pending: 0\n"
      assert output =~ "Queue last succeeded: none"
      refute output =~ "Queue history:"
    end

    test "scrypath.status says when the queue history it read is complete" do
      Application.put_env(:scrypath, :operator_task_test_opts,
        meilisearch_tasks: [],
        oban_inspector: TaskObanInspector
      )

      output = run_task("scrypath.status", ["SearchablePost"])

      assert output =~ "Queue observed: yes\n"
      assert output =~ "Queue history: complete"
    end

    test "a cut queue list prints its count with a plus and the history as partial" do
      states =
        List.duplicate(State.new(source: :oban, kind: :queue_job, id: 1, state: :failed), 500)

      status =
        Status.new(
          schema: SearchablePost,
          mode: :oban,
          index: "tenant_searchable_post",
          queue: %{
            observed?: true,
            not_observed_reason: nil,
            truncated?: true,
            truncated_lists: [:pending, :failed],
            pending: states,
            retrying: [],
            failed: states,
            last_succeeded: nil
          }
        )

      output = OperatorTask.render_status(status)

      assert output =~ "Queue pending: 500+\n"
      assert output =~ "Queue retrying: 0\n"
      assert output =~ "Queue failed: 500+\n"
      assert output =~ "Queue last succeeded: unknown\n"
      assert output =~ "Queue history: partial"
    end

    test "each not-observed reason has plain wording" do
      for {reason, wording} <- [
            unsupported_engine: "unsupported Oban engine",
            oban_not_available: "Oban is not available",
            no_running_instance: "no running Oban instance"
          ] do
        status =
          Status.new(
            schema: SearchablePost,
            mode: :oban,
            index: "tenant_searchable_post",
            queue: %{
              observed?: false,
              not_observed_reason: reason,
              truncated?: false,
              truncated_lists: [],
              pending: [],
              retrying: [],
              failed: [],
              last_succeeded: nil
            }
          )

        assert OperatorTask.render_status(status) =~ "Queue observed: no (#{wording})\n"
      end
    end

    test "scrypath.failed keeps the Meilisearch rows and says the queue was not observed" do
      without_a_running_queue([failed_task(403)])

      output = run_task("scrypath.failed", ["SearchablePost"])

      assert output =~ "id=403 source=meilisearch"
      assert output =~ "Queue observed: no (no running Oban instance)"
    end

    test "scrypath.failed --json carries a queue object" do
      without_a_running_queue([failed_task(403)])

      decoded = Jason.decode!(run_task("scrypath.failed", ["SearchablePost", "--json"]))

      assert [%{"id" => 403}] = decoded["entries"]

      assert decoded["queue"] == %{
               "observed" => false,
               "not_observed_reason" => "no_running_instance",
               "truncated" => false,
               "truncated_lists" => []
             }
    end

    test "scrypath.reconcile says the queue was not observed" do
      without_a_running_queue()

      output = run_task("scrypath.reconcile", ["SearchablePost"])

      assert output =~ "Queue observed: no (no running Oban instance)"
    end

    test "scrypath.retry says the queue was not observed when it finds no row" do
      without_a_running_queue()

      assert_raise Mix.Error,
                   ~r/no failed work found for id 999.*Oban queue was not observed \(no running Oban instance\)/,
                   fn -> run_task("scrypath.retry", ["SearchablePost", "--id", "999"]) end
    end

    test "a failed queue read prints a readable message" do
      for {code, wording} <- [
            undefined_table: "could not read the Oban queue \\(undefined_table\\)",
            timeout: "could not read the Oban queue: the read timed out"
          ] do
        Application.put_env(:scrypath, :operator_task_test_read_failure, code)

        Application.put_env(:scrypath, :operator_task_test_opts,
          meilisearch_tasks: [],
          oban_inspector: FailingObanInspector
        )

        assert_raise Mix.Error, Regex.compile!("scrypath.status failed: " <> wording), fn ->
          run_task("scrypath.status", ["SearchablePost"])
        end
      end
    end

    test "a not-observed error prints a readable message" do
      assert_raise Mix.Error,
                   ~r/the Oban queue was not read \(no running Oban instance\)/,
                   fn ->
                     OperatorTask.error!(
                       "scrypath.failed",
                       {:oban_queue_not_observed, :no_running_instance}
                     )
                   end
    end
  end

  describe "task history in Mix output" do
    @partial "Backend history: partial (read the newest 1000 tasks of each status)"

    test "status and reconcile say when the backend history is complete" do
      put_history([failed_task(403)])

      for name <- ["scrypath.status", "scrypath.reconcile"] do
        output = run_task(name, ["SearchablePost", "--sync-mode", "manual"])

        assert output =~ "Backend history: complete\n"
        refute output =~ "Backend history: partial"
      end

      assert run_task("scrypath.failed", ["SearchablePost", "--sync-mode", "manual"]) =~
               "Backend history: complete\n"
    end

    test "status and reconcile say a long history is partial and that both lists are complete" do
      put_history(History.long_history())

      for name <- ["scrypath.status", "scrypath.reconcile"] do
        output = run_task(name, ["SearchablePost", "--sync-mode", "manual"])

        assert output =~ @partial <> "; pending and failed lists are complete\n"
        refute output =~ "+"
      end
    end

    test "scrypath.failed says every failed task was read when only other history was cut" do
      put_history(History.long_history())

      output = run_task("scrypath.failed", ["SearchablePost", "--sync-mode", "manual"])

      assert output =~ "Failed work: 1\n"
      assert output =~ @partial <> "; every failed task was read\n"
    end

    test "a cut failed list prints its count with a plus" do
      put_history(History.tasks(1..1_001, "failed"))
      args = ["SearchablePost", "--sync-mode", "manual"]

      status = run_task("scrypath.status", args)
      assert status =~ "Backend failed: 1000+\n"
      assert status =~ "Backend pending: 0\n"
      assert status =~ @partial <> "\n"

      for name <- ["scrypath.failed", "scrypath.reconcile"] do
        output = run_task(name, args)

        assert output =~ "Failed work: 1000+\n"
        assert output =~ @partial <> "\n"
      end
    end

    test "a cut pending list prints its count with a plus" do
      put_history(History.tasks(1..2, "enqueued"))

      output =
        run_task("scrypath.status", [
          "SearchablePost",
          "--sync-mode",
          "manual",
          "--task-history-limit",
          "1"
        ])

      assert output =~ "Backend pending: 1+\n"
      assert output =~ "Backend failed: 0\n"
      assert output =~ "Backend history: partial (read the newest 1 tasks of each status)\n"
    end

    test "scrypath.failed --json carries a backend object" do
      put_history(History.long_history())

      output =
        run_task("scrypath.failed", ["SearchablePost", "--sync-mode", "manual", "--json"])

      assert %{"backend" => backend, "queue" => %{}} = Jason.decode!(output)
      assert backend == %{"truncated" => true, "truncated_lists" => []}
    end

    test "hidden history prints a readable message" do
      assert_raise Mix.Error,
                   ~r/scrypath.status failed: the API key cannot see the task history of index tenant_searchable_post/,
                   fn ->
                     OperatorTask.error!(
                       "scrypath.status",
                       {:task_history_not_visible, %{index_uid: "tenant_searchable_post"}}
                     )
                   end
    end

    defp put_history(tasks) do
      Application.put_env(:scrypath, :operator_task_test_meilisearch_tasks, tasks)
    end
  end

  # The configured `oban:` module is a stand-in with no running instance, and no inspector
  # or job list is passed, so Scrypath's own reader is asked.
  defp without_a_running_queue(tasks \\ []) do
    Application.put_env(:scrypath, :operator_task_test_meilisearch_tasks, tasks)
    Application.put_env(:scrypath, :operator_task_test_opts, meilisearch_tasks: [])
  end

  defp run_task(name, args) do
    capture_io(fn ->
      Mix.Task.reenable(name)
      Mix.Task.run(name, args)
    end)
  end

  defp failed_task(uid) do
    %{
      "uid" => uid,
      "status" => "failed",
      "type" => "documentAdditionOrUpdate",
      "indexUid" => "tenant_searchable_post",
      "error" => %{"message" => "write failed"}
    }
  end

  describe "backfill action" do
    setup do
      Process.put(:backfill_rows, [
        %BackfillPost{id: 1, title: "One"},
        %BackfillPost{id: 2, title: "Two"}
      ])

      failed = %{
        "uid" => 801,
        "status" => "failed",
        "type" => "documentAdditionOrUpdate",
        "indexUid" => "tenant_backfill_post",
        "error" => %{"message" => "write failed"}
      }

      Application.put_env(:scrypath, :operator_task_test_meilisearch_tasks, [failed])

      Application.put_env(:scrypath, :operator_task_test_opts,
        meilisearch_tasks: [failed],
        oban_inspector: TaskObanInspector,
        oban_jobs: []
      )

      :ok
    end

    test "the guide's backfill command runs" do
      argv = guide_backfill_argv()

      result = run_catching("scrypath.reconcile", argv)

      output =
        case result do
          {:ok, output} ->
            output

          other ->
            flunk(
              "the guide's command #{Enum.join(argv, " ")} did not run: " <> raised_message(other)
            )
        end

      assert output =~ "Applied action: backfill"
      assert_received {:backfill_upsert, "tenant_backfill_post", documents}
      assert Enum.map(documents, & &1.id) == [1, 2]
    end

    test "a missing --batch-size fails with a plain message" do
      argv = without_switch(guide_backfill_argv(), "--batch-size")

      assert_raise Mix.Error, ~r/--batch-size/, fn ->
        Mix.Task.reenable("scrypath.reconcile")
        Mix.Task.run("scrypath.reconcile", argv)
      end
    end

    test "a missing repo fails with a plain message" do
      argv = without_switch(guide_backfill_argv(), "--repo")

      assert_raise Mix.Error, ~r/--repo/, fn ->
        Mix.Task.reenable("scrypath.reconcile")
        Mix.Task.run("scrypath.reconcile", argv)
      end
    end

    test "a non-positive --batch-size fails with a plain message" do
      argv =
        guide_backfill_argv()
        |> without_switch("--batch-size")
        |> Kernel.++(["--batch-size", "0"])

      assert_raise Mix.Error, ~r/positive integer/, fn ->
        Mix.Task.reenable("scrypath.reconcile")
        Mix.Task.run("scrypath.reconcile", argv)
      end
    end

    test "the backfill action receives only options the backfill schema accepts" do
      resolved =
        Scrypath.Config.resolve!(
          repo: BackfillRepo,
          oban: RecordingOban,
          oban_queue: :search_sync,
          otp_app: :scrypath
        )

      filtered = OperatorTask.backfill_opts(resolved, 500)

      for key <- [:sync_mode, :oban, :oban_queue, :otp_app, :max_schemas] do
        refute Keyword.has_key?(filtered, key), "#{key} reached the backfill options"
      end

      assert filtered[:batch_size] == 500
      assert filtered[:repo] == BackfillRepo
      assert is_list(Scrypath.Options.validate_backfill_options!(filtered))
    end

    # A guard: this passes before the fix too, and keeps a mistyped switch from being ignored.
    test "an unknown option fails with a plain message" do
      argv = guide_backfill_argv() ++ ["--bogus-switch", "1"]

      assert_raise Mix.Error, ~r/invalid options/, fn ->
        Mix.Task.reenable("scrypath.reconcile")
        Mix.Task.run("scrypath.reconcile", argv)
      end
    end
  end

  # The argv of the guide's backfill line. Only the closed list of renames is applied: the
  # example schema and repo names become the test's own.
  defp guide_backfill_argv do
    line =
      "guides/operator-mix-tasks.md"
      |> Guides.fence!("--action backfill", lang: "bash")
      |> String.split("\n")
      |> Enum.find(&String.contains?(&1, "--action backfill"))

    line
    |> String.replace("MyApp.Blog.Post", inspect(BackfillPost))
    |> String.replace("MyApp.Repo", inspect(BackfillRepo))
    |> OptionParser.split()
    |> Enum.drop(2)
  end

  defp without_switch(argv, switch) do
    case Enum.find_index(argv, &(&1 == switch)) do
      nil -> argv
      index -> argv |> List.delete_at(index + 1) |> List.delete_at(index)
    end
  end

  defp run_catching(task, argv) do
    parent = self()

    output =
      capture_io(fn ->
        Mix.Task.reenable(task)

        result =
          try do
            Mix.Task.run(task, argv)
            :ok
          rescue
            error -> {:raised, error}
          end

        send(parent, {:task_result, result})
      end)

    receive do
      {:task_result, :ok} -> {:ok, output}
      {:task_result, {:raised, error}} -> {:raised, error}
    end
  end

  defp raised_message({:raised, error}), do: Exception.message(error)
  defp raised_message(other), do: inspect(other)

  defp retryable_job(id) do
    %{
      id: id,
      state: "retryable",
      worker: "Scrypath.Oban.UpsertWorker",
      queue: "search_sync",
      args: %{
        "operation" => "upsert",
        "index" => "tenant_searchable_post",
        "repo" => "Elixir.Scrypath.TestSupport.FakeRepo",
        "document_ids" => [9]
      }
    }
  end

  defp row(source, retryable?) do
    %FailedWork{
      id: 429,
      schema: SearchablePost,
      mode: :oban,
      source: source,
      operation: :upsert,
      state: :failed,
      retryable?: retryable?
    }
  end

  defp put_env_or_delete(key, nil), do: Application.delete_env(:scrypath, key)
  defp put_env_or_delete(key, value), do: Application.put_env(:scrypath, key, value)
end
