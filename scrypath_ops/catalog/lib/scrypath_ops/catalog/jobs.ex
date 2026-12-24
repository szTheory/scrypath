defmodule ScrypathOps.Catalog.Jobs do
  @moduledoc false

  # Reads the experience model (roles and jobs to evaluate) from the maintained reference for the
  # catalog's User flows page, and lists the flow stories the catalog holds. The reference is the
  # authority for the model, so the page renders its two tables rather than a copy; a missing file or
  # a table that no longer parses is reported, never guessed.

  @repo_root Path.expand("../../../../../", __DIR__)
  @path Path.join([@repo_root, ".planning", "reference", "OPERATOR-UI-QUALITY.md"])

  @roles_header ["ID", "Context", "What this person is trying to do", "Evidence boundary"]
  @jobs_header ["ID", "When…", "Help me…", "So I can…", "Done means…"]

  @doc "Absolute path of the experience model this page reads."
  def path, do: @path

  @doc """
  The parsed model, or `{:error, :missing}` when the reference is not there.

  Returns `%{roles: [%{id, context, trying, evidence}], jobs: [%{id, when, help, so, done}]}`.
  """
  def load do
    case File.read(@path) do
      {:ok, text} -> {:ok, parse(text)}
      {:error, _reason} -> {:error, :missing}
    end
  end

  @doc "Every Markdown table in the reference, as `{header_cells, rows}`."
  def tables(text) do
    text
    |> String.split("\n")
    |> Enum.chunk_by(&String.starts_with?(&1, "|"))
    |> Enum.filter(fn [first | _rest] -> String.starts_with?(first, "|") end)
    |> Enum.map(&table/1)
  end

  defp table([header | rest]) do
    rows =
      rest
      |> Enum.reject(&separator?/1)
      |> Enum.map(&cells/1)

    {cells(header), rows}
  end

  defp separator?(line), do: line |> cells() |> Enum.all?(&Regex.match?(~r/^:?-{3,}:?$/, &1))

  defp cells(line) do
    line
    |> String.trim()
    |> String.trim("|")
    |> String.split("|")
    |> Enum.map(&(&1 |> String.trim() |> String.replace("`", "")))
  end

  @doc "The roles and jobs tables, by their header."
  def parse(text) do
    tables =
      text
      |> tables()
      |> Map.new(fn {header, rows} -> {header, rows} end)

    %{
      roles: Enum.map(Map.get(tables, @roles_header, []), &role/1),
      jobs: Enum.map(Map.get(tables, @jobs_header, []), &job/1)
    }
  end

  defp role([id, context, trying, evidence]),
    do: %{id: id, context: context, trying: trying, evidence: evidence}

  defp job([id, when_text, help, so, done]),
    do: %{id: id, when: when_text, help: help, so: so, done: done}

  @doc """
  The catalog's flow stories, as `[%{name, path}]`, from the storybook backend the catalog serves.

  A flow is a story under `/flows`; its sidebar name comes from the folder index. When the backend is
  not loaded (a plain test run), the list is empty rather than an error.
  """
  def flows do
    ScrypathOps.Catalog.Storybook.leaves()
    |> Enum.filter(&String.starts_with?(&1.path, "/flows/"))
    |> Enum.map(&%{name: &1.name, path: &1.path})
  rescue
    _error -> []
  end
end
