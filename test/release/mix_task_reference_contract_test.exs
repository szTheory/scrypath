defmodule Scrypath.Release.MixTaskReferenceContractTest do
  # Deliberately untagged: it fails the default `mix test` and the `core` lane. It reads files
  # only.
  #
  # Every `mix scrypath.<name>` that the library, the guides or the docs print has to be a task
  # the Hex package ships, so no message or page sends an adopter to a command that does not
  # exist. Glob spellings (`mix scrypath.*`, `mix scrypath.settings.*`) name a family and are
  # not checked. `mix scrypath_ops.*` tasks are not covered: they are not in the package, and
  # test/release/shipped_docs_contract_test.exs owns that rule.
  use ExUnit.Case, async: true

  alias Scrypath.Release.ShippedDocs

  @scanned "{lib,guides,docs}/**/*.{ex,exs,md}"

  # The name, then an optional lookahead capture that marks a glob: `.*`, `.{`, `*` or `{`
  # right after the name. A doubled `**` closes bold text and is not a glob.
  @mention ~r/mix\s+(scrypath(?:\.[a-z0-9_]+)+)(?=((?:\.?(?:\*(?!\*)|\{))?))/

  test "every mix scrypath task named in lib/, guides/ and docs/ ships" do
    assert dead_references(real_files(), ShippedDocs.shipped_tasks()) == []
  end

  test "the scan reads real files" do
    mentions = Enum.flat_map(real_files(), &mentions/1)
    names = mentions |> Enum.map(&elem(&1, 1)) |> Enum.uniq()

    assert length(mentions) >= 40, "the scan went vacuous: #{length(mentions)} mentions"
    assert length(names) >= 7, "the scan went vacuous: #{inspect(names)}"
    assert "scrypath.status" in names
    assert "scrypath.settings.diff" in ShippedDocs.shipped_tasks()
  end

  describe "planted cases" do
    test "a task that does not exist is reported with its file" do
      planted = [{"guides/planted.md", "Run `mix scrypath.no_such_task MyApp.Post` now.\n"}]

      assert dead_references(planted, ShippedDocs.shipped_tasks()) ==
               [{"guides/planted.md", "scrypath.no_such_task"}]
    end

    test "a trailing period and bold markers do not hide or invent a name" do
      planted = [
        {"guides/planted.md", "See mix scrypath.status.\nUse **mix scrypath.failed**.\n"}
      ]

      assert dead_references(planted, ["scrypath.status", "scrypath.failed"]) == []

      assert dead_references(planted, []) == [
               {"guides/planted.md", "scrypath.failed"},
               {"guides/planted.md", "scrypath.status"}
             ]
    end

    test "a glob names a family, not a task" do
      planted = [
        {"guides/planted.md",
         "`mix scrypath.*`, `mix scrypath.settings.*` and `mix scrypath.settings.{read,diff}`\n"}
      ]

      assert dead_references(planted, []) == []
    end
  end

  defp real_files do
    for path <- Path.wildcard(@scanned), do: {path, File.read!(path)}
  end

  defp dead_references(files, shipped) do
    files
    |> Enum.flat_map(&mentions/1)
    |> Enum.reject(fn {_path, name} -> name in shipped end)
    |> Enum.uniq()
    |> Enum.sort()
  end

  defp mentions({path, text}) do
    for [name, glob] <- Regex.scan(@mention, text, capture: :all_but_first), glob == "" do
      {path, name}
    end
  end
end
