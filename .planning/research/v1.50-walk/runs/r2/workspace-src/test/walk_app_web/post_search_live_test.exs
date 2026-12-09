defmodule WalkAppWeb.PostSearchLiveTest do
  use WalkAppWeb.ConnCase, async: false

  import Phoenix.LiveViewTest
  alias WalkApp.{Content, MeiliStub}

  setup do
    stub = MeiliStub.start()
    original = Application.get_env(:scrypath, :defaults)

    Application.put_env(
      :scrypath,
      :defaults,
      Keyword.merge(original || [],
        backend: Scrypath.Meilisearch,
        meilisearch_url: stub.url,
        meilisearch_api_key: "k",
        repo: WalkApp.Repo
      )
    )

    on_exit(fn -> Application.put_env(:scrypath, :defaults, original) end)
    {:ok, stub: stub}
  end

  test "url params drive the search, only published and the total is shown", %{
    conn: conn,
    stub: stub
  } do
    {:ok, post} = Content.create_post(%{title: "Elixir page", body: "b", status: "published"})
    MeiliStub.set_hits(stub.agent, [%{"id" => post.id}])

    {:ok, _view, html} = live(conn, ~p"/posts?q=elixir&page=1")
    assert html =~ "Elixir page"
    assert html =~ "1 matching posts"

    {"POST", _, body} = stub.agent |> MeiliStub.requests() |> List.last()
    assert body["q"] == "elixir"
    assert inspect(body["filter"]) =~ "published"
  end
end
