defmodule Scrypath.Operator.DiagnosisIncidentTest do
  use ExUnit.Case, async: false
  import ExUnit.CaptureLog
  require Logger

  @clock ~U[2026-01-01 00:00:00Z]
  @task %{
    "uid" => 9,
    "status" => "failed",
    "type" => "documentDeletion",
    "indexUid" => "scrypath_searchable_post",
    "error" => %{"type" => "invalid_request", "message" => "backend_private_marker"}
  }

  defmodule Client do
    def tasks(filters, _config) do
      send(self(), {:tasks, filters})
      tasks = Process.get(:incident_tasks)

      {:ok,
       %{
         results:
           Enum.filter(
             tasks,
             &(&1["status"] in String.split(filters[:statuses], ",") and
                 &1["indexUid"] in filters[:index_uids])
           ),
         next: nil
       }}
    end
  end

  defmodule Inspector do
    def list_jobs(schema, _config) do
      send(self(), {:queue, schema})
      if Process.get(:plant_queue), do: {:ok, []}, else: {:error, "queue_private_marker"}
    end
  end

  # The ledger lives outside the reader's process, so a rescued reader exception cannot
  # erase an unexpected call. Fixture contents are kept separately for mutation checks.
  defmodule LedgerClient do
    def tasks(filters, _config) do
      ledger = Process.get(:incident_ledger)
      Agent.update(ledger, &Map.update!(&1, :calls, fn calls -> calls ++ [{:tasks, filters}] end))
      fixture = Agent.get(ledger, & &1)

      if fixture.backend_error do
        raise "exception_secret_marker"
      else
        page(fixture, filters)
      end
    end

    defp page(fixture, filters) do
      rows =
        Enum.filter(fixture.tasks, fn task ->
          task["indexUid"] in filters[:index_uids] and
            task["status"] in String.split(filters[:statuses], ",") and
            (is_nil(filters[:from]) or task["uid"] <= filters[:from])
        end)
        |> Enum.sort_by(& &1["uid"], :desc)

      {page, rest} =
        Enum.split(rows, min(filters[:limit], fixture.page_size || filters[:limit]))

      next =
        cond do
          rest != [] -> hd(rest)["uid"]
          filters[:statuses] in fixture.cuts and page != [] -> hd(page)["uid"]
          true -> nil
        end

      {:ok, %{results: page, next: next}}
    end
  end

  defmodule LedgerInspector do
    def list_jobs(schema, _config) do
      ledger = Process.get(:incident_ledger)
      Agent.update(ledger, &Map.update!(&1, :calls, fn calls -> calls ++ [{:queue, schema}] end))
      fixture = Agent.get(ledger, & &1)
      if fixture.queue_error, do: {:error, "queue_error_secret_marker"}, else: {:ok, fixture.jobs}
    end
  end

  defp run_case(tasks, jobs, options \\ []) do
    {:ok, ledger} =
      Agent.start_link(fn ->
        %{
          tasks: tasks,
          jobs: jobs,
          calls: [],
          backend_error: options[:backend_error] || false,
          queue_error: options[:queue_error] || false,
          cuts: options[:cuts] || [],
          page_size: options[:page_size]
        }
      end)

    on_exit(fn -> if Process.alive?(ledger), do: Agent.stop(ledger) end)
    Process.put(:incident_ledger, ledger)
    before = Agent.get(ledger, &Map.take(&1, [:tasks, :jobs]))

    opts = [
      backend: Scrypath.Meilisearch,
      sync_mode: options[:mode] || :oban,
      oban_queue: :search,
      meilisearch_client: LedgerClient,
      oban_inspector: LedgerInspector,
      observed_at: @clock,
      environment: :test,
      task_history_limit: options[:limit] || 1000,
      meilisearch_url: "https://uri_user_secret_marker:uri_pass_secret_marker@example.invalid",
      meilisearch_api_key: "key_secret_marker"
    ]

    opts =
      if options[:absent_oban],
        do: opts |> Keyword.delete(:oban_inspector) |> Keyword.put(:oban, NoSuchOban),
        else: opts

    result = Scrypath.diagnose(SearchablePost, opts)
    {result, ledger, before}
  end

  defp expected_calls(limit, queue?, backend_error \\ false) do
    statuses =
      if backend_error,
        do: ["enqueued,processing"],
        else: ["enqueued,processing", "failed", "canceled", "succeeded"]

    Enum.map(statuses, fn status ->
      {:tasks,
       [
         index_uids: ["scrypath_searchable_post"],
         types: ["documentAdditionOrUpdate", "documentDeletion"],
         statuses: status,
         limit: limit
       ]}
    end) ++ if(queue?, do: [{:queue, SearchablePost}], else: [])
  end

  defp assert_ledger(ledger, before, expected) do
    actual = Agent.get(ledger, & &1)
    assert actual.calls == expected
    assert Map.take(actual, [:tasks, :jobs]) == before
  end

  defp assert_private(value) do
    text = inspect(value, limit: :infinity, printable_limit: :infinity)

    for marker <-
          ~w(payload_secret_marker key_secret_marker uri_user_secret_marker uri_pass_secret_marker exception_secret_marker backend_secret_marker job_args_secret_marker job_error_secret_marker queue_error_secret_marker),
        do: refute(text =~ marker)
  end

  defp source(state, visibility, counts, reasons, opts \\ []) do
    %{
      "state" => state,
      "unavailable_reason" => opts[:reason],
      "visibility" => visibility,
      "cuts" => opts[:cuts] || [],
      "success_cuts" => opts[:success_cuts] || [],
      "counts" => counts,
      "reason_counts" => reasons,
      "details_omitted" => opts[:omitted] || false
    }
  end

  defp counts(failed, retrying, pending, cuts \\ []) do
    Map.new([{"failed", failed}, {"retrying", retrying}, {"pending", pending}], fn {name, value} ->
      {name, %{"value" => value, "lower_bound" => name in cuts}}
    end)
  end

  defp check_report({tag, json}, expected) do
    assert tag == expected.tag
    assert_private(json)
    report = Jason.decode!(json)
    assert_private(report)

    assert Map.take(report, ~w(format schema mode observed_at environment outcome priority)) ==
             %{
               "format" => "0.1",
               "schema" => "SearchablePost",
               "mode" => expected.mode,
               "observed_at" => "2026-01-01T00:00:00Z",
               "environment" => "test",
               "outcome" => Atom.to_string(expected.tag),
               "priority" => expected.priority
             }

    assert report["sources"] == %{"backend" => expected.backend, "queue" => expected.queue}
    assert report["references"] == expected.refs
    assert Enum.map(report["checks"], & &1["code"]) == expected.checks
  end

  defp diagnose(plant, tasks \\ [@task]) do
    Process.put(:incident_tasks, tasks)
    Process.put(:plant_queue, plant)

    Scrypath.diagnose(SearchablePost,
      backend: Scrypath.Meilisearch,
      sync_mode: :oban,
      oban_queue: :search,
      meilisearch_client: Client,
      oban_inspector: Inspector,
      observed_at: @clock,
      environment: :test
    )
  end

  defp assert_incident({tag, json}) do
    assert tag == :problem
    refute json =~ "private_marker"
    report = Jason.decode!(json)
    assert report["format"] == "0.1"
    assert report["schema"] == "SearchablePost"
    assert report["mode"] == "oban"
    assert report["observed_at"] == "2026-01-01T00:00:00Z"
    assert report["environment"] == "test"
    assert report["outcome"] == "problem"
    assert report["priority"] == "failed"

    assert report["sources"]["backend"] == %{
             "state" => "observed",
             "unavailable_reason" => nil,
             "visibility" => "verified",
             "cuts" => [],
             "success_cuts" => [],
             "counts" => %{
               "failed" => %{"value" => 1, "lower_bound" => false},
               "retrying" => %{"value" => 0, "lower_bound" => false},
               "pending" => %{"value" => 0, "lower_bound" => false}
             },
             "reason_counts" => %{"validation" => 1},
             "details_omitted" => false
           }

    assert report["sources"]["queue"] == %{
             "state" => "error",
             "unavailable_reason" => "read_failed",
             "visibility" => "unverified",
             "cuts" => [],
             "success_cuts" => [],
             "counts" => nil,
             "reason_counts" => nil,
             "details_omitted" => false
           }

    assert report["references"] == [
             %{"source" => "backend", "id" => "9", "state" => "failed", "reason" => "validation"}
           ]

    assert Enum.map(report["checks"], & &1["code"]) == ["inspect_failed", "inspect_queue"]
  end

  defp take_calls do
    for _ <- 1..5 do
      receive do
        message -> message
      after
        0 -> :missing_call
      end
    end
  end

  test "known failed task remains visible when the queue read fails" do
    assert_incident(diagnose(System.get_env("SCRYPATH_PLANT_QUEUE") == "1"))

    calls = take_calls()

    expected =
      for status <- ["enqueued,processing", "failed", "canceled", "succeeded"],
          do:
            {:tasks,
             [
               index_uids: ["scrypath_searchable_post"],
               types: ["documentAdditionOrUpdate", "documentDeletion"],
               statuses: status,
               limit: 1000
             ]}

    assert calls == expected ++ [{:queue, SearchablePost}]
    refute_received {:tasks, _}
    refute_received {:queue, _}
    assert Process.get(:incident_tasks) == [@task]
    assert_raise ExUnit.AssertionError, fn -> assert_incident(diagnose(true)) end
  end

  test "live pending tasks are visible but prepared-index work is never read" do
    for status <- ["enqueued", "processing"] do
      live = Map.merge(@task, %{"uid" => 4, "status" => status})
      retained = Map.merge(@task, %{"uid" => 3, "status" => "succeeded"})

      prepared =
        Map.merge(@task, %{
          "uid" => 77,
          "status" => "enqueued",
          "indexUid" => "scrypath_searchable_post__reindex"
        })

      fixture = [live, retained, prepared]
      assert {:problem, json} = diagnose(true, fixture)
      report = Jason.decode!(json)
      assert report["priority"] == "pending"

      assert report["sources"]["backend"]["counts"]["pending"] == %{
               "value" => 1,
               "lower_bound" => false
             }

      assert report["references"] == [
               %{
                 "source" => "backend",
                 "id" => "4",
                 "state" => "pending",
                 "reason" => "validation"
               }
             ]

      refute json =~ "77"
      assert Process.get(:incident_tasks) == fixture
      calls = take_calls()

      assert calls == expected_calls(1000, true)
    end
  end

  test "held-out colliding identifiers retain source and class despite hostile records" do
    task =
      Map.merge(@task, %{
        "uid" => 42,
        "payload" => "payload_secret_marker",
        "error" => %{"type" => "invalid_request", "message" => "backend_secret_marker"}
      })

    jobs = [
      %{
        id: 42,
        state: "discarded",
        args: %{"secret" => "job_args_secret_marker"},
        errors: [%{"error" => "timeout job_error_secret_marker"}]
      },
      %{id: 41, state: "retryable"},
      %{id: 40, state: "available"}
    ]

    {result, ledger, before} = run_case([task], jobs)

    expected = %{
      tag: :problem,
      mode: "oban",
      priority: "failed",
      backend: source("observed", "verified", counts(1, 0, 0), %{"validation" => 1}),
      queue: source("observed", "verified", counts(1, 1, 1), %{"transport" => 1, "unknown" => 2}),
      refs: [
        %{"source" => "backend", "id" => "42", "state" => "failed", "reason" => "validation"},
        %{"source" => "queue", "id" => "42", "state" => "failed", "reason" => "transport"},
        %{"source" => "queue", "id" => "41", "state" => "retrying", "reason" => "unknown"},
        %{"source" => "queue", "id" => "40", "state" => "pending", "reason" => "unknown"}
      ],
      checks: ~w(inspect_failed inspect_retrying inspect_pending)
    }

    check_report(result, expected)
    assert_ledger(ledger, before, expected_calls(1000, true))

    assert_raise ExUnit.AssertionError, fn ->
      check_report(result, put_in(expected.queue["counts"]["failed"]["value"], 0))
    end
  end

  test "empty history, unused and observed empty queues, missing instance and read errors remain distinct" do
    success = Map.merge(@task, %{"uid" => 12, "status" => "succeeded"})
    empty = source("observed", "unverified", counts(0, 0, 0), %{})
    observed = source("observed", "verified", counts(0, 0, 0), %{})
    unused = source("unused", "unverified", nil, nil, reason: "sync_mode")
    unread = source("unread", "unverified", nil, nil, reason: "no_running_instance")
    error = source("error", "unverified", nil, nil, reason: "read_failed")

    cases = [
      {[], [], [mode: :manual],
       %{
         tag: :incomplete,
         mode: "manual",
         priority: nil,
         backend: empty,
         queue: unused,
         refs: [],
         checks: ~w(inspect_backend)
       }},
      {[success], [], [],
       %{
         tag: :clear,
         mode: "oban",
         priority: nil,
         backend: observed,
         queue: observed,
         refs: [],
         checks: []
       }},
      {[], [], [absent_oban: true],
       %{
         tag: :incomplete,
         mode: "oban",
         priority: nil,
         backend: empty,
         queue: unread,
         refs: [],
         checks: ~w(inspect_backend inspect_queue)
       }},
      {[success], [], [backend_error: true],
       %{
         tag: :incomplete,
         mode: "oban",
         priority: nil,
         backend: error,
         queue: observed,
         refs: [],
         checks: ~w(inspect_backend)
       }},
      {[success], [], [queue_error: true],
       %{
         tag: :incomplete,
         mode: "oban",
         priority: nil,
         backend: observed,
         queue: error,
         refs: [],
         checks: ~w(inspect_queue)
       }},
      {[success], [], [backend_error: true, queue_error: true],
       %{
         tag: :incomplete,
         mode: "oban",
         priority: nil,
         backend: error,
         queue: error,
         refs: [],
         checks: ~w(inspect_backend inspect_queue)
       }}
    ]

    for {tasks, jobs, opts, expected} <- cases do
      {result, ledger, before} = run_case(tasks, jobs, opts)
      check_report(result, expected)

      assert_ledger(
        ledger,
        before,
        expected_calls(
          1000,
          opts[:mode] != :manual and !opts[:absent_oban],
          !!opts[:backend_error]
        )
      )
    end
  end

  test "cancellation and bounded windows expose relevant and success-only cuts" do
    cancelled = Map.merge(@task, %{"uid" => 33, "status" => "canceled"})
    success = Map.merge(@task, %{"uid" => 34, "status" => "succeeded"})

    for {task, window, expected} <- [
          {cancelled, "canceled",
           %{
             tag: :problem,
             mode: "manual",
             priority: "failed",
             backend:
               source("observed", "verified", counts(1, 0, 0, ["failed"]), %{"validation" => 1},
                 cuts: ["failed"]
               ),
             queue: source("unused", "unverified", nil, nil, reason: "sync_mode"),
             refs: [
               %{
                 "source" => "backend",
                 "id" => "33",
                 "state" => "failed",
                 "reason" => "validation"
               }
             ],
             checks: ~w(inspect_failed inspect_backend)
           }},
          {success, "succeeded",
           %{
             tag: :clear,
             mode: "manual",
             priority: nil,
             backend:
               source("observed", "verified", counts(0, 0, 0), %{}, success_cuts: ["succeeded"]),
             queue: source("unused", "unverified", nil, nil, reason: "sync_mode"),
             refs: [],
             checks: []
           }}
        ] do
      {result, ledger, before} = run_case([task], [], mode: :manual, limit: 1, cuts: [window])
      check_report(result, expected)
      assert_ledger(ledger, before, expected_calls(1, false))
    end
  end

  test "a success superseding a cut pending observation still leaves a gap" do
    pending = Map.merge(@task, %{"uid" => 23, "status" => "enqueued"})
    success = Map.merge(@task, %{"uid" => 23, "status" => "succeeded"})

    {result, ledger, before} =
      run_case([pending, success], [], mode: :manual, limit: 1, cuts: ["enqueued,processing"])

    expected = %{
      tag: :incomplete,
      mode: "manual",
      priority: nil,
      backend:
        source("observed", "verified", counts(0, 0, 0, ["pending"]), %{}, cuts: ["pending"]),
      queue: source("unused", "unverified", nil, nil, reason: "sync_mode"),
      refs: [],
      checks: ~w(inspect_backend)
    }

    check_report(result, expected)
    assert_ledger(ledger, before, expected_calls(1, false))
  end

  test "prepared-only pending work does not contaminate live success" do
    live = Map.merge(@task, %{"uid" => 13, "status" => "succeeded"})

    prepared =
      Map.merge(@task, %{
        "uid" => 77,
        "status" => "enqueued",
        "indexUid" => "scrypath_searchable_post__reindex"
      })

    {result, ledger, before} = run_case([live, prepared], [])

    expected = %{
      tag: :clear,
      mode: "oban",
      priority: nil,
      backend: source("observed", "verified", counts(0, 0, 0), %{}),
      queue: source("observed", "verified", counts(0, 0, 0), %{}),
      refs: [],
      checks: []
    }

    check_report(result, expected)
    assert Agent.get(ledger, & &1.tasks) == [live, prepared]
    assert_ledger(ledger, before, expected_calls(1000, true))
  end

  test "a failed task remains a problem when the Oban instance is absent" do
    {result, ledger, before} = run_case([@task], [], absent_oban: true)

    expected = %{
      tag: :problem,
      mode: "oban",
      priority: "failed",
      backend: source("observed", "verified", counts(1, 0, 0), %{"validation" => 1}),
      queue: source("unread", "unverified", nil, nil, reason: "no_running_instance"),
      refs: [%{"source" => "backend", "id" => "9", "state" => "failed", "reason" => "validation"}],
      checks: ~w(inspect_failed inspect_queue)
    }

    check_report(result, expected)
    assert_ledger(ledger, before, expected_calls(1000, false))
  end

  test "reference sampling reports omissions without changing counts" do
    tasks = for id <- 1..21, do: Map.put(@task, "uid", id)
    {result, ledger, before} = run_case(tasks, [], mode: :manual)

    refs =
      for id <- 21..2//-1,
          do: %{
            "source" => "backend",
            "id" => Integer.to_string(id),
            "state" => "failed",
            "reason" => "validation"
          }

    expected = %{
      tag: :problem,
      mode: "manual",
      priority: "failed",
      backend:
        source("observed", "verified", counts(21, 0, 0), %{"validation" => 21}, omitted: true),
      queue: source("unused", "unverified", nil, nil, reason: "sync_mode"),
      refs: refs,
      checks: ~w(inspect_failed)
    }

    check_report(result, expected)
    assert_ledger(ledger, before, expected_calls(1000, false))
  end

  test "the bounded second page carries the exact cursor and remaining limit" do
    tasks = for id <- [30, 20], do: Map.put(@task, "uid", id)
    {result, ledger, before} = run_case(tasks, [], mode: :manual, limit: 3, page_size: 1)

    refs =
      for id <- [30, 20],
          do: %{
            "source" => "backend",
            "id" => Integer.to_string(id),
            "state" => "failed",
            "reason" => "validation"
          }

    expected = %{
      tag: :problem,
      mode: "manual",
      priority: "failed",
      backend: source("observed", "verified", counts(2, 0, 0), %{"validation" => 2}),
      queue: source("unused", "unverified", nil, nil, reason: "sync_mode"),
      refs: refs,
      checks: ~w(inspect_failed)
    }

    check_report(result, expected)
    [pending, failed, canceled, succeeded] = expected_calls(3, false)

    second =
      {:tasks,
       [
         from: 20,
         index_uids: ["scrypath_searchable_post"],
         types: ["documentAdditionOrUpdate", "documentDeletion"],
         statuses: "failed",
         limit: 2
       ]}

    assert_ledger(ledger, before, [pending, failed, second, canceled, succeeded])
  end

  def telemetry_event(event, measurements, metadata, owner) do
    if self() == owner, do: send(owner, {:incident_telemetry, event, measurements, metadata})
  end

  test "real in-process requests emit private-safe request telemetry" do
    events = for suffix <- [:start, :stop], do: [:scrypath, :meilisearch, :request, suffix]
    id = {__MODULE__, make_ref()}
    :ok = :telemetry.attach_many(id, events, &__MODULE__.telemetry_event/4, self())
    on_exit(fn -> :telemetry.detach(id) end)
    stub = {__MODULE__, make_ref()}
    owner = self()

    Req.Test.stub(stub, fn conn ->
      conn = Plug.Conn.fetch_query_params(conn)
      send(owner, {:real_request, conn.method, conn.request_path, conn.query_params})

      rows =
        if conn.query_params["statuses"] == "succeeded",
          do: [
            Map.merge(@task, %{
              "uid" => 55,
              "status" => "succeeded",
              "payload" => "payload_secret_marker"
            })
          ],
          else: []

      Req.Test.json(conn, %{"results" => rows})
    end)

    result =
      Scrypath.diagnose(SearchablePost,
        backend: Scrypath.Meilisearch,
        sync_mode: :manual,
        meilisearch_url: "http://uri_user_secret_marker:uri_pass_secret_marker@example.invalid",
        meilisearch_api_key: "key_secret_marker",
        req_options: [plug: {Req.Test, stub}, retry: false],
        observed_at: @clock,
        environment: :test
      )

    assert {:clear, _} = result
    assert_private(result)

    for status <- ["enqueued,processing", "failed", "canceled", "succeeded"] do
      assert_receive {:real_request, "GET", "/tasks", params}
      assert params["statuses"] == status

      assert_receive {:incident_telemetry, [:scrypath, :meilisearch, :request, :start] = event,
                      measurements, metadata}

      assert metadata[:method] == :get and metadata[:path] == "/tasks"
      assert_private({event, measurements, metadata})

      assert_receive {:incident_telemetry, [:scrypath, :meilisearch, :request, :stop] = event,
                      measurements, metadata}

      assert metadata[:method] == :get and metadata[:path] == "/tasks"
      assert_private({event, measurements, metadata})
    end

    refute_received {:real_request, _, _, _}
    refute_received {:incident_telemetry, _, _, _}
    assert :ok = :telemetry.detach(id)
  end

  test "invalid public invocations perform no reads and return only the fixed error" do
    {_, ledger, _} = run_case([], [])
    Agent.update(ledger, &%{&1 | calls: []})
    fixed = ~s({"format":"0.1","outcome":"error","error":"report_unavailable"})

    base = [
      backend: Scrypath.Meilisearch,
      sync_mode: :oban,
      oban_queue: :search,
      meilisearch_client: LedgerClient,
      oban_inspector: LedgerInspector
    ]

    for invalid <- [
          [format: "unsupported"],
          [observed_at: :invalid],
          [task_history_limit: 0],
          [meilisearch_url: 42],
          [sync_mode: :invalid]
        ] do
      assert {:error, ^fixed} = Scrypath.diagnose(SearchablePost, Keyword.merge(base, invalid))
      assert_private(fixed)
      assert Agent.get(ledger, & &1.calls) == []
    end
  end

  test "privacy and read-only assertions reject planted leaks, calls and mutations" do
    {result, ledger, before} = run_case([@task], [])
    assert_private(result)
    calls = expected_calls(1000, true)
    assert_ledger(ledger, before, calls)

    for marker <-
          ~w(payload_secret_marker key_secret_marker uri_user_secret_marker uri_pass_secret_marker exception_secret_marker backend_secret_marker job_args_secret_marker job_error_secret_marker queue_error_secret_marker) do
      assert_raise ExUnit.AssertionError, fn -> assert_private(%{value: marker}) end
    end

    Agent.update(
      ledger,
      &Map.update!(&1, :calls, fn calls -> calls ++ [{:write, :unexpected}] end)
    )

    assert_raise ExUnit.AssertionError, fn -> assert_ledger(ledger, before, calls) end
    Agent.update(ledger, &%{&1 | calls: calls ++ [{:tasks, [index_uids: ["foreign"]]}]})
    assert_raise ExUnit.AssertionError, fn -> assert_ledger(ledger, before, calls) end
    Agent.update(ledger, &%{&1 | calls: calls, jobs: [%{id: 99}]})
    assert_raise ExUnit.AssertionError, fn -> assert_ledger(ledger, before, calls) end
  end

  test "process-owned logs and observed telemetry reject deliberate leaks" do
    owner = self()
    id = {__MODULE__, make_ref()}

    events = [
      [:scrypath, :meilisearch, :request, :start],
      [:scrypath, :meilisearch, :request, :stop],
      [:scrypath, :meilisearch, :request, :exception],
      [:scrypath, :operator, :failed_work, :observed]
    ]

    :ok = :telemetry.attach_many(id, events, &__MODULE__.telemetry_event/4, owner)

    on_exit(fn -> :telemetry.detach(id) end)

    log =
      capture_log(fn ->
        {result, ledger, before} =
          run_case([@task], [
            %{
              id: 7,
              state: "discarded",
              args: %{"x" => "job_args_secret_marker"},
              errors: ["job_error_secret_marker"]
            }
          ])

        assert_private(result)
        assert_ledger(ledger, before, expected_calls(1000, true))
        Logger.flush()
      end)

    assert_private(log)
    refute_received {:incident_telemetry, _, _, _}

    planted_log =
      capture_log(fn ->
        Logger.warning("payload_secret_marker")
        Logger.flush()
      end)

    assert_raise ExUnit.AssertionError, fn -> assert_private(planted_log) end
    event = hd(events)

    for {measurements, metadata} <- [
          {%{value: "payload_secret_marker"}, %{}},
          {%{}, %{value: "job_args_secret_marker"}}
        ] do
      :telemetry.execute(event, measurements, metadata)
      assert_receive {:incident_telemetry, ^event, ^measurements, ^metadata}

      assert_raise ExUnit.AssertionError, fn ->
        assert_private({event, measurements, metadata})
      end
    end

    assert :ok = :telemetry.detach(id)
  end
end
