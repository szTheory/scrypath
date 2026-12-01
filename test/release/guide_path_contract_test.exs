defmodule Scrypath.Release.GuidePathContractTest do
  # Deliberately untagged: it fails the default `mix test` and the `core` lane. It reads files
  # and compiles the guides' own schema and context fences. No network and no docs build.
  #
  # The golden path is run live from its fences in test/scrypath/guide_path_live_test.exs. The
  # sibling guides are not run: this file holds them to the golden path's code instead.
  #
  # Not covered: the controller and LiveView fences are parsed and inspected, never compiled or
  # run, because the core test environment has no Phoenix endpoint.
  #
  # The checks are functions of in-memory text. The planted cases edit strings only; no shipped
  # file is changed to prove a check.
  use ExUnit.Case, async: true

  alias Scrypath.TestSupport.Guides

  @golden "guides/golden-path.md"
  @siblings ["guides/getting-started.md", "guides/phoenix-walkthrough.md"]
  @contexts "guides/phoenix-contexts.md"
  @example_post "examples/phoenix_meilisearch/lib/scrypath_demo/blog/post.ex"

  @schema_needle "use Scrypath,"
  @context_needle "defmodule MyApp.Content do"
  @publish_needle "def publish_post("
  @link "golden-path.md#apply-index-settings"
  @key_line ~S|meilisearch_api_key: System.get_env("SCRYPATH_MEILISEARCH_API_KEY"),|

  @search_options [filter: [status: "published"], sort: [desc: :inserted_at]]

  describe "golden path" do
    test "the config fence reads the API key from the environment" do
      assert String.contains?(Guides.fence!(@golden, "config :scrypath"), @key_line)
    end

    test "the schema and context fences compile with no diagnostics" do
      assert compile_problems(@golden, File.read!(@golden)) == []
    end

    test "every filterable and sortable attribute is in fields:" do
      assert projection_problems(@golden, Guides.fence!(@golden, @schema_needle)) == []
    end

    test "there is one search block and it asks for the first page" do
      assert [search] = search_fences(File.read!(@golden))
      assert search =~ "page: [number: 1, size: 20]"
      assert search_option_problems(@golden, [search]) == []
    end
  end

  describe "sibling guides" do
    for path <- @siblings do
      test "#{path} repeats the golden path's schema and context fences byte for byte" do
        golden = File.read!(@golden)

        assert fence_parity_problems(golden, unquote(path), File.read!(unquote(path))) == []
      end

      test "#{path} schema and context fences compile with no diagnostics" do
        assert compile_problems(unquote(path), File.read!(unquote(path))) == []
      end

      test "#{path} projects every filterable and sortable attribute" do
        schema = Guides.fence!(unquote(path), @schema_needle)

        assert projection_problems(unquote(path), schema) == []
      end

      test "#{path} links to the settings step" do
        assert link_problems(unquote(path), File.read!(unquote(path))) == []
      end
    end

    test "the Phoenix example's Post projects every filterable and sortable attribute" do
      assert projection_problems(@example_post, File.read!(@example_post)) == []
    end

    test "the checks read real fences" do
      golden = File.read!(@golden)

      for path <- @siblings do
        text = File.read!(path)

        assert [_schema] = Guides.fences(text, @schema_needle)
        assert [_context] = Guides.fences(text, @context_needle)
        assert length(search_calls(web_fences(text))) >= 2, "#{path}: web examples not found"
      end

      assert [_schema] = Guides.fences(golden, @schema_needle)
      assert [_context] = Guides.fences(golden, @context_needle)
    end
  end

  describe "web examples" do
    for path <- @siblings do
      test "#{path} searches published posts, newest first, in every web example" do
        fences = web_fences(File.read!(unquote(path)))

        assert search_option_problems(unquote(path), fences) == []
      end

      test "#{path} LiveView handles a missing q" do
        assert live_view_problems(unquote(path), File.read!(unquote(path))) == []
      end

      test "#{path} preloads no association the schema lacks" do
        refute File.read!(unquote(path)) =~ "preload: [:author]"
      end
    end

    test "the phoenix-contexts example is the golden path's context fence" do
      golden = Guides.fence!(@golden, @context_needle)

      assert Guides.fence!(@contexts, @publish_needle) == golden
    end
  end

  describe "planted cases" do
    @schema """
    defmodule MyApp.Blog.Post do
      use Ecto.Schema

      use Scrypath,
        fields: [:title, :status, :inserted_at],
        filterable: [:status],
        sortable: [:inserted_at]

      schema "posts" do
        field :title, :string
        field :status, :string
        timestamps()
      end
    end
    """

    @context """
    defmodule MyApp.Content do
      alias MyApp.Blog.Post
      alias MyApp.Repo

      def search_posts(query, opts \\\\ []) do
        Scrypath.search(Post, query, Keyword.merge([repo: Repo], opts))
      end

      def publish_post(post, attrs) do
        post |> Ecto.Changeset.cast(attrs, [:title, :status]) |> Repo.update()
      end
    end
    """

    @live_view """
    defmodule MyAppWeb.PostLive do
      def handle_params(params, _uri, socket) do
        query = Map.get(params, "q", "")

        {:ok, result} =
          Content.search_posts(query,
            filter: [status: "published"],
            sort: [desc: :inserted_at]
          )

        {:noreply, assign(socket, search: result)}
      end
    end
    """

    test "the planted base passes every check" do
      guide = guide(@schema, @context, @live_view)

      assert fence_parity_problems(guide, "sibling.md", guide) == []
      assert compile_problems("sibling.md", guide) == []
      assert projection_problems("sibling.md", @schema) == []
      assert link_problems("sibling.md", guide) == []
      assert search_option_problems("sibling.md", web_fences(guide)) == []
      assert live_view_problems("sibling.md", guide) == []
    end

    test "a sibling fence with a dropped field fails" do
      golden = guide(@schema, @context, @live_view)
      planted = changed(golden, ":title, :status, :inserted_at]", ":title, :inserted_at]")

      assert fence_parity_problems(golden, "sibling.md", planted) ==
               [{:differs, "sibling.md", @schema_needle}]

      assert [schema] = Guides.fences(planted, @schema_needle)

      assert projection_problems("sibling.md", schema) ==
               [{:not_projected, "sibling.md", :filterable, [:status]}]
    end

    test "a missing link fails" do
      planted = changed(guide(@schema, @context, @live_view), @link, "golden-path.md")

      assert link_problems("sibling.md", planted) == [{:missing_link, "sibling.md"}]
    end

    test "a context that calls an undefined function does not compile" do
      planted =
        changed(guide(@schema, @context, @live_view), "post |> Ecto.Changeset.cast", "cast")

      assert [{:does_not_compile, "sibling.md", reason}] =
               compile_problems("sibling.md", planted)

      assert reason =~ "cast"
    end

    test "a LiveView search without sort: fails" do
      planted =
        changed(
          guide(@schema, @context, @live_view),
          ",\n        sort: [desc: :inserted_at]",
          ""
        )

      assert search_option_problems("sibling.md", web_fences(planted)) ==
               [{:search_without, "sibling.md", :sort}]
    end

    test "a handle_params that matches on q fails" do
      planted =
        guide(@schema, @context, @live_view)
        |> changed("handle_params(params,", ~S|handle_params(%{"q" => query},|)
        |> changed(~S|    query = Map.get(params, "q", "")| <> "\n", "")

      assert live_view_problems("sibling.md", planted) ==
               [{:handle_params_matches_on_params, "sibling.md"}]
    end

    defp guide(schema, context, live_view) do
      """
      # Planted

      ```elixir
      #{schema}```

      Read [Apply index settings](golden-path.md#apply-index-settings) first.

      ```elixir
      #{context}```

      ```elixir
      #{live_view}```
      """
    end

    defp changed(text, from, to) do
      planted = String.replace(text, from, to)
      assert planted != text, "the plant #{inspect(from)} did not change the text"
      planted
    end
  end

  defp fence_parity_problems(golden, path, text) do
    for needle <- [@schema_needle, @context_needle],
        Guides.fences(text, needle) != [Guides.fence!(golden, needle)] do
      {:differs, path, needle}
    end
  end

  # Compiles the guide's schema and context fences in a namespace of their own, beside a repo
  # module that stands for the adopter's.
  defp compile_problems(path, text) do
    namespace = "GuideContract#{System.unique_integer([:positive])}"

    Code.compile_string("""
    defmodule #{namespace}.Repo do
      use Ecto.Repo, otp_app: :scrypath, adapter: Ecto.Adapters.SQLite3
    end
    """)

    diagnostics =
      Enum.flat_map([@schema_needle, @context_needle], fn needle ->
        {_modules, diagnostics} =
          text |> Guides.fence!(needle) |> Guides.compile!(namespace)

        diagnostics
      end)

    case diagnostics do
      [] -> []
      found -> [{:diagnostics, path, Enum.map(found, & &1.message)}]
    end
  rescue
    error in ArgumentError -> [{:does_not_compile, path, Exception.message(error)}]
  end

  defp projection_problems(path, source) do
    options = scrypath_options(source)
    fields = Keyword.fetch!(options, :fields)

    for kind <- [:filterable, :sortable],
        missing = Keyword.get(options, kind, []) -- fields,
        missing != [] do
      {:not_projected, path, kind, missing}
    end
  end

  defp scrypath_options(source) do
    source
    |> Code.string_to_quoted!()
    |> collect(fn
      {:use, _, [{:__aliases__, _, [:Scrypath]}, options]} -> [options]
      _node -> []
    end)
    |> case do
      [options] -> options
      found -> raise "expected one `use Scrypath` declaration, found #{length(found)}"
    end
  end

  defp link_problems(path, text) do
    if String.contains?(text, "](" <> @link <> ")"), do: [], else: [{:missing_link, path}]
  end

  # Every elixir fence that searches, other than the context fence that defines the search.
  defp web_fences(text) do
    text
    |> Guides.fences("search_posts(")
    |> Enum.reject(&String.contains?(&1, @context_needle))
  end

  defp search_fences(text) do
    (Guides.fences(text, "search_posts(") ++ Guides.fences(text, "Scrypath.search("))
    |> Enum.uniq()
    |> Enum.reject(&String.contains?(&1, @context_needle))
  end

  # The argument lists of every `search_posts` call in the fences.
  defp search_calls(fences) do
    Enum.flat_map(fences, fn fence ->
      fence
      |> Code.string_to_quoted!()
      |> collect(fn
        {{:., _, [_module, :search_posts]}, _, arguments} -> [arguments]
        {:search_posts, _, arguments} when is_list(arguments) -> [arguments]
        _node -> []
      end)
    end)
  end

  defp search_option_problems(path, fences) do
    case search_calls(fences) do
      [] ->
        [{:no_search_call, path}]

      calls ->
        for arguments <- calls,
            options = List.last(arguments),
            {key, expected} <- @search_options,
            not (Keyword.keyword?(options) and Keyword.get(options, key) == expected) do
          {:search_without, path, key}
        end
        |> Enum.uniq()
    end
  end

  defp live_view_problems(path, text) do
    handlers =
      text
      |> Guides.fences("def handle_params(")
      |> Enum.flat_map(fn fence ->
        fence
        |> Code.string_to_quoted!()
        |> collect(fn
          {:def, _, [{:handle_params, _, [first, _uri, _socket]}, [do: body]]} -> [{first, body}]
          _node -> []
        end)
      end)

    case handlers do
      [{{name, _, context}, body}] when is_atom(name) and is_atom(context) ->
        if reads_q_with_a_default?(body, name),
          do: [],
          else: [{:no_default_for_q, path}]

      [{_pattern, _body}] ->
        [{:handle_params_matches_on_params, path}]

      found ->
        [{:expected_one_handle_params, path, length(found)}]
    end
  end

  # `Map.get(<the first argument>, "q", "")` anywhere in the body.
  defp reads_q_with_a_default?(body, variable) do
    body
    |> collect(fn
      {{:., _, [{:__aliases__, _, [:Map]}, :get]}, _, [{^variable, _, _}, "q", ""]} -> [true]
      _node -> []
    end)
    |> Enum.any?()
  end

  # Every value `fun` returns for any node of the quoted code.
  defp collect(quoted, fun) do
    {_quoted, found} =
      Macro.prewalk(quoted, [], fn node, found -> {node, found ++ fun.(node)} end)

    found
  end
end
