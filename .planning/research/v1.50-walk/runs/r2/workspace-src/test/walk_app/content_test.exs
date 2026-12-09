defmodule WalkApp.ContentTest do
  use WalkApp.DataCase, async: false
  use Oban.Testing, repo: WalkApp.Repo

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
        meilisearch_api_key: "test-key",
        repo: WalkApp.Repo,
        sync_mode: :oban,
        oban: Oban,
        oban_queue: :search_sync
      )
    )

    on_exit(fn -> Application.put_env(:scrypath, :defaults, original) end)
    {:ok, stub: stub}
  end

  defp drain, do: Oban.drain_queue(queue: :search_sync)

  defp doc_writes(stub) do
    stub.agent
    |> MeiliStub.requests()
    |> Enum.filter(fn {m, p, _} -> p =~ "/documents" and m in ["POST", "PUT", "DELETE"] end)
  end

  test "create, update, delete and list posts" do
    {:ok, post} = Content.create_post(%{title: "Hello", body: "World", status: "published"})
    assert [%{id: id}] = Content.list_posts()
    assert id == post.id

    {:ok, post} = Content.update_post(post, %{title: "Hello again"})
    assert post.title == "Hello again"

    {:ok, _} = Content.delete_post(post)
    assert Content.list_posts() == []
  end

  test "creating a post enqueues a search job that sends the document", %{stub: stub} do
    {:ok, post} = Content.create_post(%{title: "Hello", body: "World", status: "published"})
    assert [job] = all_enqueued(queue: :search_sync)
    assert inspect(job.args, charlists: :as_lists) =~ "[#{post.id}]"

    assert %{success: 1, failure: 0} = drain()
    assert [{_, _, docs}] = doc_writes(stub)
    assert [%{"title" => "Hello", "status" => "published"}] = List.wrap(docs["_json"] || docs)
  end

  test "updating a post sends the changed document", %{stub: stub} do
    {:ok, post} = Content.create_post(%{title: "Hello", body: "World", status: "draft"})
    drain()
    {:ok, _} = Content.update_post(post, %{title: "Renamed", status: "published"})
    assert %{success: 1} = drain()

    {_, _, docs} = stub |> doc_writes() |> List.last()
    assert [%{"title" => "Renamed", "status" => "published"}] = List.wrap(docs["_json"] || docs)
  end

  test "deleting a post sends a delete for its id", %{stub: stub} do
    {:ok, post} = Content.create_post(%{title: "Bye", body: "x", status: "published"})
    drain()
    {:ok, _} = Content.delete_post(post)
    assert %{success: 1} = drain()

    assert {"POST", path, body} = stub |> doc_writes() |> List.last()
    assert path =~ "delete"
    assert inspect(body, charlists: :as_lists) =~ "[#{post.id}]"
  end

  test "search_posts returns database records in result order and sends filter and sort",
       %{stub: stub} do
    {:ok, older} = Content.create_post(%{title: "Elixir a", body: "x", status: "published"})
    {:ok, newer} = Content.create_post(%{title: "Elixir b", body: "x", status: "published"})

    MeiliStub.set_hits(stub.agent, [
      %{"id" => newer.id, "title" => "stale title"},
      %{"id" => older.id, "title" => "Elixir a"}
    ])

    assert {:ok, result} = Content.search_posts("elixir", status: "published", order: :newest)
    assert Enum.map(result.records, & &1.id) == [newer.id, older.id]
    assert [%WalkApp.Blog.Post{title: "Elixir b"} | _] = result.records

    {"POST", _, body} = stub.agent |> MeiliStub.requests() |> List.last()
    assert body["q"] == "elixir"
    assert inspect(body["filter"]) =~ "published"
    assert inspect(body["sort"]) =~ "inserted_at:desc"
  end

  test "search_posts :oldest sorts ascending", %{stub: stub} do
    assert {:ok, _} = Content.search_posts("x", order: :oldest)
    {"POST", _, body} = stub.agent |> MeiliStub.requests() |> List.last()
    assert inspect(body["sort"]) =~ "inserted_at:asc"
  end
end
