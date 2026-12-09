defmodule WalkAppWeb.PostSearchLiveTest do
  use WalkAppWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  # No Meilisearch is running in tests: the page must still render, with the error shown.
  test "renders the search page with q and page from the URL", %{conn: conn} do
    {:ok, view, html} = live(conn, ~p"/posts?q=elixir&page=2")
    assert html =~ "Posts"
    assert has_element?(view, "#search-form input[name=q][value=elixir]")
    assert has_element?(view, "#total")
  end

  test "submitting the form patches the URL", %{conn: conn} do
    {:ok, view, _} = live(conn, ~p"/posts")
    view |> form("#search-form", %{q: "hello world"}) |> render_submit()
    assert_patch(view, "/posts?q=hello+world")
  end
end
