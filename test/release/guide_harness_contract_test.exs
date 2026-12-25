defmodule Scrypath.Release.GuideHarnessContractTest do
  # Deliberately untagged, so the core lane runs it. It needs no server: it reads the source of
  # test/scrypath/guide_path_live_test.exs and checks the closed list at the top of that file.
  #
  # The live test may do only these things around the golden path's fences: rename `MyApp`,
  # define the repo and the `posts` table, set the two environment variables, and add an
  # `index_prefix`. An injected key, URL, function, option or changeset would hide a defect in the
  # guide, so each check below fails when the harness gains one.
  #
  # What is checked, on the parsed source of the harness helpers:
  #   * the only code fed to `Code.eval_string`, `Guides.compile!` and the config reader is a
  #     fence, passed through `Guides.rename` and nothing else;
  #   * each helper calls only the functions it needs today, so a new `String.replace`, `Keyword`
  #     merge or `File.read!` there fails;
  #   * the string literals of the config and repo helpers are exactly the allowed ones;
  #   * `Guides.rename` changes `MyApp` and nothing else in the config, settings, publish and
  #     search fences.
  #
  # The planted cases edit the source text in memory; no shipped file is changed.
  use ExUnit.Case, async: true

  alias Scrypath.TestSupport.Guides

  @live "test/scrypath/guide_path_live_test.exs"
  @golden "guides/golden-path.md"

  # The helpers that run or prepare the guide's code, and the remote calls each may make.
  @allowed_calls %{
    boot!: ~w(Guides.compile! Guides.fence! Keyword.get MeilisearchIntegration.delete_indexes
              MeilisearchIntegration.unique_prefix Module.concat),
    run_step: ~w(Code.eval_string Exception.message Guides.fence! Guides.fences Guides.rename),
    search_step:
      ~w(Code.eval_string Enum.map Exception.message Guides.fence! Guides.rename Keyword.fetch!),
    start_repo!:
      ~w(Code.compile_string File.rm Module.concat Path.join SQL.query! System.tmp_dir!),
    load_config!: ~w(Application.put_all_env Config.Reader.eval! Guides.fence! Guides.rename
         MeilisearchIntegration.meilisearch_url!),
    with_system_env: ~w(Enum.each Map.new System.delete_env System.get_env System.put_env),
    publish_seeds: ~w(Enum.reduce_while Exception.message),
    insert_seeds!: ~w(Enum.map),
    run_guide: []
  }

  # Every place the guide's text reaches code, rendered.
  @allowed_sites [
    ~S|Guides.compile!(Guides.fence!(guide, @schema_needle), namespace)|,
    ~S|Guides.compile!(Guides.fence!(guide, @context_needle), namespace)|,
    ~S{guide |> Guides.fence!("config :scrypath") |> Guides.rename(namespace)},
    ~S{guide |> Guides.fence!(needle) |> Guides.rename(app.namespace) |> Code.eval_string()},
    ~S{guide |> Guides.fence!(@search_needle) |> Guides.rename(app.namespace) |> Code.eval_string()},
    ~S{source |> with_system_env(variables, &Config.Reader.eval!("golden-path-config.exs", &1, env: :dev))}
  ]

  @config_literals ["SCRYPATH_MEILISEARCH_URL", "SCRYPATH_MEILISEARCH_API_KEY"] |> Enum.sort()
  @config_path [:scrypath, :defaults, :index_prefix]

  @repo_literals [
    "defmodule ",
    ".Repo do\n  use Ecto.Repo, otp_app: :scrypath, adapter: Ecto.Adapters.SQLite3\nend\n",
    "Repo",
    "scrypath-",
    ".db",
    "CREATE TABLE posts (\n  id INTEGER PRIMARY KEY,\n  title TEXT,\n  body TEXT,\n  status TEXT,\n  inserted_at TEXT,\n  updated_at TEXT\n)\n"
  ]

  describe "the live test's harness" do
    test "the closed list holds on the real source" do
      assert harness_problems(File.read!(@live)) == []
    end

    test "the guide text reaches code only through the allowed call sites" do
      assert site_problems(File.read!(@live)) == []
    end

    test "rename changes MyApp and nothing else in the fences the run uses" do
      guide = File.read!(@golden)
      namespace = "GuideProbe1234567"

      needles = [
        "config :scrypath",
        "Scrypath.apply_settings(",
        "Content.publish_post(",
        "page: [number:",
        "use Scrypath,",
        "defmodule MyApp.Content do"
      ]

      for needle <- needles, fence <- Guides.fences(guide, needle) do
        renamed = Guides.rename(fence, namespace)

        assert String.replace(renamed, namespace, "MyApp") == fence,
               "rename changed more than MyApp in the fence containing #{inspect(needle)}"
      end
    end
  end

  describe "planted cases" do
    test "a key put into the config the guide reads fails" do
      planted =
        changed(
          File.read!(@live),
          "|> put_in([:scrypath, :defaults, :index_prefix], prefix)",
          "|> put_in([:scrypath, :defaults, :meilisearch_api_key], key)\n    |> put_in([:scrypath, :defaults, :index_prefix], prefix)"
        )

      assert harness_problems(planted) != []
    end

    test "an extra option put into the guide's code fails" do
      planted =
        changed(
          File.read!(@live),
          ~S{guide |> Guides.fence!(@search_needle) |> Guides.rename(app.namespace)},
          ~S{guide |> Guides.fence!(@search_needle) |> String.replace("size: 20", "size: 1") |> Guides.rename(app.namespace)}
        )

      assert site_problems(planted) != []
      assert harness_problems(planted) != []
    end

    test "a replaced function call in a fence fails" do
      planted =
        changed(
          File.read!(@live),
          ~S{guide |> Guides.fence!(needle) |> Guides.rename(app.namespace)},
          ~S{guide |> Guides.fence!(needle) |> Guides.rename(app.namespace) |> String.replace("apply_settings", "apply_settings!")}
        )

      assert site_problems(planted) != []
      assert harness_problems(planted) != []
    end

    test "a new variable beside the two environment variables fails" do
      planted =
        changed(
          File.read!(@live),
          ~S|"SCRYPATH_MEILISEARCH_API_KEY" => key|,
          ~s|"SCRYPATH_MEILISEARCH_API_KEY" => key,\n      "SCRYPATH_EXTRA" => "x"|
        )

      assert harness_problems(planted) != []
    end

    test "a changed repo definition fails" do
      planted =
        changed(
          File.read!(@live),
          "adapter: Ecto.Adapters.SQLite3\n",
          "adapter: Ecto.Adapters.SQLite3, extra: 1\n"
        )

      assert harness_problems(planted) != []
    end

    test "a changeset built in the harness fails" do
      planted =
        changed(
          File.read!(@live),
          "app.content.publish_post(post, %{status: seed.status})",
          "app.content.publish_post(post, %{status: seed.status}) && Ecto.Changeset.change(post)"
        )

      assert harness_problems(planted) != []
    end

    defp changed(text, from, to) do
      planted = String.replace(text, from, to)
      assert planted != text, "the plant #{inspect(from)} did not change the text"
      planted
    end
  end

  defp harness_problems(source) do
    defs = definitions(source)

    call_problems =
      for {name, allowed} <- @allowed_calls,
          calls = calls(Map.get(defs, name, [])),
          calls != Enum.sort(allowed) do
        {:calls, name, calls}
      end

    call_problems ++
      literal_problems(defs) ++ path_problems(defs)
  end

  defp literal_problems(defs) do
    env =
      defs
      |> Map.get(:load_config!, [])
      |> literals()
      |> Enum.filter(&String.starts_with?(&1, "SCRYPATH_"))
      |> Enum.sort()

    config_extra =
      defs
      |> Map.get(:load_config!, [])
      |> literals()
      |> Enum.reject(&String.starts_with?(&1, "SCRYPATH_"))

    # The reader file name and the fence needle are the only other literals in that helper.
    variables = defs |> Map.get(:load_config!, []) |> variables_literals()

    [
      if(env == @config_literals and variables == @config_literals,
        do: [],
        else: [{:env, env, variables}]
      ),
      if(Enum.sort(config_extra) == Enum.sort(["config :scrypath", "golden-path-config.exs"]),
        do: [],
        else: [{:config_literals, config_extra}]
      ),
      if(literals(Map.get(defs, :start_repo!, [])) == @repo_literals,
        do: [],
        else: [{:repo, literals(Map.get(defs, :start_repo!, []))}]
      )
    ]
    |> List.flatten()
  end

  # Keys of the `variables` map: the environment variables the harness sets.
  defp variables_literals(bodies) do
    bodies
    |> collect(fn
      {:%{}, _, pairs} -> for {key, _value} <- pairs, is_binary(key), do: key
      _node -> []
    end)
    |> Enum.sort()
  end

  defp path_problems(defs) do
    paths =
      defs
      |> Map.get(:load_config!, [])
      |> collect(fn
        {:put_in, _, [path]} when is_list(path) -> [path]
        {:put_in, _, [_target, path, _value]} when is_list(path) -> [path]
        _node -> []
      end)

    # `x |> put_in(path, value)` parses as put_in(x, path, value) after the pipe is expanded.
    piped =
      defs
      |> Map.get(:load_config!, [])
      |> collect(fn
        {:|>, _, [_lhs, {:put_in, _, [path, _value]}]} -> [path]
        _node -> []
      end)

    case paths ++ piped do
      [@config_path] -> []
      [@config_path | _] = found -> [{:put_in_paths, found}]
      other -> [{:put_in_paths, other}]
    end
  end

  defp site_problems(source) do
    rendered =
      source
      |> definitions()
      |> Map.values()
      |> List.flatten()
      |> collect(fn
        {:|>, _, [_lhs, {{:., _, [{:__aliases__, _, [:Code]}, :eval_string]}, _, []}]} = node ->
          [Macro.to_string(node)]

        {{:., _, [{:__aliases__, _, [:Guides]}, :compile!]}, _, _} = node ->
          [Macro.to_string(node)]

        {:|>, _, [_lhs, {{:., _, [{:__aliases__, _, [:Guides]}, :rename]}, _, _}]} = node ->
          [Macro.to_string(node)]

        {:|>, _, [_lhs, {:with_system_env, _, _}]} = node ->
          [Macro.to_string(node)]

        _node ->
          []
      end)
      |> Enum.uniq()

    Enum.reject(rendered, &(&1 in normalized_sites())) |> Enum.map(&{:site, &1})
  end

  defp normalized_sites do
    Enum.map(@allowed_sites, fn site ->
      site |> Code.string_to_quoted!() |> Macro.to_string()
    end) ++ inner_sites()
  end

  # `a |> b |> c` renders its inner pipes too; the inner renderings are allowed when they are
  # a prefix of an allowed site.
  defp inner_sites do
    for site <- @allowed_sites,
        {:|>, _, [lhs, _rhs]} <- [Code.string_to_quoted!(site)],
        inner <- pipe_prefixes(lhs) do
      Macro.to_string(inner)
    end
  end

  defp pipe_prefixes({:|>, _, [lhs, _rhs]} = node), do: [node | pipe_prefixes(lhs)]
  defp pipe_prefixes(_node), do: []

  # The defp bodies of the source, by name.
  defp definitions(source) do
    {_quoted, defs} =
      source
      |> Code.string_to_quoted!()
      |> Macro.prewalk(%{}, fn
        {:defp, _, [{:when, _, [{name, _, _} | _]}, body]} = node, acc ->
          {node, Map.update(acc, name, [body], &(&1 ++ [body]))}

        {:defp, _, [{name, _, _}, body]} = node, acc ->
          {node, Map.update(acc, name, [body], &(&1 ++ [body]))}

        node, acc ->
          {node, acc}
      end)

    defs
  end

  defp calls(bodies) do
    bodies
    |> collect(fn
      {{:., _, [{:__aliases__, _, modules}, function]}, _, _} ->
        [Enum.join(modules, ".") <> "." <> to_string(function)]

      _node ->
        []
    end)
    |> Enum.uniq()
    |> Enum.sort()
  end

  defp literals(bodies) do
    collect(bodies, fn
      binary when is_binary(binary) -> [binary]
      {:<<>>, _, parts} -> for part <- parts, is_binary(part), do: part
      _node -> []
    end)
    |> Enum.uniq()
  end

  defp collect(quoted, fun) do
    {_quoted, found} =
      Macro.prewalk(quoted, [], fn node, found -> {node, found ++ fun.(node)} end)

    found
  end
end
