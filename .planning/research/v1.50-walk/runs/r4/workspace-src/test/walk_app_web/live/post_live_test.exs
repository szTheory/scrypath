defmodule WalkAppWeb.PostLiveTest do
  use WalkAppWeb.ConnCase, async: true
  import Phoenix.LiveViewTest

  alias WalkApp.Content

  setup do
    posts =
      for i <- 1..7 do
        {:ok, p} = Content.create_post(%{title: "Elixir #{i}", body: "b", status: "published"})
        p
      end

    ids = Enum.map(posts, & &1.id)

    Req.Test.stub(WalkApp.Meili, fn conn ->
      {:ok, body, conn} = Plug.Conn.read_body(conn)
      req = Jason.decode!(body)
      page = req["page"] || 1
      slice = ids |> Enum.drop((page - 1) * 5) |> Enum.take(5)

      Req.Test.json(conn, %{
        "hits" => Enum.map(slice, &%{"id" => &1}),
        "page" => page,
        "hitsPerPage" => 5,
        "totalHits" => length(ids),
        "totalPages" => 2
      })
    end)

    %{ids: ids}
  end

  test "shows page 1 with total and a next link", %{conn: conn} do
    {:ok, view, html} = live(conn, ~p"/posts?q=elixir")
    assert html =~ "7 matching posts"
    assert has_element?(view, "#posts li", "Elixir 1")
    assert has_element?(view, "#next")
    refute has_element?(view, "#prev")
  end

  test "opening ?page=2 shows page 2 and a previous link", %{conn: conn} do
    {:ok, view, _} = live(conn, ~p"/posts?q=elixir&page=2")
    assert has_element?(view, "#posts li", "Elixir 6")
    refute has_element?(view, "#posts li", "Elixir 1")
    assert has_element?(view, "#prev")
    refute has_element?(view, "#next")
  end
end
