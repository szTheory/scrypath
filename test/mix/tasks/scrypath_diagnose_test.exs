defmodule Mix.Tasks.Scrypath.DiagnoseTest do
  use ExUnit.Case, async: false

  @root Path.expand("../../..", __DIR__)
  @private_markers ~w(DIAGNOSIS_BOOT_PRIVATE DIAGNOSIS_COMPILER_PRIVATE DIAGNOSIS_PRIVATE_SENTINEL PRIVATE_CREDENTIAL PRIVATE_PAYLOAD PRIVATE_BACKEND_TEXT PRIVATE_API_KEY PRIVATE_URI_USER PRIVATE_URI_PASSWORD PRIVATE_RESPONSE)

  test "guide diagnosis command selects the approved schema" do
    command =
      Scrypath.TestSupport.Guides.fence!("guides/operator-mix-tasks.md", "mix scrypath.diagnose",
        lang: "bash"
      )

    assert String.trim(command) == "MIX_QUIET=1 mix scrypath.diagnose MyApp.Post --json"

    assert_raise ExUnit.AssertionError, fn ->
      assert_guide_command(String.replace(command, "MyApp.Post", "MyApp.Other"))
    end

    assert_guide_command(command)
  end

  test "single document check rejects extra output" do
    assert_raise ExUnit.AssertionError, fn -> single_document!("{}\nextra\n") end
    assert single_document!("{}\n") == %{}
  end

  test "both stream checks reject a planted leak independently" do
    for channel <- [:stdout, :stderr] do
      assert_raise ExUnit.AssertionError, fn ->
        assert_private_output(channel, "PRIVATE_PAYLOAD")
      end
    end
  end

  @tag timeout: 120_000
  test "fresh host reports a backend failure and unread queue without starting workers" do
    tmp = Path.join(System.tmp_dir!(), "scrypath-diagnose-#{System.unique_integer([:positive])}")
    File.mkdir_p!(Path.join(tmp, "lib"))
    File.mkdir_p!(Path.join(tmp, "config"))
    on_exit(fn -> File.rm_rf!(tmp) end)

    File.write!(Path.join(tmp, "mix.exs"), """
    defmodule Host.MixProject do
      use Mix.Project
      def project, do: [app: :host, version: "0.1.0", elixir: "~> 1.17", deps: [{:scrypath, path: #{inspect(@root)}}]]
      def application, do: [mod: {Host.Application, []}]
    end
    """)

    File.cp!(Path.join(@root, "mix.lock"), Path.join(tmp, "mix.lock"))
    File.write!(Path.join(tmp, "config/config.exs"), "import Config\n")

    File.write!(Path.join(tmp, "config/runtime.exs"), """
    import Config
    if System.get_env("DIAGNOSIS_BOOT_FAIL"), do: raise("DIAGNOSIS_BOOT_PRIVATE")
    if System.get_env("DIAGNOSIS_NOISY"), do: IO.warn("DIAGNOSIS_PRIVATE_SENTINEL")
    mode = if System.get_env("DIAGNOSIS_MANUAL"), do: :manual, else: :oban
    url = System.get_env("DIAGNOSIS_HTTP_URL")
    config :scrypath, :defaults, backend: Scrypath.Meilisearch, sync_mode: mode, oban: Host.Oban, oban_queue: :search,
      meilisearch_url: url || "https://PRIVATE_URI_USER:PRIVATE_URI_PASSWORD@example.test",
      meilisearch_api_key: "PRIVATE_API_KEY", meilisearch_client: if(url, do: nil, else: Host.Client)
    """)

    guide = "guides/operator-mix-tasks.md"
    schema = Scrypath.TestSupport.Guides.fence!(guide, "defmodule MyApp.Post")
    wrapper = Scrypath.TestSupport.Guides.fence!(guide, "defmodule MyApp.Incident")

    assert String.trim(wrapper) ==
             """
             defmodule MyApp.Incident do
               def run, do: Scrypath.diagnose(MyApp.Post)

               def print do
                 {_outcome, json} = run()
                 IO.puts(json)
                 :ok
               end
             end
             """
             |> String.trim()

    guide_command =
      Scrypath.TestSupport.Guides.fence!(guide, "mix scrypath.diagnose", lang: "bash")
      |> String.trim()

    assert guide_command == "MIX_QUIET=1 mix scrypath.diagnose MyApp.Post --json"

    assert Scrypath.TestSupport.Guides.fence!(guide, "bin/my_app eval", lang: "bash")
           |> String.trim() ==
             "bin/my_app eval '{:ok, _} = Application.ensure_all_started(:req); MyApp.Incident.print()'"

    assert Scrypath.TestSupport.Guides.fence!(guide, "bin/my_app rpc", lang: "bash")
           |> String.trim() == "bin/my_app rpc 'MyApp.Incident.print()'"

    File.write!(Path.join(tmp, "lib/incident.ex"), schema <> "\n" <> wrapper)

    File.write!(Path.join(tmp, "lib/host.ex"), """
    IO.warn("DIAGNOSIS_COMPILER_PRIVATE")
    defmodule Host.Application do
      use Application
      def start(_, _), do: raise("HOST MUST NOT START")
    end
    defmodule Host.Client do
      def tasks(filters, _) do
        File.write!(System.fetch_env!("DIAGNOSIS_READS"), "read\\n", [:append])
        state = System.get_env("DIAGNOSIS_STATE", "failed")
        tasks = if filters[:statuses] == state, do: [%{"uid" => 9, "status" => state, "type" => "documentDeletion", "indexUid" => "scrypath_post", "details" => %{"payload" => "PRIVATE_PAYLOAD"}, "error" => %{"message" => "PRIVATE_BACKEND_TEXT"}}], else: []
        {:ok, %{results: tasks, next: nil}}
      end
    end
    """)

    env = [
      {"MIX_ENV", "test"},
      {"MIX_BUILD_PATH", Path.join(tmp, "build")},
      {"MIX_DEPS_PATH", Path.join(@root, "deps")},
      {"DIAGNOSIS_READS", Path.join(tmp, "reads")}
    ]

    {_, 0} = System.cmd("mix", ["deps.compile"], cd: tmp, env: env, stderr_to_stdout: true)

    stderr = Path.join(tmp, "stderr")
    # Mix can print dependency build messages before it loads the task.
    env = [{"MIX_QUIET", "1"} | env]
    {out, status} = command("sh", ["-c", guide_command], tmp, env, stderr)

    assert status == 2, out
    report = single_document!(out)
    assert {:ok, _, 0} = DateTime.from_iso8601(report["observed_at"])
    assert report["outcome"] == "problem"
    assert report["sources"]["queue"]["state"] == "unread"
    assert Enum.map(report["checks"], & &1["code"]) == ["inspect_failed", "inspect_queue"]
    assert File.read!(stderr) == ""

    comparisons =
      for {state, expected_status, expected_outcome} <- [
            {"succeeded", 0, "clear"},
            {"empty", 3, "incomplete"}
          ] do
        {output, status} =
          command(
            "mix",
            ["scrypath.diagnose", "MyApp.Post", "--json"],
            tmp,
            [{"DIAGNOSIS_MANUAL", "1"}, {"DIAGNOSIS_STATE", state} | env],
            stderr
          )

        assert status == expected_status
        assert Jason.decode!(output)["outcome"] == expected_outcome
        assert File.read!(stderr) == ""
        {state, Jason.decode!(output)}
      end

    reads_before_invalid = File.read!(Path.join(tmp, "reads"))

    for args <- [
          [],
          ["--json"],
          ["MyApp.Post"],
          ["MyApp.Post", "--json", "--json"],
          ["MyApp.Post", "--json", "PRIVATE_CREDENTIAL"],
          [String.duplicate("A", 256), "--json"],
          ["Host.DoesNotExistPrivate", "--json"],
          ["Host.Client", "--json"]
        ] do
      {output, status} = command("mix", ["scrypath.diagnose" | args], tmp, env, stderr)
      assert status == 1

      assert String.trim(output) ==
               ~s({"format":"0.1","outcome":"error","error":"report_unavailable"})

      assert File.read!(stderr) == "scrypath.diagnose: report unavailable\n"
    end

    assert File.read!(Path.join(tmp, "reads")) == reads_before_invalid

    {failed_output, failed_status} =
      command(
        "mix",
        ["scrypath.diagnose", "MyApp.Post", "--json"],
        tmp,
        [{"DIAGNOSIS_BOOT_FAIL", "1"} | env],
        stderr
      )

    assert failed_status == 1

    assert String.trim(failed_output) ==
             ~s({"format":"0.1","outcome":"error","error":"report_unavailable"})

    assert File.read!(stderr) == "scrypath.diagnose: report unavailable\n"
    assert File.read!(Path.join(tmp, "reads")) == reads_before_invalid

    {:ok, listener} =
      :gen_tcp.listen(0, [:binary, active: false, reuseaddr: true, ip: {127, 0, 0, 1}])

    {:ok, port} = :inet.port(listener)
    responder = Task.async(fn -> serve_tasks(listener, 4) end)

    {http_out, http_status} =
      command(
        "mix",
        ["scrypath.diagnose", "MyApp.Post", "--json"],
        tmp,
        [{"DIAGNOSIS_MANUAL", "1"}, {"DIAGNOSIS_HTTP_URL", "http://127.0.0.1:#{port}"} | env],
        stderr
      )

    assert http_status == 3, File.read!(stderr)
    assert Jason.decode!(http_out)["outcome"] == "incomplete"
    assert Task.await(responder, 5_000) == :ok
    :ok = :gen_tcp.close(listener)

    {noisy_out, noisy_status} =
      command(
        "mix",
        ["scrypath.diagnose", "MyApp.Post", "--json"],
        tmp,
        [{"DIAGNOSIS_NOISY", "1"} | env],
        stderr
      )

    assert noisy_status == 2
    assert Jason.decode!(noisy_out)["outcome"] == "problem"
    refute File.read!(stderr) =~ "DIAGNOSIS_PRIVATE_SENTINEL"

    script = Path.join(tmp, "caller.exs")

    File.write!(script, """
    for path <- :code.get_path(), String.ends_with?(List.to_string(path), "/mix/ebin"), do: :code.del_path(path)
    false = Code.ensure_loaded?(Mix)
    :ok = Application.load(:scrypath)
    Application.put_all_env(Config.Reader.read!("config/runtime.exs"))
    {outcome, json} = MyApp.Incident.run()
    true = Atom.to_string(outcome) == Jason.decode!(json)["outcome"]
    IO.puts(json)
    :ok = MyApp.Incident.print()
    {:error, error} = Scrypath.diagnose(Host.Client)
    IO.puts(error)
    IO.puts("CALLER_CONTINUED")
    false = Enum.any?(Application.started_applications(), fn {app, _, _} -> app in [:host, :oban] end)
    nil = Process.whereis(Host.Repo)
    nil = Process.whereis(Host.Oban)
    """)

    paths = Path.wildcard(Path.join(tmp, "build/lib/*/ebin"))
    args = Enum.flat_map(paths, &["-pa", &1]) ++ [script]

    for {expected, extra_env} <- [
          {report, []}
          | Enum.map(comparisons, fn {state, expected} ->
              {expected, [{"DIAGNOSIS_MANUAL", "1"}, {"DIAGNOSIS_STATE", state}]}
            end)
        ] do
      {caller_out, caller_status} =
        command(
          "elixir",
          args,
          tmp,
          [{"DIAGNOSIS_TIME", expected["observed_at"]} | extra_env ++ env],
          stderr
        )

      assert caller_status == 0, File.read!(stderr)

      assert [caller_json, printed_json, error, "CALLER_CONTINUED"] =
               String.split(String.trim(caller_out), "\n")

      assert error == String.trim(failed_output)

      for json <- [caller_json, printed_json] do
        actual = Jason.decode!(json)
        assert {:ok, _, 0} = DateTime.from_iso8601(actual["observed_at"])
        assert Map.delete(actual, "observed_at") == Map.delete(expected, "observed_at")
      end

      assert File.read!(stderr) == ""
    end

    assert length(String.split(File.read!(Path.join(tmp, "reads")), "\n", trim: true)) == 40
  end

  defp assert_guide_command(command) do
    assert String.trim(command) == "MIX_QUIET=1 mix scrypath.diagnose MyApp.Post --json"
  end

  defp single_document!(output) do
    assert [document] = String.split(output, "\n", trim: true)
    Jason.decode!(document)
  end

  defp command(command, args, cd, env, stderr) do
    script = """
    "$@" 2>"$DIAG_STDERR" & child=$!
    (sleep 30 & sleeper=$!; trap 'kill "$sleeper" 2>/dev/null' TERM; wait "$sleeper" && kill -TERM "$child" 2>/dev/null) & watchdog=$!
    wait "$child"; status=$?
    kill "$watchdog" 2>/dev/null; wait "$watchdog" 2>/dev/null
    exit "$status"
    """

    {output, status} =
      System.cmd(
        "sh",
        [
          "-c",
          script,
          "--",
          command | args
        ],
        cd: cd,
        env: [{"DIAG_STDERR", stderr} | env]
      )

    assert_private_output(:stdout, output)
    assert_private_output(:stderr, File.read!(stderr))
    {output, status}
  end

  defp assert_private_output(channel, stream) do
    for marker <- @private_markers do
      refute String.contains?(stream, marker), "private sentinel found on #{channel}"
    end
  end

  defp serve_tasks(_listener, 0), do: :ok

  defp serve_tasks(listener, remaining) do
    {:ok, socket} = :gen_tcp.accept(listener, 10_000)
    {:ok, request} = :gen_tcp.recv(socket, 0, 5_000)
    true = String.starts_with?(request, "GET /tasks?")
    true = String.contains?(String.downcase(request), "authorization: bearer private_api_key")
    body = ~s({"results":[],"message":"PRIVATE_RESPONSE"})

    :ok =
      :gen_tcp.send(
        socket,
        "HTTP/1.1 200 OK\r\ncontent-type: application/json\r\ncontent-length: #{byte_size(body)}\r\nconnection: close\r\n\r\n#{body}"
      )

    :gen_tcp.close(socket)
    serve_tasks(listener, remaining - 1)
  end
end
