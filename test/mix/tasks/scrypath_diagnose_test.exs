defmodule Mix.Tasks.Scrypath.DiagnoseTest do
  use ExUnit.Case, async: false

  @root Path.expand("../../..", __DIR__)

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
    config :scrypath, :defaults, sync_mode: :oban, oban: Host.Oban, oban_queue: :search,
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
        tasks = if filters[:statuses] == "failed", do: [%{"uid" => 9, "status" => "failed", "type" => "documentDeletion", "indexUid" => "host_post"}], else: []
        {:ok, %{results: tasks, next: nil}}
      end
    end
    """)
    env = [{"MIX_ENV", "test"}, {"MIX_BUILD_PATH", Path.join(tmp, "build")},
           {"MIX_DEPS_PATH", Path.join(@root, "deps")}, {"DIAGNOSIS_READS", Path.join(tmp, "reads")}]
    {_, 0} = System.cmd("mix", ["deps.compile"], cd: tmp, env: env, stderr_to_stdout: true)
    {compile, 0} = System.cmd("mix", ["compile", "--no-deps-check"], cd: tmp, env: env, stderr_to_stdout: true)
    assert is_binary(compile)
    {out, status} = System.cmd("mix", ["scrypath.diagnose", "Host.Post", "--json"], cd: tmp, env: env, stderr_to_stdout: true)
    assert status == 2
    report = Jason.decode!(out)
    assert report["outcome"] == "problem"
    assert report["sources"]["queue"]["state"] == "unread"
    assert Enum.map(report["checks"], & &1["code"]) == ["inspect_failed", "inspect_queue"]
    assert File.read!(Path.join(tmp, "reads")) != ""
  end
end
