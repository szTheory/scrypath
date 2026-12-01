# test_helper.exs requires test/support files in path order, and this one sorts before
# release/snippet_parity.ex; requiring it here (a no-op once loaded) keeps the compile
# warning-free under --warnings-as-errors.
Code.require_file("release/snippet_parity.ex", __DIR__)

defmodule Scrypath.TestSupport.Guides do
  @moduledoc false

  # Reads the code out of a shipped guide, so a test runs what the guide prints and not a copy.
  #
  #   * `fences/3` returns the bodies of the fenced blocks of one language (`elixir` unless
  #     `lang:` says otherwise) that contain a needle.
  #   * `fence!/3` is the same and requires exactly one match: after a guide edit a test cannot
  #     quietly pick a different block.
  #   * `rename/2` replaces the top namespace `MyApp` with another name.
  #   * `compile!/2` renames, compiles and returns the modules with the compiler diagnostics.
  #   * A first argument holding a line break is guide text; otherwise it is a file path.
  #   * Not covered: code inside a blockquote or after a list marker (see
  #     `Scrypath.Release.SnippetParity`), and anything that needs a running web endpoint.
  #   * Test-only, under test/support, so it is never packaged.

  alias Scrypath.Release.SnippetParity

  @spec fences(String.t(), String.t(), keyword()) :: [String.t()]
  def fences(path_or_text, needle, opts \\ []) do
    lang = opts |> Keyword.get(:lang, "elixir") |> String.downcase()

    path_or_text
    |> read()
    |> SnippetParity.fences()
    |> Enum.filter(&(String.downcase(&1.lang) == lang and String.contains?(&1.body, needle)))
    |> Enum.map(& &1.body)
  end

  @spec fence!(String.t(), String.t(), keyword()) :: String.t()
  def fence!(path_or_text, needle, opts \\ []) do
    case fences(path_or_text, needle, opts) do
      [body] ->
        body

      found ->
        raise ArgumentError,
              "expected exactly one #{Keyword.get(opts, :lang, "elixir")} fence containing " <>
                "#{inspect(needle)} in #{label(path_or_text)}, found #{length(found)}"
    end
  end

  @spec rename(String.t(), String.t() | module()) :: String.t()
  def rename(source, namespace) when is_atom(namespace), do: rename(source, inspect(namespace))

  def rename(source, namespace) when is_binary(namespace),
    do: Regex.replace(~r/\bMyApp\b/, source, namespace)

  @spec compile!(String.t(), String.t() | module()) :: {[module()], [map()]}
  def compile!(source, namespace) do
    renamed = rename(source, namespace)

    {result, diagnostics} =
      Code.with_diagnostics(fn ->
        try do
          {:ok, Code.compile_string(renamed)}
        rescue
          error -> {:error, error}
        end
      end)

    case result do
      {:ok, compiled} ->
        {Enum.map(compiled, &elem(&1, 0)), diagnostics}

      {:error, error} ->
        raise ArgumentError, "guide code does not compile: " <> reasons(diagnostics, error)
    end
  end

  defp reasons([], error), do: Exception.message(error)
  defp reasons(diagnostics, _error), do: Enum.map_join(diagnostics, "; ", & &1.message)

  defp read(path_or_text) do
    if String.contains?(path_or_text, "\n"), do: path_or_text, else: File.read!(path_or_text)
  end

  defp label(path_or_text) do
    if String.contains?(path_or_text, "\n"), do: "the guide text", else: path_or_text
  end
end
