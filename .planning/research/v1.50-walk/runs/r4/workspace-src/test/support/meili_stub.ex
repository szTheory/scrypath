defmodule WalkApp.MeiliStub do
  @moduledoc "Offline stand-in for the Meilisearch HTTP server (Req.Test plug)."

  def stub(opts \\ []) do
    test = self()
    hits = Keyword.get(opts, :hits, [])

    fn conn ->
      body = conn |> Req.Test.raw_body() |> IO.iodata_to_binary()
      send(test, {:meili, conn.method, conn.request_path, body})

      case {conn.method, conn.path_info} do
        {"GET", ["tasks", uid]} ->
          Req.Test.json(conn, %{"uid" => String.to_integer(uid), "status" => "succeeded"})

        {"POST", ["indexes", _, "documents" | _]} ->
          Req.Test.json(conn, %{"taskUid" => 1, "status" => "enqueued"})

        {"POST", ["indexes", _, "search"]} ->
          Req.Test.json(conn, %{
            "hits" => hits,
            "page" => 1,
            "hitsPerPage" => 20,
            "totalHits" => length(hits)
          })

        other ->
          raise "unstubbed Meilisearch call: #{inspect(other)}"
      end
    end
  end
end
