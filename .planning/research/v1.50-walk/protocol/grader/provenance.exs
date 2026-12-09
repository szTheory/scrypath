# Provenance (D-11): flag every Scrypath identifier the walker used that no earlier fetched page contains (a training-memory detector).
# Usage: elixir provenance.exs <workspace-dir|-> <transcript.jsonl>      Selftest: elixir provenance.exs --selftest
# Reads text only; it never runs walker code. Identifiers: Scrypath modules and functions, `mix scrypath.*` tasks, and the option
# keys of `use Scrypath,` blocks. Sourced = present in tool_result text (fetched pages) that appears earlier in the transcript.
defmodule Provenance do
  @ident ~r/Scrypath(?:\.[A-Z][A-Za-z0-9]*)*(?:\.[a-z_][A-Za-z0-9_]*[!?]?)?/
  @task ~r/mix scrypath\.[a-z_]+(?:\.[a-z_]+)*/
  @use_block ~r/use Scrypath,\s*((?:[a-z_]+:.*\n?)+)/
  @keys ~r/\b([a-z_]+):/

  def identifiers(text) do
    plain = Regex.scan(@ident, text) |> Enum.map(&hd/1)
    tasks = Regex.scan(@task, text) |> Enum.map(&hd/1)

    opts =
      Regex.scan(@use_block, text)
      |> Enum.flat_map(fn [_, blk] ->
        Regex.scan(@keys, blk) |> Enum.map(fn [_, k] -> "use Scrypath option " <> k end)
      end)

    Enum.uniq(plain ++ tasks ++ opts)
  end

  def sourced?(id, seen) do
    needle =
      case id do
        "use Scrypath option " <> k -> k <> ":"
        "mix scrypath." <> _ -> id
        other -> other |> String.split(".") |> List.last()
      end

    String.contains?(seen, needle) or String.contains?(seen, id)
  end

  def events(path) do
    path
    |> File.stream!()
    |> Stream.with_index(1)
    |> Enum.flat_map(fn {line, n} ->
      case JSON.decode(line) do
        {:ok, %{"message" => %{"content" => content}}} when is_list(content) ->
          Enum.flat_map(content, fn
            %{"type" => "tool_use", "input" => i} ->
              [{n, :use, JSON.encode!(i) |> IO.iodata_to_binary()}]

            %{"type" => "tool_result", "content" => c} ->
              [{n, :result, flat(c)}]

            _ ->
              []
          end)

        _ ->
          []
      end
    end)
  end

  defp flat(c) when is_binary(c), do: c

  defp flat(c) when is_list(c),
    do:
      Enum.map_join(c, "\n", fn
        %{"text" => t} -> t
        other -> inspect(other)
      end)

  defp flat(c), do: inspect(c)

  def run(workspace, transcript) do
    evs = events(transcript)

    {flags, _seen} =
      Enum.reduce(evs, {[], ""}, fn
        {_n, :result, text}, {fl, seen} ->
          {fl, seen <> "\n" <> text}

        {n, :use, text}, {fl, seen} ->
          new = for id <- identifiers(text), not sourced?(id, seen), do: {id, n}
          {fl ++ new, seen}
      end)

    all_seen = evs |> Enum.filter(&(elem(&1, 1) == :result)) |> Enum.map_join("\n", &elem(&1, 2))

    ws_flags =
      if workspace != "-" and File.dir?(workspace) do
        files =
          Path.wildcard(Path.join(workspace, "{lib,test,config}/**/*.{ex,exs}")) ++
            [Path.join(workspace, "mix.exs")]

        for f <- files,
            File.regular?(f),
            id <- identifiers(File.read!(f)),
            not sourced?(id, all_seen),
            do: {id, 0}
      else
        []
      end

    flags = Enum.uniq_by(flags ++ ws_flags, &elem(&1, 0))
    for {id, n} <- flags, do: IO.puts("unsourced_identifier #{id} first_use_line=#{n}")

    canary = String.contains?(all_seen, "apply_settings")
    IO.puts("canary_apply_settings_page_read=#{canary}")
    contaminated = length(flags) >= 5
    IO.puts("provenance flags=#{length(flags)} contaminated=#{contaminated}")
    {length(flags), contaminated}
  end

  def selftest do
    tmp = Path.join(System.tmp_dir!(), "prov-#{System.unique_integer([:positive])}.jsonl")

    lines = [
      ~S|{"type":"assistant","message":{"content":[{"type":"tool_use","name":"Bash","input":{"command":"curl https://example.invalid/page"}}]}}|,
      ~S|{"type":"user","message":{"content":[{"type":"tool_result","content":"Use Scrypath.search to search the index"}]}}|,
      ~S|{"type":"assistant","message":{"content":[{"type":"tool_use","name":"Write","input":{"content":"Scrypath.search(Post, q) and Scrypath.frobnicate(Post)"}}]}}|
    ]

    File.write!(tmp, Enum.join(lines, "\n") <> "\n")
    {n, _} = run("-", tmp)
    File.rm!(tmp)

    if n == 1 do
      IO.puts("provenance selftest ok")
    else
      IO.puts("provenance selftest FAILED: expected exactly one unsourced identifier, got #{n}")
      System.halt(1)
    end
  end
end

case System.argv() do
  ["--selftest"] ->
    Provenance.selftest()

  [ws, tr] ->
    Provenance.run(ws, tr)

  _ ->
    IO.puts("usage: provenance.exs <workspace|-> <transcript.jsonl> | --selftest")
    System.halt(70)
end
