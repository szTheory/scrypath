defmodule Scrypath.Release.PromotionAdviceContractTest do
  use ExUnit.Case, async: true

  # Pins the promotion advice of 0.4.1 in the two guides that carry it and in the
  # `Scrypath.reindex/2` doc, so a rewrite cannot drop a caveat quietly.
  #
  #   * guides: five fragments in each of guides/drift-recovery.md and guides/operator-mix-tasks.md,
  #     plus two in the drift guide (the index age statement and the backfill switch).
  #   * reindex/2 doc: the claim index, the five key actions, the cutover key rule and the same
  #     four advice fragments, read from the compiled docs chunk.
  #   * index age sentence: any sentence in README.md, guides/*.md, CHANGELOG.md and
  #     scrypath_ops/lib that says the screen no longer promotes old data back also says index age.
  #   * planted cases: removing a fragment from an in-memory copy is reported, so the checks
  #     cannot pass on an empty read.
  #
  # Not covered: the ScrypathOps screens (their own copy-rules scan pins those), and whether the
  # wording reads well.

  @advice [
    "prepared by a `cutover?: false` run that returned `{:ok, _}`",
    "while a swap may still be queued",
    "returned an error, delete `<live>__reindex`",
    "On a fresh install",
    "can delete the prepared index"
  ]

  @drift_extra ["true only for the index age rule", "--batch-size"]
  @key_actions ["indexes.get", "indexes.create", "indexes.delete", "indexes.swap", "tasks.get"]

  describe "guides" do
    for path <- ["guides/drift-recovery.md", "guides/operator-mix-tasks.md"] do
      test "#{path} carries the advice" do
        assert missing(read_text(unquote(path)), @advice) == []
      end
    end

    test "the drift guide says the 0.4.0 statement holds for the index age rule only" do
      assert missing(read_text("guides/drift-recovery.md"), @drift_extra) == []
    end
  end

  describe "reindex/2 doc" do
    test "names the claim index, the key actions and the advice" do
      text = reindex_doc()

      assert missing(text, ["__reindex__claim_", "whose index list is `*`"] ++ @key_actions) == []
      assert missing(text, @advice) == []
    end
  end

  describe "index age sentence" do
    test "every shipped sentence about not promoting old data back names the index age rule" do
      paths =
        ["README.md", "CHANGELOG.md"] ++
          Path.wildcard("guides/*.md") ++ Path.wildcard("scrypath_ops/lib/**/*.ex")

      offenders = Enum.flat_map(paths, &unqualified_sentences(&1, File.read!(&1)))
      assert offenders == []
    end

    test "a planted sentence without the index age rule is reported" do
      planted = "The screen no longer lets it promote old data back."
      assert [_one] = unqualified_sentences("planted.md", planted)

      assert [] =
               unqualified_sentences(
                 "planted.md",
                 "That index age rule no longer lets it promote old data back."
               )
    end
  end

  describe "0.4.1 upgrade notes" do
    test "the CHANGELOG section carries the four points, the corrected 0.4.0 statement and the backfill switch" do
      section = changelog_section("0.4.1")

      assert missing(section, ["### Upgrade notes"] ++ @advice) == []
      assert missing(section, @drift_extra) == []
    end

    test "a section without the upgrade notes is reported" do
      planted =
        changelog_section("0.4.1") |> String.replace("true only for the index age rule", "")

      assert "true only for the index age rule" in missing(planted, @drift_extra)
    end
  end

  describe "planted" do
    for path <- ["guides/drift-recovery.md", "guides/operator-mix-tasks.md"],
        fragment <- @advice do
      test "removing #{inspect(fragment)} from #{path} is reported" do
        text = read_text(unquote(path))
        assert unquote(fragment) not in missing(text, @advice)

        planted = String.replace(text, unquote(fragment), "")
        assert unquote(fragment) in missing(planted, @advice)
      end
    end
  end

  defp changelog_section(version) do
    lines = "CHANGELOG.md" |> File.read!() |> String.split("\n")

    lines
    |> Enum.drop_while(&(not String.starts_with?(&1, "## [#{version}]")))
    |> then(fn [heading | rest] ->
      [heading | Enum.take_while(rest, &(not String.starts_with?(&1, "## [")))]
    end)
    |> Enum.join("\n")
    |> collapse()
  end

  defp read_text(path), do: path |> File.read!() |> collapse()

  defp collapse(text), do: text |> String.replace(~r/\s+/, " ")

  defp missing(text, fragments), do: Enum.reject(fragments, &String.contains?(text, &1))

  defp reindex_doc do
    {:docs_v1, _, _, _, _, _, docs} = Code.fetch_docs(Scrypath)

    {_, _, _, %{"en" => doc}, _} =
      Enum.find(docs, fn {{kind, name, arity}, _, _, _, _} ->
        kind == :function and name == :reindex and arity == 2
      end)

    collapse(doc)
  end

  defp unqualified_sentences(path, text) do
    text
    |> collapse()
    |> String.split(~r/(?<=[.!?])\s+/)
    |> Enum.filter(fn sentence ->
      lowered = String.downcase(sentence)

      String.contains?(lowered, "promote old data back") and
        not String.contains?(lowered, "index age")
    end)
    |> Enum.map(&{path, &1})
  end
end
