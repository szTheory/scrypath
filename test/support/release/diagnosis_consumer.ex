defmodule Scrypath.Release.DiagnosisConsumer do
  @moduledoc false
  @compile {:no_warn_undefined, Scrypath.Release.PackageContract}

  alias Scrypath.Release.PackageContract
  alias Scrypath.TestSupport.Guides

  @timeout 180
  @python ~S'''
  import os, signal, subprocess, sys
  out, err, timeout, *cmd = sys.argv[1:]
  with open(out, 'wb') as stdout, open(err, 'wb') as stderr:
      proc = subprocess.Popen(cmd, stdout=stdout, stderr=stderr, start_new_session=True)
      try:
          code = proc.wait(timeout=int(timeout))
      except subprocess.TimeoutExpired:
          os.killpg(proc.pid, signal.SIGKILL)
          proc.wait()
          code = 124
  sys.exit(code if code >= 0 else 128-code)
  '''

  def with_consumer(fun) when is_function(fun, 1) do
    root =
      Path.join(System.tmp_dir!(), "diagnosis-consumer-#{System.unique_integer([:positive])}")

    File.mkdir!(root)
    File.chmod!(root, 0o700)

    try do
      fun.(build!(root))
    after
      File.rm_rf!(root)
    end
  end

  def mix(consumer, env), do: invoke(consumer, "mix", consumer.mix_args, env)
  def eval(consumer, env), do: invoke(consumer, consumer.release, consumer.eval_args, env)

  def eval_probe(consumer, env, expression) when is_binary(expression),
    do: invoke(consumer, consumer.release, ["eval", expression], env)

  def rpc(node),
    do: invoke(node.consumer, node.consumer.release, node.consumer.rpc_args, node.env)

  def assert_alive(node) do
    case invoke(
           node.consumer,
           node.consumer.release,
           ["rpc", "IO.puts(\"DIAGNOSIS_NODE_ALIVE\")"],
           node.env
         ) do
      {0, output, _} ->
        if String.trim(output) != "DIAGNOSIS_NODE_ALIVE",
          do: raise("unexpected node liveness output")

        :ok

      _ ->
        raise "release node is not responding"
    end
  end

  def with_node(consumer, env, fun) when is_function(fun, 1) do
    unique = Base.encode16(:crypto.strong_rand_bytes(8), case: :lower)
    cookie = Base.url_encode64(:crypto.strong_rand_bytes(32), padding: false)

    node_env = [
      {"RELEASE_DISTRIBUTION", "name"},
      {"RELEASE_NODE", "diagnosis_#{unique}@127.0.0.1"},
      {"RELEASE_COOKIE", cookie} | env
    ]

    node = %{consumer: consumer, env: node_env}
    port = supervise_node(consumer, node_env)

    try do
      assert_ready!(node, port)
      result = fun.(node)
      success!(invoke(consumer, consumer.release, ["stop"], node_env), "stop release node")
      await_exit!(port)
      result
    after
      cleanup_node!(port)
    end
  end

  defp cleanup_node!(port) do
    if Port.info(port) do
      Port.command(port, "stop")

      receive do
        {^port, {:exit_status, status}} when status in [0, 247] -> :ok
        {^port, {:exit_status, _}} -> raise "release supervisor failed during cleanup"
      after
        10_000 ->
          Port.close(port)
          raise "could not verify release cleanup"
      end
    end
  end

  # The supervisor owns the foreground release from launch through wait(). If the
  # caller dies or stops waiting, EOF on its pipe forces cleanup of this group.
  @supervisor ~S'''
  import os, select, signal, subprocess, sys
  with open(sys.argv[1], 'wb') as log:
      proc = subprocess.Popen(sys.argv[2:], stdin=subprocess.DEVNULL, stdout=log,
                              stderr=log, start_new_session=True)
      try:
          print(proc.pid, flush=True)
          while proc.poll() is None:
              if select.select([sys.stdin], [], [], 0.1)[0]:
                  break
      finally:
          if proc.poll() is None:
              os.killpg(proc.pid, signal.SIGKILL)
          proc.wait()
  sys.exit(proc.returncode)
  '''

  defp supervise_node(consumer, env) do
    log = Path.join(consumer.root, "node.log")

    vars =
      for {key, value} <- child_env(env ++ consumer.env) do
        {String.to_charlist(key), if(value, do: String.to_charlist(value), else: false)}
      end

    Port.open({:spawn_executable, System.find_executable("python3")}, [
      :binary,
      :exit_status,
      {:line, 128},
      {:cd, consumer.app},
      {:env, vars},
      {:args, ["-c", @supervisor, log, consumer.release, "start"]}
    ])
  end

  defp assert_ready!(node, port) do
    receive do
      {^port, {:data, {:eol, pid}}} ->
        unless wait_node!(node, 40) == pid, do: raise("unexpected release process")

      {^port, {:exit_status, _}} ->
        raise "release failed to start"
    after
      5_000 -> raise "release supervisor did not start"
    end

    ready =
      "conf = Oban.config(Oban); {:ok, _} = Ecto.Adapters.SQL.query(MyApp.Repo, \"SELECT 1\"); true = conf.engine == Oban.Engines.Basic and conf.prefix == \"jobs\" and conf.queues == [] and conf.stager == false; IO.puts(\"DIAGNOSIS_NODE_READY\")"

    case probe(node, ready) do
      {0, output, _} ->
        unless String.trim(output) == "DIAGNOSIS_NODE_READY",
          do: raise("unexpected node readiness output")

      _ ->
        raise "release database or Oban instance is not ready"
    end
  end

  defp await_exit!(port) do
    receive do
      {^port, {:exit_status, 0}} -> :ok
      {^port, {:exit_status, _}} -> raise "release exited abnormally"
    after
      10_000 -> raise "release node survived teardown"
    end
  end

  def probe(node, expression) when is_binary(expression),
    do: invoke(node.consumer, node.consumer.release, ["rpc", expression], node.env)

  defp wait_node!(_node, 0), do: raise("release node did not become ready")

  defp wait_node!(node, attempts) do
    case probe(node, "IO.puts(System.pid())") do
      {0, output, ""} ->
        pid = String.trim(output)
        if Regex.match?(~r/\A[1-9][0-9]*\z/, pid), do: pid, else: raise("invalid release PID")

      _ ->
        Process.sleep(250)
        wait_node!(node, attempts - 1)
    end
  end

  defp build!(root) do
    repo = File.cwd!()
    artifact = Path.join(root, "artifact")
    build_env = base_env(root)

    command!(
      root,
      repo,
      "mix",
      ["hex.build", "--unpack", "--output", artifact],
      build_env,
      "build archive"
    )

    unless PackageContract.check(artifact) == :ok,
      do: raise("packaged artifact violates package contract")

    {guide, schema, wrapper, eval_args, rpc_args} = guide_examples!(repo, artifact)
    tag = "v#{Scrypath.MixProject.project()[:version]}"

    for args <- [
          ["init", "-q"],
          ["config", "user.email", "fixture@example.invalid"],
          ["config", "user.name", "Fixture"],
          ["add", "."],
          ["commit", "-qm", "packaged artifact"],
          ["tag", tag]
        ] do
      command!(root, artifact, "git", args, build_env, "prepare artifact")
    end

    sha =
      command!(root, artifact, "git", ["rev-parse", "HEAD"], build_env, "read artifact revision")
      |> String.trim()

    app = Path.join(root, "my_app")
    File.mkdir_p!(Path.join(app, "lib"))
    File.mkdir_p!(Path.join(app, "config"))
    File.write!(Path.join(app, "mix.exs"), mix_project(artifact, tag))
    File.write!(Path.join(app, "lib/guide.ex"), schema <> "\n" <> wrapper)
    File.write!(Path.join(app, "lib/application.ex"), application())
    File.write!(Path.join(app, "config/runtime.exs"), runtime_config())
    File.cp!(Path.join(repo, "mix.lock"), Path.join(app, "mix.lock"))

    env = [
      {"MIX_ENV", "prod"},
      {"MIX_BUILD_PATH", Path.join(root, "build")},
      {"MIX_DEPS_PATH", Path.join(root, "deps")},
      {"MIX_HOME", Path.join(root, "mix_home")},
      {"HEX_HOME", Path.join(root, "hex_home")} | build_env
    ]

    File.mkdir_p!(Path.join(root, "mix_home"))

    File.cp_r!(
      Path.join(System.user_home!(), ".mix/archives"),
      Path.join(root, "mix_home/archives")
    )

    File.mkdir_p!(Path.join(root, "hex_home"))

    for name <- ["packages", "cache.bin", "cache.ets"] do
      source = Path.join(System.user_home!(), ".hex/#{name}")
      if File.exists?(source), do: File.cp_r!(source, Path.join(root, "hex_home/#{name}"))
    end

    command!(root, app, "mix", ["deps.get"], env, "resolve locked dependencies")
    verify_lock!(repo, app, artifact, tag, sha)
    command!(root, app, "mix", ["compile"], env, "compile consumer")
    command!(root, app, "mix", ["release"], env, "build release")
    installed = Path.join(root, "deps/scrypath")

    installed_sha =
      command!(root, installed, "git", ["rev-parse", "HEAD"], env, "check installed revision")
      |> String.trim()

    unless installed_sha == sha, do: raise("compiled dependency revision differs from artifact")

    unless File.read!(Path.join(installed, "guides/operator-mix-tasks.md")) == guide,
      do: raise("installed guide differs from packaged guide")

    unless File.exists?(Path.join(root, "build/lib/scrypath/ebin/Elixir.Scrypath.beam")),
      do: raise("packaged dependency was not compiled")

    %{
      root: root,
      app: app,
      artifact: artifact,
      sha: sha,
      tag: tag,
      guide: guide,
      env: env,
      mix_args: ["scrypath.diagnose", "MyApp.Post", "--json"],
      eval_args: eval_args,
      rpc_args: rpc_args,
      release: Path.join(root, "build/rel/my_app/bin/my_app")
    }
  end

  defp guide_examples!(repo, artifact) do
    path = "guides/operator-mix-tasks.md"
    guide = File.read!(Path.join(artifact, path))

    unless guide == File.read!(Path.join(repo, path)),
      do: raise("packaged guide differs from source")

    schema = Guides.fence!(guide, "defmodule MyApp.Post do")
    wrapper = Guides.fence!(guide, "defmodule MyApp.Incident do")
    mix_line = Guides.fence!(guide, "mix scrypath.diagnose", lang: "bash") |> String.trim()

    unless mix_line == "MIX_QUIET=1 mix scrypath.diagnose MyApp.Post --json",
      do: raise("unexpected Mix fence")

    eval_line = guide |> Guides.fence!("bin/my_app eval", lang: "bash") |> String.trim()
    rpc_line = guide |> Guides.fence!("bin/my_app rpc", lang: "bash") |> String.trim()
    {guide, schema, wrapper, release_args!(eval_line, "eval"), release_args!(rpc_line, "rpc")}
  end

  defp release_args!(line, command) do
    case Regex.run(~r/\Abin\/my_app (eval|rpc) '([^'\n]+)'\z/, line) do
      [_, ^command, expression] -> [command, expression]
      _ -> raise "unexpected release fence"
    end
  end

  defp verify_lock!(repo, app, artifact, tag, sha) do
    host = read_lock!(Path.join(repo, "mix.lock"))
    child = read_lock!(Path.join(app, "mix.lock"))

    case Map.fetch!(child, :scrypath) do
      {:git, url, ^sha, options} ->
        unless url == "file://#{artifact}" and options[:tag] == tag,
          do: raise("artifact lock mismatch")

      _ ->
        raise "artifact lock mismatch"
    end

    Enum.each(Map.delete(child, :scrypath), fn {name, value} ->
      unless Map.get(host, name) == value,
        do: raise("consumer dependency differs from host lock: #{name}")
    end)
  end

  defp read_lock!(path) do
    quoted = path |> File.read!() |> Code.string_to_quoted!(emit_warnings: false)
    {lock, _} = Code.eval_quoted(quoted)
    lock
  end

  defp base_env(root) do
    vars =
      for key <- ~w(PATH ASDF_DIR ASDF_DATA_DIR ASDF_ELIXIR_VERSION ASDF_ERLANG_VERSION HOME),
          value = System.get_env(key),
          value != nil,
          do: {key, value}

    vars ++ [{"TMPDIR", root}, {"ERL_FLAGS", "+S 2:2"}]
  end

  defp invoke(consumer, executable, args, env),
    do:
      command(
        consumer.root,
        consumer.app,
        executable,
        args,
        [{"MIX_QUIET", "1"} | env] ++ consumer.env
      )

  defp command!(root, dir, executable, args, env, description),
    do: success!(command(root, dir, executable, args, env), description)

  defp success!({0, stdout, _stderr}, _description), do: stdout

  defp success!({status, _stdout, _stderr}, description),
    do: raise("#{description} failed (exit #{status}); output withheld")

  defp child_env(vars) do
    cleared = Enum.map(System.get_env(), fn {key, _} -> {key, nil} end)
    vars ++ Enum.reject(cleared, fn {key, _} -> List.keymember?(vars, key, 0) end)
  end

  defp command(root, dir, executable, args, env) do
    id = System.unique_integer([:positive])
    out = Path.join(root, "stdout-#{id}")
    err = Path.join(root, "stderr-#{id}")
    vars = Enum.uniq_by(env, &elem(&1, 0))

    try do
      {_, status} =
        System.cmd(
          System.find_executable("python3"),
          ["-c", @python, out, err, Integer.to_string(@timeout), executable | args],
          cd: dir,
          env: child_env(vars)
        )

      stdout = File.read!(out)
      stderr = File.read!(err)

      for {name, value} <- vars,
          name in ["SCRYPATH_MEILISEARCH_API_KEY", "DATABASE_URL", "RELEASE_COOKIE"] do
        markers =
          if name == "DATABASE_URL" do
            userinfo = URI.parse(value).userinfo
            [value, userinfo, String.split(userinfo, ":", parts: 2) |> List.last()]
          else
            [value]
          end

        if Enum.any?(markers, &(String.contains?(stdout, &1) or String.contains?(stderr, &1))) do
          raise "release emitted a private runtime value"
        end
      end

      {status, stdout, stderr}
    after
      File.rm(out)
      File.rm(err)
    end
  end

  defp mix_project(artifact, tag),
    do: """
    defmodule MyApp.MixProject do
      use Mix.Project
      def project, do: [app: :my_app, version: "0.1.0", elixir: "~> 1.17", deps: deps()]
      def application, do: [extra_applications: [:logger], mod: {MyApp.Application, []}]
      defp deps, do: [{:scrypath, git: #{inspect("file://#{artifact}")}, tag: #{inspect(tag)}}, {:oban, "~> 2.21"}, {:postgrex, "~> 0.22"}]
    end
    """

  defp application,
    do: """
    defmodule MyApp.Repo do
      use Ecto.Repo, otp_app: :my_app, adapter: Ecto.Adapters.Postgres
    end
    defmodule MyApp.Application do
      use Application
      def start(_type, _args) do
        children = [MyApp.Repo, {Oban, repo: MyApp.Repo, prefix: "jobs", queues: false, plugins: false, stager: false, peer: false, notifier: Oban.Notifiers.PG}]
        Supervisor.start_link(children, strategy: :one_for_one, name: MyApp.Supervisor)
      end
    end
    """

  defp runtime_config,
    do: """
    import Config
    config :my_app, MyApp.Repo, url: System.fetch_env!("DATABASE_URL"), pool_size: 2
    config :scrypath, :defaults,
      backend: Scrypath.Meilisearch,
      meilisearch_url: System.fetch_env!("SCRYPATH_MEILISEARCH_URL"),
      meilisearch_api_key: System.fetch_env!("SCRYPATH_MEILISEARCH_API_KEY"),
      req_options: [retry: false],
      sync_mode: :oban,
      oban: Oban,
      oban_queue: :default
    """
end
