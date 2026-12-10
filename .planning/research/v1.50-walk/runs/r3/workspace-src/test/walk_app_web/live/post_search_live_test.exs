defmodule WalkAppWeb.PostSearchLiveTest do
  use WalkAppWeb.ConnCase
  import Phoenix.LiveViewTest

  alias WalkApp.Content

  test "shows page 2 of the search and total from the URL", %{conn: conn} do
    posts =
      for i <- 1..7 do
        {:ok, p} = Content.create_post(%{title: "Post #{i}", body: "elixir", status: "published"})
        p
      end

    hits = for p <- Enum.drop(posts, 5), do: %{"id" => p.id}

    Req.Test.stub(WalkApp.Meili, fn conn ->
      Req.Test.json(conn, %{
        "hits" => hits,
        "page" => 2,
        "hitsPerPage" => 5,
        "totalHits" => 7,
        "totalPages" => 2
      })
    end)

    {:ok, view, html} = live(conn, ~p"/posts?q=elixir&page=2")
    assert html =~ "7 posts found"
    assert html =~ "Post 6"
    assert has_element?(view, "#prev")
    refute has_element?(view, "#next")
  end
end
