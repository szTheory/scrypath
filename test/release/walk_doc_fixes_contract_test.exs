defmodule Scrypath.Release.WalkDocFixesContractTest do
  # Deliberately untagged, so the core lane runs it. It needs no network and no server.
  #
  # The fresh-consumer walk found four documentation gaps; each fix is pinned here to the code
  # it describes, so the text cannot drift from the behavior:
  #
  #   * Oban configuration (sync-modes-and-visibility.md): the config fence resolves, its queue
  #     is listed under Oban's `queues:`, and the guide quotes the real error text;
  #   * the result shape (golden-path.md): every key a `page` map can hold is named, and every
  #     documented field exists in `%Scrypath.SearchResult{}`;
  #   * sort and relevance (relevance-tuning.md, golden-path.md): the fence starts with `:sort`,
  #     keeps all six rules, passes the settings check and is linked from the golden path;
  #   * the operator key source (operator-mix-tasks.md): config supplies the key and a flag wins.
  #
  # Each text pin is a function of the guide text, so a planted case edits the text in memory;
  # no shipped file changes.
  use ExUnit.Case, async: false

  import ExUnit.CaptureIO

  alias Scrypath.CLI.OperatorTask
  alias Scrypath.Query
  alias Scrypath.SearchResult
  alias Scrypath.TestSupport.Guides

  @sync "guides/sync-modes-and-visibility.md"
  @golden "guides/golden-path.md"
  @relevance "guides/relevance-tuning.md"
  @operator "guides/operator-mix-tasks.md"

  @queue_error "oban_queue is required when sync_mode is :oban"
  @default_rules [:words, :typo, :proximity, :attribute, :sort, :exactness]
  @page_keys ~w(number size total_hits total_pages estimated_total_hits offset limit)

  # One phrase per fix (plain words, one text node of the built page), copied here so a later
  # edit cannot remove one without a red test. Each row is {source file, phrase}.
  @sentinels [
    {@sync, "Oban only runs queues it lists"},
    {@sync, "drain the queue you set as"},
    {"lib/scrypath/oban.ex", "is required and has no default name"},
    {@golden, "orders hits only after relevance"},
    {@golden, "A key Meilisearch did not return is not in the map"},
    {"lib/scrypath.ex", "matched ids whose rows could not be loaded"},
    {@relevance, "on a search does not override relevance"},
    {@operator, "a flag lands in your shell history and the process list"}
  ]

  setup do
    defaults = Application.fetch_env(:scrypath, :defaults)
    my_app = Application.fetch_env(:my_app, Oban)

    on_exit(fn ->
      restore(:scrypath, :defaults, defaults)
      restore(:my_app, Oban, my_app)
    end)
  end

  describe "the Oban configuration (F-01)" do
    test "the guide's config resolves and its queue is listed under queues:" do
      assert oban_problems(File.read!(@sync)) == []
    end

    test "planted: no oban_queue in the config" do
      text = plant(File.read!(@sync), "  oban_queue: :scrypath_sync\n", "")
      assert Enum.any?(oban_problems(text), &(&1 =~ "oban_queue"))
    end

    test "planted: the queue is not listed under queues:" do
      text = plant(File.read!(@sync), "queues: [scrypath_sync: 10]", "queues: [other: 10]")
      assert Enum.any?(oban_problems(text), &(&1 =~ "queues"))
    end

    test "planted: the error text is not quoted" do
      text = plant(File.read!(@sync), @queue_error, "an error")
      assert Enum.any?(oban_problems(text), &(&1 =~ "error text"))
    end
  end

  describe "the result shape (F-03)" do
    test "every page key and every documented field is named, and exists" do
      assert result_problems(File.read!(@golden)) == []
    end

    test "planted: a page key missing from the guide" do
      text = plant(File.read!(@golden), "`total_pages`", "`pages`")
      assert Enum.any?(result_problems(text), &(&1 =~ "total_pages"))
    end

    test "planted: a documented field that the struct does not have" do
      text = plant(File.read!(@golden), "| `missing_ids` |", "| `lost_ids` |")
      assert Enum.any?(result_problems(text), &(&1 =~ "lost_ids"))
    end
  end

  describe "sort and relevance (F-04)" do
    test "the fence starts with :sort, keeps all six rules and passes the settings check" do
      assert sort_problems(File.read!(@relevance), File.read!(@golden)) == []
    end

    test "planted: :sort is not first" do
      text =
        plant(
          File.read!(@relevance),
          "ranking_rules: [:sort, :words,",
          "ranking_rules: [:words, :sort,"
        )

      assert Enum.any?(sort_problems(text, File.read!(@golden)), &(&1 =~ "start with :sort"))
    end

    test "planted: a rule is missing" do
      text = plant(File.read!(@relevance), ":attribute, :exactness]", ":exactness]")
      assert Enum.any?(sort_problems(text, File.read!(@golden)), &(&1 =~ "six"))
    end

    test "planted: the golden path does not link the section" do
      golden =
        plant(
          File.read!(@golden),
          "relevance-tuning.md#sort-order-and-relevance",
          "relevance-tuning.md"
        )

      assert Enum.any?(sort_problems(File.read!(@relevance), golden), &(&1 =~ "link"))
    end
  end

  describe "the operator key source (F-05)" do
    test "config supplies the key and a flag overrides it" do
      Application.put_env(:scrypath, :defaults,
        backend: Scrypath.Meilisearch,
        meilisearch_url: "http://meili.test:7700",
        meilisearch_api_key: "from-config"
      )

      assert resolved_key([]) == "from-config"
      assert resolved_key(meilisearch_api_key: "flag") == "flag"
    end

    test "the guide says where the key comes from" do
      assert operator_problems(File.read!(@operator)) == []
    end

    test "planted: the process list warning is gone" do
      text = plant(File.read!(@operator), "process list", "terminal")
      assert Enum.any?(operator_problems(text), &(&1 =~ "process list"))
    end
  end

  describe "sentinel phrases" do
    test "every phrase is still in its source file" do
      for {path, phrase} <- @sentinels do
        assert File.read!(path) =~ phrase, "#{path} lost #{inspect(phrase)}"
      end
    end
  end

  # --- F-01 ---------------------------------------------------------------------------------

  defp oban_problems(sync_text) do
    fence = Guides.fence!(sync_text, "oban_queue: :scrypath_sync")
    config = Config.Reader.eval!("oban-config.exs", fence)
    Application.put_all_env(config)

    queue = config |> get_in([:scrypath, :defaults]) |> Keyword.get(:oban_queue)
    queues = config |> get_in([:my_app, Oban]) |> Keyword.get(:queues, [])

    resolved =
      try do
        []
        |> Scrypath.Config.resolve!()
        |> Scrypath.Config.ensure_oban_ready!()

        []
      rescue
        error -> ["the config does not resolve: #{Exception.message(error)}"]
      end

    listed =
      if queue in Keyword.keys(queues),
        do: [],
        else: ["the queue #{inspect(queue)} is not listed under queues:"]

    quoted =
      if String.contains?(sync_text, @queue_error),
        do: [],
        else: ["the guide does not quote the real error text"]

    resolved ++ listed ++ quoted ++ real_error_problems()
  rescue
    error -> ["the guide's fence has no usable oban_queue: #{Exception.message(error)}"]
  end

  # The text the guide quotes is the text the code raises.
  defp real_error_problems do
    Application.put_env(:scrypath, :defaults, [])

    try do
      Scrypath.Config.resolve!(
        sync_mode: :oban,
        backend: Scrypath.Meilisearch,
        meilisearch_url: "http://meili.test:7700",
        repo: Scrypath.TestSupport.FakeRepo
      )

      ["resolve! did not raise without oban_queue"]
    rescue
      error in ArgumentError ->
        if Exception.message(error) == @queue_error,
          do: [],
          else: ["the real error text changed: #{Exception.message(error)}"]
    end
  end

  # --- F-03 ---------------------------------------------------------------------------------

  defp result_problems(golden_text) do
    section =
      golden_text |> section_after("### What a search returns") |> String.split("\n## ") |> hd()

    keys = page_keys()

    missing_keys =
      for key <- @page_keys,
          not String.contains?(section, "`#{key}`"),
          do: "the guide does not name the page key #{key}"

    wrong_keys =
      if Enum.sort(keys) == Enum.sort(@page_keys),
        do: [],
        else: ["the page map holds #{inspect(keys)}, the test expects #{inspect(@page_keys)}"]

    fields = for [_, name] <- Regex.scan(~r/^\| `([a-z_]+)` \|/m, section), do: name
    struct_fields = SearchResult |> struct() |> Map.keys() |> Enum.map(&Atom.to_string/1)

    unknown =
      for field <- fields, field not in struct_fields, do: "#{field} is not a SearchResult field"

    empty = if fields == [], do: ["the guide's table lists no fields"], else: []

    missing_keys ++ wrong_keys ++ unknown ++ empty
  end

  # Every key a page map can hold, from a body that carries every wire key at once; a finite
  # and an offset body each give a subset of it.
  defp page_keys do
    query = Query.new("x", [])

    full = %{
      "hits" => [],
      "page" => 1,
      "hitsPerPage" => 20,
      "totalHits" => 2,
      "totalPages" => 1,
      "estimatedTotalHits" => 2,
      "offset" => 0,
      "limit" => 20
    }

    finite = Map.drop(full, ["estimatedTotalHits", "offset", "limit"])
    offset = Map.drop(full, ["page", "hitsPerPage", "totalHits", "totalPages"])

    for raw <- [finite, offset, full], reduce: [] do
      keys ->
        result = SearchResult.new(query, raw, [], [])
        Enum.uniq(keys ++ Enum.map(Map.keys(result.page), &Atom.to_string/1))
    end
  end

  # --- F-04 ---------------------------------------------------------------------------------

  defp sort_problems(relevance_text, golden_text) do
    rules =
      relevance_text
      |> Guides.fence!("ranking_rules:")
      |> Code.string_to_quoted!()
      |> find_rules()

    cond do
      rules == nil ->
        ["the fence holds no ranking_rules list"]

      true ->
        start = if List.first(rules) == :sort, do: [], else: ["the list must start with :sort"]

        six =
          if Enum.sort(rules) == Enum.sort(@default_rules),
            do: [],
            else: ["the list must hold all six default rules"]

        silent =
          capture_io(:stderr, fn ->
            _ = Scrypath.Options.validate_settings(%{ranking_rules: rules})
          end)

        warned = if silent == "", do: [], else: ["validate_settings warned: #{silent}"]

        link =
          if String.contains?(golden_text, "relevance-tuning.md#sort-order-and-relevance"),
            do: [],
            else: ["the golden path does not link the sort section"]

        start ++ six ++ warned ++ link
    end
  end

  defp find_rules(ast) do
    {_, found} =
      Macro.prewalk(ast, nil, fn
        {:ranking_rules, list} = node, nil when is_list(list) -> {node, list}
        node, acc -> {node, acc}
      end)

    found
  end

  # --- F-05 ---------------------------------------------------------------------------------

  defp resolved_key(flags) do
    flags
    |> OperatorTask.runtime_opts()
    |> Scrypath.Config.resolve!()
    |> Keyword.fetch!(:meilisearch_api_key)
  end

  defp operator_problems(text) do
    for needle <- ["config :scrypath, :defaults", "--meilisearch-api-key", "process list"],
        not String.contains?(text, needle),
        do: "the guide does not say #{inspect(needle)}"
  end

  # --- helpers ------------------------------------------------------------------------------

  defp plant(text, from, to) do
    planted = String.replace(text, from, to)
    refute planted == text, "the plant for #{inspect(from)} changed nothing"
    planted
  end

  defp section_after(text, heading) do
    [_, rest] = String.split(text, heading <> "\n", parts: 2)
    rest
  end

  defp restore(app, key, {:ok, value}), do: Application.put_env(app, key, value)
  defp restore(app, key, :error), do: Application.delete_env(app, key)
end
