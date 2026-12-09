defmodule WalkApp.MeiliStub do
  @moduledoc """
  A tiny HTTP server speaking enough of the Meilisearch REST API for tests.

  Scrypath's real Meilisearch backend talks to it over HTTP, so the library's own
  code paths run; only the server is replaced. Requests are recorded in an Agent.
  """
  use Plug.Router

  plug :match
  plug Plug.Parsers, parsers: [:json], json_decoder: Jason, pass: ["*/*"]
  plug :dispatch

  def start(search_hits \\ []) do
    {:ok, agent} = Agent.start_link(fn -> %{requests: [], hits: search_hits} end)
    {:ok, server} = Bandit.start_link(plug: {__MODULE__, agent}, port: 0, ip: :loopback)
    {:ok, {_ip, port}} = ThousandIsland.listener_info(server)
    %{agent: agent, url: "http://127.0.0.1:#{port}"}
  end

  def requests(agent), do: agent |> Agent.get(& &1.requests) |> Enum.reverse()
  def set_hits(agent, hits), do: Agent.update(agent, &%{&1 | hits: hits})

  def init(agent), do: agent

  def call(conn, agent) do
    conn |> Plug.Conn.put_private(:stub_agent, agent) |> super([])
  end

  get "/tasks/:uid" do
    json(conn, %{
      "uid" => String.to_integer(uid),
      "indexUid" => "scrypath_post",
      "status" => "succeeded",
      "type" => "documentAdditionOrUpdate",
      "error" => nil
    })
  end

  post "/indexes/:index/search" do
    record(conn)
    hits = Agent.get(conn.private.stub_agent, & &1.hits)

    body = conn.body_params
    base = %{"hits" => hits, "query" => body["q"], "processingTimeMs" => 1}

    resp =
      if body["page"] || body["hitsPerPage"] do
        per = body["hitsPerPage"] || 20

        Map.merge(base, %{
          "page" => body["page"] || 1,
          "hitsPerPage" => per,
          "totalHits" => length(hits),
          "totalPages" => max(div(length(hits) + per - 1, per), 1)
        })
      else
        Map.merge(base, %{"limit" => 20, "offset" => 0, "estimatedTotalHits" => length(hits)})
      end

    json(conn, resp)
  end

  match _ do
    record(conn)

    conn
    |> Plug.Conn.put_status(202)
    |> json(%{
      "taskUid" => 1,
      "indexUid" => "scrypath_post",
      "status" => "enqueued",
      "type" => "documentAdditionOrUpdate",
      "enqueuedAt" => "2026-01-01T00:00:00Z"
    })
  end

  defp record(conn) do
    entry = {conn.method, conn.request_path, conn.body_params}
    Agent.update(conn.private.stub_agent, &%{&1 | requests: [entry | &1.requests]})
  end

  defp json(conn, body) do
    conn
    |> Plug.Conn.put_resp_content_type("application/json")
    |> Plug.Conn.send_resp(conn.status || 200, Jason.encode!(body))
  end
end
