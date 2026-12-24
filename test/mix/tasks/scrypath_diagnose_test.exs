defmodule Mix.Tasks.Scrypath.DiagnoseTest do
  use ExUnit.Case, async: false

  @root Path.expand("../../..", __DIR__)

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
    if System.get_env("DIAGNOSIS_NOISY"), do: IO.warn("DIAGNOSIS_PRIVATE_SENTINEL")
    mode = if System.get_env("DIAGNOSIS_MANUAL"), do: :manual, else: :oban
    config :scrypath, :defaults, backend: Scrypath.Meilisearch, sync_mode: mode, oban: Host.Oban, oban_queue: :search,
      meilisearch_client: Host.Client
    """)

    File.write!(Path.join(tmp, "lib/host.ex"), """
    defmodule Host.Application do
      use Application
      def start(_, _), do: raise("HOST MUST NOT START")
    end
    defmodule Host.Post do
      use Ecto.Schema
      use Scrypath, fields: [:title]
      embedded_schema do
        field :title, :string
      end
    end
    defmodule Host.Client do
      def tasks(filters, _) do
        File.write!(System.fetch_env!("DIAGNOSIS_READS"), "read\\n", [:append])
        state = System.get_env("DIAGNOSIS_STATE", "failed")
        tasks = if filters[:statuses] == state, do: [%{"uid" => 9, "status" => state, "type" => "documentDeletion", "indexUid" => "scrypath_post"}], else: []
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

    {compile, 0} =
      System.cmd("mix", ["compile", "--no-deps-check"], cd: tmp, env: env, stderr_to_stdout: true)

    assert is_binary(compile)

    stderr = Path.join(tmp, "stderr")
    {out, status} = command("mix", ["scrypath.diagnose", "Host.Post", "--json"], tmp, env, stderr)

    assert status == 2, out
    report = Jason.decode!(out)
    assert report["outcome"] == "problem"
    assert report["sources"]["queue"]["state"] == "unread"
    assert Enum.map(report["checks"], & &1["code"]) == ["inspect_failed", "inspect_queue"]
    assert File.read!(stderr) == ""

    for {state, expected_status, expected_outcome} <- [
          {"succeeded", 0, "clear"},
          {"empty", 3, "incomplete"}
        ] do
      {output, status} =
        command(
          "mix",
          ["scrypath.diagnose", "Host.Post", "--json"],
          tmp,
          [{"DIAGNOSIS_MANUAL", "1"}, {"DIAGNOSIS_STATE", state} | env],
          stderr
        )

      assert status == expected_status
      assert Jason.decode!(output)["outcome"] == expected_outcome
      assert File.read!(stderr) == ""
    end

    reads_before_invalid = File.read!(Path.join(tmp, "reads"))

    for args <- [
          [],
          ["--json"],
          ["Host.Post"],
          ["Host.Post", "--json", "--json"],
          ["Host.Post", "--json", "PRIVATE_CREDENTIAL"],
          [String.duplicate("A", 256), "--json"],
          ["Host.DoesNotExistPrivate", "--json"],
          ["Host.Client", "--json"]
        ] do
      {output, status} = command("mix", ["scrypath.diagnose" | args], tmp, env, stderr)
      assert status == 1

      assert String.trim(output) ==
               ~s({"format":"0.1","outcome":"error","error":"report_unavailable"})

      refute File.read!(stderr) =~ "PRIVATE_CREDENTIAL"
    end

    assert File.read!(Path.join(tmp, "reads")) == reads_before_invalid

    {noisy_out, noisy_status} =
      command(
        "mix",
        ["scrypath.diagnose", "Host.Post", "--json"],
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
    {:ok, timestamp, 0} = DateTime.from_iso8601(#{inspect(report["observed_at"])})
    {:problem, json} = Scrypath.diagnose(Host.Post, observed_at: timestamp)
    IO.puts(json)
    IO.puts("CALLER_CONTINUED")
    false = Enum.any?(Application.started_applications(), fn {app, _, _} -> app in [:host, :oban] end)
    """)

    paths = Path.wildcard(Path.join(tmp, "build/lib/*/ebin"))
    args = Enum.flat_map(paths, &["-pa", &1]) ++ [script]
    {caller_out, caller_status} = command("elixir", args, tmp, env, stderr)
    assert caller_status == 0, File.read!(stderr)
    assert [caller_json, "CALLER_CONTINUED"] = String.split(String.trim(caller_out), "\n")
    assert Jason.decode!(caller_json) == report
    assert File.read!(stderr) == ""
    assert length(String.split(File.read!(Path.join(tmp, "reads")), "\n", trim: true)) == 20
  end

  defp command(command, args, cd, env, stderr) do
    System.cmd("sh", ["-c", "exec \"$@\" 2>\"$DIAG_STDERR\"", "--", command | args],
      cd: cd,
      env: [{"DIAG_STDERR", stderr} | env]
    )
  end
end
