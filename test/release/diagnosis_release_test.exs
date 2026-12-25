defmodule Scrypath.Release.DiagnosisReleaseTest do
  use ExUnit.Case, async: false

  alias Scrypath.Release.{DiagnosisConsumer, DiagnosisServices}

  @moduletag :integration
  @scenarios ~w(package scoped_witness mix fresh_eval live_rpc denied_backend hidden_backend database_grants write_denials unchanged cleanup)
  @receipt "SCRYPATH_DIAGNOSIS_RECEIPT"

  # A green command with no executed tests is never a release witness.
  if path = System.get_env(@receipt) do
    expected_receipt = Enum.join(@scenarios, "\n") <> "\n"

    ExUnit.after_suite(fn stats ->
      unless stats.total == 1 and stats.failures == 0 and stats.skipped == 0 and
               stats.excluded == 0 and
               File.read(path) == {:ok, expected_receipt} do
        IO.puts(:stderr, "Incomplete diagnosis release acceptance")
        System.halt(1)
      end
    end)
  end

  @tag :diagnosis_release
  @tag timeout: 600_000
  test "the packaged host returns bounded evidence across both release lifecycles" do
    assert System.get_env("SCRYPATH_INTEGRATION") == "1"
    receipt = System.fetch_env!(@receipt)
    refute File.exists?(receipt)

    guide =
      File.read!(
        System.get_env("SCRYPATH_DIAGNOSIS_GUIDE_CONTROL", "guides/operator-mix-tasks.md")
      )

    assert_guide!(guide)

    assert_raise ExUnit.AssertionError, fn ->
      assert_guide!(String.replace(guide, "MyApp.Incident.print()", "MyApp.Other.print()"))
    end

    started = System.monotonic_time(:millisecond)

    scenarios =
      DiagnosisConsumer.with_consumer(fn consumer ->
        assert_failed_start_cleanup!(consumer)
        IO.puts("Packaged build: #{System.monotonic_time(:millisecond) - started} ms")

        DiagnosisServices.with_services(fn services ->
          assert services.index == "scrypath_post"
          assert is_integer(services.target_id)
          assert is_integer(services.job_id)
          before = DiagnosisServices.snapshot!(services)
          assert before.target["uid"] == services.target_id
          assert before.target["status"] == "succeeded"
          assert before.target["indexUid"] == services.index

          assert [
                   [job_id, "available", %{"schema" => "Elixir.MyApp.Post", "index" => index}, 0],
                   [_other_id, "available", %{"schema" => "Elixir.Other.Post"}, 0]
                 ] = before.jobs

          assert job_id == services.job_id
          assert index == services.index
          IO.puts("Service setup: #{services.service_ms} ms")

          mix = report!(DiagnosisConsumer.mix(consumer, services.runtime_env), 3)
          eval = report!(DiagnosisConsumer.eval(consumer, services.runtime_env), 0)
          assert_unread(mix)
          assert_unread(eval)
          assert Map.delete(mix, "observed_at") == Map.delete(eval, "observed_at")
          assert_fresh_vm(consumer, services.runtime_env)

          DiagnosisConsumer.with_node(consumer, services.runtime_env, fn node ->
            assert_runtime(node)
            assert_live(node, services.job_id)
            assert :ok = DiagnosisConsumer.assert_alive(node)
            assert_permissions(services, node)
          end)

          assert_missing_backend(consumer, services.denied_env)
          assert_missing_backend(consumer, services.hidden_env)
          assert_missing_backend(consumer, services.absent_env)
          assert before == DiagnosisServices.snapshot!(services)

          ~w(package scoped_witness mix fresh_eval live_rpc denied_backend hidden_backend database_grants write_denials unchanged)
        end)
      end)

    assert scenarios ++ ["cleanup"] == @scenarios
    File.write!(receipt, Enum.join(@scenarios, "\n") <> "\n", [:exclusive])
    IO.puts("Release acceptance: #{System.monotonic_time(:millisecond) - started} ms")
  end

  defp assert_failed_start_cleanup!(consumer) do
    launcher = Path.join(consumer.root, "failed-readiness")
    pid_file = Path.join(consumer.root, "started.pid")

    File.write!(launcher, """
    #!/bin/sh
    if [ "$1" = start ]; then
      echo $$ > "$TMPDIR/started.pid"
      exec sleep 30
    fi
    while [ ! -s "$TMPDIR/started.pid" ]; do sleep 0.1; done
    echo invalid-pid
    """)

    File.chmod!(launcher, 0o700)

    assert_raise RuntimeError, "invalid release PID", fn ->
      DiagnosisConsumer.with_node(%{consumer | release: launcher}, [], fn _ ->
        flunk("failed readiness reached the caller")
      end)
    end

    pid = pid_file |> File.read!() |> String.trim()
    assert {"", 1} = System.cmd("ps", ["-p", pid, "-o", "pid="])
  end

  defp assert_guide!(guide) do
    rpc = Scrypath.TestSupport.Guides.fence!(guide, "bin/my_app rpc", lang: "bash")
    assert String.trim(rpc) == "bin/my_app rpc 'MyApp.Incident.print()'"
  end

  defp assert_runtime(node) do
    expression = """
    config = Oban.config(Oban)
    true = config.prefix == "jobs" and config.engine == Oban.Engines.Basic
    true = config.queues == [] and config.plugins == [] and config.stager == false
    true = config.peer == {Oban.Peers.Isolated, [leader?: false]}
    true = config.notifier == {Oban.Notifiers.PG, []}
    {:problem, _} = MyApp.Incident.run()
    IO.puts("caller continued")
    """

    unless DiagnosisConsumer.probe(node, expression) == {0, "caller continued\n", ""},
      do: flunk("release caller did not continue cleanly")
  end

  defp assert_fresh_vm(consumer, env) do
    expression = """
    {:ok, _} = Application.ensure_all_started(:req)
    {:incomplete, _} = MyApp.Incident.run()
    false = Code.ensure_loaded?(Mix)
    false = Enum.any?(Application.started_applications(), fn {app, _, _} -> app in [:my_app, :oban] end)
    nil = Process.whereis(MyApp.Repo)
    IO.puts("fresh VM continued")
    """

    unless DiagnosisConsumer.eval_probe(consumer, env, expression) ==
             {0, "fresh VM continued\n", ""},
           do: flunk("fresh VM did not continue cleanly")
  end

  defp assert_permissions(services, node) do
    probes = DiagnosisServices.meili_probes!(services)
    assert probes.positive == 200
    assert probes.missing_action == 403
    assert probes.wrong_index == 404
    assert probes.unrelated == 404
    assert probes.document_write == 403
    assert probes.task_write == 403

    db = DiagnosisServices.db_probes!(services)
    assert db.flags == [[false, false, false, false, false, false]]
    assert DiagnosisServices.read_only?(db.privileges)
    assert db.memberships == [[0]]
    assert db.ownership == [[false, false]]
    assert db.sequence == [[false, false, false]]
    assert db.public_grants == [[0]]
    assert db.read == :ok
    assert [db.insert, db.update, db.delete, db.ddl] == List.duplicate(:insufficient_privilege, 4)
    assert DiagnosisServices.overgrant_detected!()

    for grant <- [:schema, :select] do
      DiagnosisServices.with_revoked_grant(services, grant, fn ->
        assert DiagnosisServices.db_read!(services) == :insufficient_privilege
        report = report!(DiagnosisConsumer.rpc(node), 0)
        assert report["outcome"] == "incomplete"
        assert report["sources"]["backend"]["visibility"] == "verified"
        assert report["sources"]["queue"]["state"] == "error"
        assert report["sources"]["queue"]["counts"] == nil
        assert codes(report) == ["inspect_queue"]
      end)

      assert_live(node, services.job_id)
    end

    # Revoking CONNECT prevents a fresh connection, not reads on an existing pool.
    DiagnosisServices.with_revoked_grant(services, :connect, fn ->
      assert DiagnosisServices.db_connect_probe!(services) == :connect_denied
    end)

    assert DiagnosisServices.db_read!(services) == :ok
    assert DiagnosisServices.db_connect_probe!(services) == :ok
    assert_live(node, services.job_id)
    assert :ok = DiagnosisConsumer.assert_alive(node)
  end

  defp report!({status, stdout, stderr}, expected_exit) do
    unless status == expected_exit and stderr == "" and
             byte_size(String.trim_trailing(stdout, "\n")) <= 32_768 do
      flunk("unexpected release exit or stream shape (exit #{status})")
    end

    report =
      case Jason.decode(stdout) do
        {:ok, report} -> report
        {:error, _} -> flunk("release did not return a single JSON document")
      end

    assert report["schema"] == "MyApp.Post"
    assert report["format"] == "0.1"
    assert report["mode"] == "oban"
    assert {:ok, _, 0} = DateTime.from_iso8601(report["observed_at"])
    report
  end

  defp assert_unread(report) do
    assert report["outcome"] == "incomplete"
    assert report["sources"]["backend"]["visibility"] == "verified"
    assert report["sources"]["queue"]["state"] == "unread"
    assert report["sources"]["queue"]["unavailable_reason"] == "no_running_instance"
    assert report["sources"]["queue"]["counts"] == nil
    assert report["references"] == []
    assert codes(report) == ["inspect_queue"]
  end

  defp assert_live(node, job_id) do
    report = report!(DiagnosisConsumer.rpc(node), 0)
    assert report["outcome"] == "problem"
    assert report["priority"] == "pending"
    assert report["sources"]["backend"]["visibility"] == "verified"
    assert report["sources"]["queue"]["state"] == "observed"

    assert report["sources"]["queue"]["counts"]["pending"] == %{
             "value" => 1,
             "lower_bound" => false
           }

    assert [%{"id" => id, "source" => "queue", "state" => "pending"}] = report["references"]
    assert id == to_string(job_id)
    assert codes(report) == ["inspect_pending"]
  end

  defp assert_missing_backend(consumer, env) do
    report = report!(DiagnosisConsumer.eval(consumer, env), 0)
    assert report["outcome"] == "incomplete"
    assert report["sources"]["backend"]["state"] == "error"
    assert report["sources"]["backend"]["counts"] == nil
    assert report["sources"]["backend"]["visibility"] == "unverified"
    assert report["sources"]["queue"]["state"] == "unread"
    assert codes(report) == ["inspect_backend", "inspect_queue"]
  end

  defp codes(report), do: Enum.map(report["checks"], & &1["code"])
end
