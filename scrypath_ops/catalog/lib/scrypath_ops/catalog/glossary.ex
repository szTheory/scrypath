defmodule ScrypathOps.Catalog.Glossary do
  @moduledoc false

  # Reads the root `GLOSSARY.md` for the catalog's Domain language page. The glossary is the single
  # source for user-facing words, so the page renders it rather than a copy: an edit to the glossary
  # shows on the next page refresh. The catalog is a repo-local, dev/test tool, so the file is read
  # at render time; a missing file is reported, never guessed.
  #
  # Structure read: `## ` sections; inside one, `**Term**:` starts an entry, `_Avoid_:` names the
  # words not to use, and any other lines are prose or a `- ` list. Inline `**bold**` and `` `code` ``
  # survive as markup tokens the page renders.

  @repo_root Path.expand("../../../../../", __DIR__)
  @path Path.join(@repo_root, "GLOSSARY.md")

  @doc "Absolute path of the glossary this page reads."
  def path, do: @path

  @doc "The parsed glossary, or `{:error, :missing}` when the file is not there."
  def load do
    case File.read(@path) do
      {:ok, text} -> {:ok, parse(text)}
      {:error, _reason} -> {:error, :missing}
    end
  end

  @doc """
  Parses glossary text into `%{lead: blocks, sections: [%{title, blocks, entries}]}`.

  An entry is `%{term, blocks, avoid}`; `avoid` is the text after `_Avoid_:`, or nil.
  """
  def parse(text) do
    [lead | sections] = String.split(text, ~r/^## /m)

    %{lead: lead_blocks(lead), sections: Enum.map(sections, &parse_section/1)}
  end

  defp lead_blocks(lead) do
    lead
    |> String.split("\n")
    |> Enum.reject(&String.starts_with?(&1, "# "))
    |> blocks()
  end

  defp parse_section(chunk) do
    [title | lines] = String.split(chunk, "\n")

    {section_lines, entries} =
      lines
      |> segments()
      |> Enum.split_while(fn {term, _lines} -> is_nil(term) end)

    %{
      title: String.trim(title),
      blocks: section_lines |> Enum.flat_map(fn {_term, lines} -> blocks(lines) end),
      entries: Enum.map(entries, &entry/1)
    }
  end

  defp entry({term, lines}) do
    {avoid, lines} = take_avoid(lines)

    %{term: term, blocks: blocks(lines), avoid: avoid}
  end

  # A `**Term**:` line opens a new segment; everything else belongs to the current one.
  defp segments(lines) do
    lines
    |> Enum.reduce([{nil, []}], fn line, [{term, acc} | rest] ->
      case Regex.run(~r/^\*\*(.+?)\*\*:\s*$/, line) do
        [_, new_term] -> [{new_term, []}, {term, acc} | rest]
        nil -> [{term, [line | acc]} | rest]
      end
    end)
    |> Enum.reverse()
    |> Enum.map(fn {term, acc} -> {term, Enum.reverse(acc)} end)
  end

  defp take_avoid(lines) do
    case Enum.find(lines, &String.starts_with?(&1, "_Avoid_: ")) do
      nil -> {nil, lines}
      line -> {line |> String.replace_prefix("_Avoid_: ", "") |> String.trim(), lines -- [line]}
    end
  end

  # Blank-line-separated groups; a group of `- ` lines is a list, anything else a paragraph.
  defp blocks(lines) do
    lines
    |> Enum.map(&String.trim/1)
    |> Enum.chunk_by(fn line ->
      cond do
        line == "" -> :blank
        String.starts_with?(line, "- ") -> :bullet
        true -> :text
      end
    end)
    |> Enum.reject(fn [first | _rest] -> first == "" end)
    |> Enum.map(fn [first | _rest] = chunk ->
      if String.starts_with?(first, "- ") do
        {:ul, Enum.map(chunk, &String.replace_prefix(&1, "- ", ""))}
      else
        {:p, Enum.join(chunk, " ")}
      end
    end)
  end
end
