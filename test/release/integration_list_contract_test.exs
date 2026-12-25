defmodule Scrypath.Release.IntegrationListContractTest do
  # Deliberately untagged: it fails the default `mix test` and the `core` lane. It parses files
  # and runs nothing.
  #
  # `mix verify.backend` runs only the files named in two curated lists, and the default test run
  # excludes `:integration` and `:postgres`. A tagged file in neither list therefore passes
  # everywhere and runs nowhere. Every tagged file has to be listed, or sit in the allowlist
  # below with the reason it runs another way (or not at all) and when to look again.
  use ExUnit.Case, async: true

  alias Scrypath.RepoTooling

  @lists [
    {"verify.meilisearch_smoke.ex", :integration_tests},
    {"verify.postgres.ex", :postgres_tests}
  ]

  @lane_tags [:integration, :postgres]

  @allowlist %{
    "test/release/ops_dependency_boundary_test.exs" => %{
      reason:
        "Run by mix verify.ops_ui, which passes --include integration for this file. It builds " <>
          "release trees and needs no Meilisearch, so it does not belong in the backend lane.",
      revisit: "Revisit when verify.ops_ui stops running it."
    },
    "test/release/diagnosis_release_test.exs" => %{
      reason:
        "Builds a packaged release and provisions its own isolated Docker services. Run " <>
          "SCRYPATH_INTEGRATION=1 mix test --only diagnosis_release " <>
          "test/release/diagnosis_release_test.exs with a fresh SCRYPATH_DIAGNOSIS_RECEIPT path.",
      revisit:
        "Revisit a recurring lane once the measured build cost and local service requirements justify it."
    },
    "test/mix/tasks/verify_release_parity_test.exs" => %{
      reason:
        "One canary test that downloads a published release from Hex. No lane runs it: it " <>
          "depends on the network and a published package, and the release workflow runs " <>
          "mix verify.release_parity itself.",
      revisit: "Revisit if a scheduled lane is given the canary, or when the test is removed."
    }
  }

  test "every :integration or :postgres test file is in a curated list or the allowlist" do
    assert gaps(tagged_files(), listed_files(), @allowlist) == []
  end

  test "the scan and the lists read real files" do
    tagged = tagged_files()
    listed = listed_files()

    assert length(tagged) >= 6, "the tag scan went vacuous: #{inspect(tagged)}"
    assert "test/scrypath/live_meilisearch_verification_test.exs" in listed
    assert "test/scrypath/loader_backfill_postgres_test.exs" in listed

    for path <- listed do
      assert path in tagged, "#{path} is listed but declares no lane tag"
    end
  end

  test "every allowlist entry still exists, still needs the entry and says why" do
    tagged = tagged_files()

    for {path, entry} <- @allowlist do
      assert File.regular?(path), "#{path} is allowlisted but does not exist"
      assert path in tagged, "#{path} is allowlisted but declares no lane tag"
      refute path in listed_files(), "#{path} is listed, so its allowlist entry is stale"
      assert String.trim(entry.reason) != ""
      assert String.trim(entry.revisit) != ""
    end
  end

  describe "planted cases" do
    test "a tagged file in neither list is reported" do
      planted = "test/scrypath/planted_live_test.exs"

      assert gaps([planted | tagged_files()], listed_files(), @allowlist) == [planted]
    end

    test "each way of writing a lane tag is read, and a string is not a tag" do
      for source <- [
            "defmodule A do\n  @moduletag :integration\nend",
            "defmodule A do\n  @moduletag :postgres\nend",
            "defmodule A do\n  @tag :integration\n  test \"x\", do: :ok\nend",
            "defmodule A do\n  @describetag integration: true\nend"
          ] do
        assert lane_tagged?(source), source
      end

      refute lane_tagged?(~s|defmodule A do\n  @planted "@moduletag :integration"\nend|)
      refute lane_tagged?("defmodule A do\n  @moduletag :docs_contract\nend")
    end
  end

  defp gaps(tagged, listed, allowlist) do
    Enum.reject(tagged, &(&1 in listed or Map.has_key?(allowlist, &1)))
  end

  defp tagged_files do
    "test/**/*_test.exs"
    |> Path.wildcard()
    |> Enum.filter(&(&1 |> File.read!() |> lane_tagged?()))
    |> Enum.sort()
  end

  defp lane_tagged?(source) do
    {_quoted, tagged?} =
      source
      |> Code.string_to_quoted!()
      |> Macro.prewalk(false, fn
        {:@, _, [{attribute, _, [value]}]} = node, found
        when attribute in [:moduletag, :describetag, :tag] ->
          {node, found or lane_tag?(value)}

        node, found ->
          {node, found}
      end)

    tagged?
  end

  defp lane_tag?(value) when value in @lane_tags, do: true

  defp lane_tag?(value) when is_list(value),
    do: Enum.any?(value, fn pair -> match?({key, _} when key in @lane_tags, pair) end)

  defp lane_tag?(_value), do: false

  # The literal list assigned to each curated attribute, read from the task source.
  defp listed_files do
    Enum.flat_map(@lists, fn {file, attribute} ->
      {_quoted, lists} =
        file
        |> RepoTooling.task_source!()
        |> Code.string_to_quoted!()
        |> Macro.prewalk([], fn
          {:@, _, [{^attribute, _, [list]}]} = node, found when is_list(list) ->
            {node, [list | found]}

          node, found ->
            {node, found}
        end)

      case lists do
        [list] -> list
        found -> raise "expected one @#{attribute} list in #{file}, found #{length(found)}"
      end
    end)
  end
end
