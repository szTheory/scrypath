defmodule WalkApp.FakeBackend do
  @moduledoc "In-memory stand-in for the search server, plugged in under Scrypath so tests still run Scrypath's own code paths."
  @behaviour Scrypath.Backend
  use Agent

  def start_link(_opts \\ []), do: Agent.start_link(fn -> %{} end, name: __MODULE__)
  def reset, do: Agent.update(__MODULE__, fn _ -> %{} end)

  @impl true
  def name, do: :fake

  @impl true
  def index_name(_schema, _opts), do: "fake_posts"

  @impl true
  def upsert_documents(_schema, docs, _opts) do
    Agent.update(__MODULE__, fn state -> Enum.reduce(docs, state, &Map.put(&2, &1.id, &1.data)) end)
    {:ok, %{}}
  end

  @impl true
  def delete_documents(_schema, ids, _opts) do
    Agent.update(__MODULE__, &Map.drop(&1, ids))
    {:ok, %{}}
  end

  @impl true
  def search(_schema, query, _opts) do
    hits =
      __MODULE__
      |> Agent.get(& &1)
      |> Enum.filter(fn {_id, data} -> matches?(data, query) end)
      |> Enum.map(fn {id, data} -> data |> stringify() |> Map.put("id", id) end)

    {:ok, %{"hits" => hits, "estimatedTotalHits" => length(hits)}}
  end

  @impl true
  def search_facet_values(_schema, _facet, _text, _query_opts, _opts), do: {:ok, %{"facetHits" => []}}

  defp matches?(data, query) do
    text = String.downcase(query.text || "")
    haystack = String.downcase("#{get(data, :title)} #{get(data, :body)}")
    status_ok = Enum.all?(query.filter || [], fn {key, value} -> get(data, key) == value end)
    status_ok and String.contains?(haystack, text)
  end

  defp get(data, key), do: Map.get(data, key) || Map.get(data, to_string(key))
  defp stringify(data), do: Map.new(data, fn {k, v} -> {to_string(k), v} end)
end
