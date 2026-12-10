# Compares the compiled abstract code of two ebin directories: annotations mapped to 0 and map
# fields sorted (a struct pattern's field order is not stable between two compilations).
[a, b] = System.argv()

defmodule Norm do
  def run({:map, anno, fields}) when is_list(fields),
    do: {:map, anno, fields |> Enum.map(&run/1) |> Enum.sort()}

  def run({:map, anno, expr, fields}) when is_list(fields),
    do: {:map, anno, run(expr), fields |> Enum.map(&run/1) |> Enum.sort()}

  def run(t) when is_tuple(t), do: t |> Tuple.to_list() |> Enum.map(&run/1) |> List.to_tuple()
  def run([h | t]), do: [run(h) | run(t)]
  def run(other), do: other
end

forms = fn dir ->
  for beam <- Path.wildcard(Path.join(dir, "*.beam")), into: %{} do
    {:ok, {mod, [debug_info: {:debug_info_v1, backend, data}]}} =
      :beam_lib.chunks(String.to_charlist(beam), [:debug_info])

    {:ok, fs} = backend.debug_info(:erlang_v1, mod, data, [])
    {mod, fs |> Enum.map(&:erl_parse.map_anno(fn _ -> 0 end, &1)) |> Norm.run()}
  end
end

fa = forms.(a)
fb = forms.(b)
only_a = Map.keys(fa) -- Map.keys(fb)
only_b = Map.keys(fb) -- Map.keys(fa)
changed = for {m, f} <- fa, Map.has_key?(fb, m), fb[m] != f, do: m

IO.puts(
  "modules a=#{map_size(fa)} b=#{map_size(fb)} only-a=#{inspect(only_a)} only-b=#{inspect(only_b)} changed=#{inspect(changed)}"
)

System.halt(
  if only_a == [] and only_b == [] and changed == [] and map_size(fa) > 0, do: 0, else: 1
)
