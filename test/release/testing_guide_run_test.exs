defmodule Scrypath.Release.TestingGuideRunTest do
  # Deliberately untagged, so the core lane runs it. It needs no network and no server.
  #
  # guides/testing-your-app.md is a guide about tests, so its proof is that the tests it prints run.
  # test/support/testing_guide_eval.exs compiles the guide's config, stub and test modules in a
  # `mix run --no-start` subprocess (the harness is the closed list at the top of that file) and
  # runs them with ExUnit. This file runs that subprocess and reads its output.
  #
  #   * The green run must exit 0, report the exact test count below and name each behavior the
  #     guide promises as a test, so a deleted test cannot hide behind an unchanged count.
  #   * Three planted copies of the guide must each fail with their own reason: the stub without
  #     its tasks route, the stub without its documents route, and a config without the plug.
  #     Each plant asserts that it changed the text, so a plant that edits nothing fails too.
  #   * Static checks hold the guide to its own rules: a stub of at most 30 lines, a `.test` host
  #     and no API key in the setup and stub fences.
  #
  # The planted copies are written under System.tmp_dir!/0; no shipped file is changed.
  use ExUnit.Case, async: false

  @compile {:no_warn_undefined, MyApp.MeiliStub}
  alias Scrypath.TestSupport.Guides

  @guide "guides/testing-your-app.md"
  @script "test/support/testing_guide_eval.exs"

  # The tests in the guide's fences, the live smoke test counted and reported as excluded.
  @expected_tests 8
  @expected_excluded 1

  # Words every run must show in the name of a passed test.
  @named_behaviors [
    "inline upsert",
    "inline delete",
    "hydrated search",
    "error path",
    "perform_job upsert",
    "perform_job delete",
    "oban error path"
  ]

  test "runtime config keeps the test guide offline" do
    testing = Guides.fence!(@guide, "config :my_app, Oban")
    golden = Guides.fence!("guides/golden-path.md", "config :scrypath")
    assert_offline_defaults(testing, golden)

    unguarded =
      golden
      |> String.replace("if config_env() != :test do\n", "")
      |> String.replace_suffix("end\n", "")

    refute unguarded == golden
    assert_raise ExUnit.AssertionError, fn -> assert_offline_defaults(testing, unguarded) end
  end

  defp assert_offline_defaults(testing, golden) do
    previous = Application.get_all_env(:scrypath)
    previous_my_app = Application.get_all_env(:my_app)

    on_exit(fn ->
      for {key, _} <- Application.get_all_env(:scrypath),
          do: Application.delete_env(:scrypath, key)

      Application.put_all_env(scrypath: previous)
      for {key, _} <- Application.get_all_env(:my_app), do: Application.delete_env(:my_app, key)
      Application.put_all_env(my_app: previous_my_app)
    end)

    Application.put_env(:scrypath, :unrelated_runtime, :retained)
    testing |> then(&Config.Reader.eval!("test.exs", &1, env: :test)) |> Application.put_all_env()

    golden
    |> then(&Config.Reader.eval!("runtime.exs", &1, env: :test))
    |> Application.put_all_env()

    defaults = Application.fetch_env!(:scrypath, :defaults)
    assert defaults[:meilisearch_url] == "http://meili.test:7700"
    assert defaults[:req_options] == [plug: {Req.Test, MyApp.Meili}, retry: false]
    assert Application.get_env(:scrypath, :unrelated_runtime) == :retained

    {_, _} = @guide |> Guides.fence!("defmodule MyApp.MeiliStub do") |> Guides.compile!("MyApp")
    Req.Test.stub(MyApp.Meili, MyApp.MeiliStub.stub())

    assert Req.get!(defaults[:meilisearch_url] <> "/tasks/9", defaults[:req_options]).body["uid"] ==
             9

    assert_raise RuntimeError, ~r/unstubbed Meilisearch call/, fn ->
      Req.get!(defaults[:meilisearch_url] <> "/unknown", defaults[:req_options])
    end
  end

  test "runtime guide loads settings for development and production" do
    golden = Guides.fence!("guides/golden-path.md", "config :scrypath")
    variables = ["SCRYPATH_MEILISEARCH_URL", "SCRYPATH_MEILISEARCH_API_KEY"]
    previous = Map.new(variables, &{&1, System.get_env(&1)})

    on_exit(fn ->
      for {key, value} <- previous do
        if value, do: System.put_env(key, value), else: System.delete_env(key)
      end
    end)

    System.put_env("SCRYPATH_MEILISEARCH_URL", "https://example.test")
    System.put_env("SCRYPATH_MEILISEARCH_API_KEY", "synthetic-key")

    for env <- [:dev, :prod] do
      config = Config.Reader.eval!("runtime.exs", golden, env: env)
      defaults = get_in(config, [:scrypath, :defaults])
      assert defaults[:backend] == Scrypath.Meilisearch
      assert defaults[:repo] == MyApp.Repo
      assert defaults[:meilisearch_url] == "https://example.test"
      assert defaults[:meilisearch_api_key] == "synthetic-key"
    end
  end

  describe "the guide's tests run offline" do
    @tag timeout: 120_000
    test "a green run exits 0 with the exact count and every named behavior" do
      {output, status} = run_guide(@guide)

      assert status == 0, output
      assert test_counts(output) == {@expected_tests, 0, @expected_excluded}, output

      for behavior <- @named_behaviors do
        assert output =~ ~r/\* test #{Regex.escape(behavior)}[^\n]*\(\d/, output
      end
    end

    @tag timeout: 120_000
    test "planted: a stub without its tasks route fails and names the route" do
      planted =
        plant!(fn text ->
          Regex.replace(~r/        \{"GET", \["tasks", uid\]\} ->\n[^\n]*\n\n/, text, "")
        end)

      {output, status} = run_guide(planted)

      refute status == 0, output
      assert output =~ "unstubbed Meilisearch call", output
      assert output =~ "tasks", output
    end

    @tag timeout: 120_000
    test "planted: a stub without its documents route fails" do
      planted =
        plant!(fn text ->
          Regex.replace(
            ~r/        \{"POST", \["indexes", _, "documents" \| _\]\} ->\n[^\n]*\n\n/,
            text,
            ""
          )
        end)

      {output, status} = run_guide(planted)

      refute status == 0, output
      assert output =~ "unstubbed Meilisearch call", output
      assert output =~ "documents", output
      assert output =~ "(MyApp.ObanSearchTest)", output
    end

    @tag timeout: 120_000
    test "planted: a config without the plug fails on the transport, not on the network" do
      planted =
        plant!(fn text ->
          text
          |> String.replace("plug: {Req.Test, MyApp.Meili}, ", "")
          |> String.replace("http://meili.test:7700", "http://127.0.0.1:1")
        end)

      started = System.monotonic_time(:millisecond)
      {output, status} = run_guide(planted)
      elapsed = System.monotonic_time(:millisecond) - started

      refute status == 0, output
      assert output =~ "econnrefused", output
      assert elapsed < 30_000
    end
  end

  describe "the guide keeps its own rules" do
    test "the stub is one copy-paste module of at most 30 lines" do
      stub = section_fence!("## The stub", "defmodule MyApp.MeiliStub do")
      lines = stub |> String.trim_trailing("\n") |> String.split("\n") |> length()

      assert lines >= 5
      assert lines <= 30
    end

    test "the config uses a .test host and no fence in Setup or The stub sets an API key" do
      config = Guides.fence!(@guide, "config :my_app, Oban")
      assert config =~ ~r{meilisearch_url: "http://[a-z0-9.-]+\.test(:\d+)?"}

      fences =
        for heading <- ["## Setup", "## The stub"],
            body <- section_fences(heading),
            do: body

      assert fences != []

      for body <- fences do
        refute body =~ ~r/api[_ ]?key/i
      end
    end

    test "the eval script edits no guide text and calls only what its header allows" do
      calls = script_calls(File.read!(@script))

      for banned <- ~w(String.replace Regex.replace File.write File.write! Code.eval_string) do
        refute banned in calls, "#{@script} calls #{banned}"
      end

      for needed <- ~w(Guides.fence! Guides.fences Guides.compile! Config.Reader.eval!) do
        assert needed in calls, "#{@script} no longer calls #{needed}"
      end

      refute "ExUnit.run" in script_calls(File.read!("test/release/testing_guide_run_test.exs")),
             "a test must not nest ExUnit.run"
    end
  end

  # {tests that ran, failures, excluded} from ExUnit's summary line. Elixir 1.19 prints
  # "8 tests, 0 failures (1 excluded)" and counts only the tests that ran; Elixir 1.17 and 1.18
  # print "9 tests, 0 failures, 1 excluded" and count the excluded ones in the total.
  defp test_counts(output) do
    case Regex.run(
           ~r/(\d+) tests?, (\d+) failures?(?: \((\d+) excluded\)|, (\d+) excluded)?/,
           output
         ) do
      [_, total, failures, excluded] ->
        {String.to_integer(total), String.to_integer(failures), String.to_integer(excluded)}

      [_, total, failures, "", excluded] ->
        total = String.to_integer(total) - String.to_integer(excluded)
        {total, String.to_integer(failures), String.to_integer(excluded)}

      [_, total, failures] ->
        {String.to_integer(total), String.to_integer(failures), 0}

      nil ->
        :no_summary
    end
  end

  defp run_guide(path) do
    System.cmd("mix", ["run", "--no-start", @script],
      env: [
        {"MIX_ENV", "test"},
        {"TESTING_GUIDE_PATH", path},
        {"SCRYPATH_MEILISEARCH_URL", "http://127.0.0.1:1"},
        {"SCRYPATH_MEILISEARCH_API_KEY", "synthetic-key"}
      ],
      stderr_to_stdout: true
    )
  end

  # Writes an edited copy of the guide and returns its path; the edit must change the text.
  defp plant!(edit) do
    original = File.read!(@guide)
    planted = edit.(original)
    refute planted == original, "the plant changed nothing"

    path =
      Path.join(System.tmp_dir!(), "testing-guide-plant-#{System.unique_integer([:positive])}.md")

    File.write!(path, planted)
    on_exit(fn -> File.rm(path) end)
    path
  end

  defp section_fence!(heading, needle) do
    [body] = Enum.filter(section_fences(heading), &String.contains?(&1, needle))
    body
  end

  defp section_fences(heading) do
    text = File.read!(@guide)

    [_, rest] = String.split(text, "\n" <> heading <> "\n", parts: 2)
    section = rest |> String.split("\n## ", parts: 2) |> hd()

    Guides.fences(section, "", [])
  end

  defp script_calls(source) do
    {:ok, ast} = Code.string_to_quoted(source)

    {_, calls} =
      Macro.prewalk(ast, [], fn
        {{:., _, [{:__aliases__, _, parts}, fun]}, _, _} = node, acc when is_atom(fun) ->
          {node,
           [Enum.map_join(parts, ".", &Atom.to_string/1) <> "." <> Atom.to_string(fun) | acc]}

        node, acc ->
          {node, acc}
      end)

    Enum.uniq(calls)
  end
end
