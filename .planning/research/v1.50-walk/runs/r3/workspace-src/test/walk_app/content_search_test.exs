defmodule WalkApp.ContentSearchTest do
  use WalkApp.DataCase, async: true
  use Oban.Testing, repo: WalkApp.Repo

  alias WalkApp.Blog.Post
  alias WalkApp.Content

  setup do
    Req.Test.stub(WalkApp.Meili, WalkApp.MeiliStub.stub())
    :ok
  end

  test "create_post enqueues an upsert job and sends nothing to Meilisearch yet" do
    {:ok, post} = Content.create_post(%{title: "Hello", body: "World", status: "published"})

    assert_enqueued(
      worker: Scrypath.Oban.UpsertWorker,
      args: %{operation: "upsert", schema: Atom.to_string(Post), document_ids: [post.id]}
    )

    refute_received {:meili, _, _, _}
  end

  test "the upsert job sends the document to Meilisearch" do
    {:ok, post} = Content.create_post(%{title: "Hello", body: "World", status: "published"})
    [job] = all_enqueued(worker: Scrypath.Oban.UpsertWorker)
    assert :ok = perform_job(Scrypath.Oban.UpsertWorker, job.args)
    assert_received {:meili, "POST", "/indexes/" <> _, body}
    assert body =~ "Hello"
    assert body =~ Integer.to_string(post.id)
  end

  test "update_post changes the row and enqueues another sync" do
    {:ok, post} = Content.create_post(%{title: "Old", body: "b", status: "draft"})
    {:ok, post} = Content.update_post(post, %{title: "New", status: "published"})
    assert Repo.get!(Post, post.id).title == "New"

    jobs = all_enqueued(worker: Scrypath.Oban.UpsertWorker)
    assert Enum.all?(jobs, &(&1.args["document_ids"] == [post.id]))
    assert jobs != []
  end

  test "delete_post removes the row and enqueues a delete job that reaches Meilisearch" do
    {:ok, post} = Content.create_post(%{title: "Bye", body: "b", status: "draft"})
    {:ok, _} = Content.delete_post(post)
    refute Repo.get(Post, post.id)

    [job] = all_enqueued(worker: Scrypath.Oban.DeleteWorker)
    assert job.args["document_ids"] == [post.id]
    assert :ok = perform_job(Scrypath.Oban.DeleteWorker, job.args)
    assert_received {:meili, "POST", "/indexes/" <> _, _}
  end

  test "search_posts loads the hits from the database in result order" do
    {:ok, a} = Content.create_post(%{title: "Alpha", body: "x", status: "published"})
    {:ok, b} = Content.create_post(%{title: "Beta", body: "x", status: "published"})

    Req.Test.stub(
      WalkApp.Meili,
      WalkApp.MeiliStub.stub(hits: [%{"id" => b.id}, %{"id" => a.id}])
    )

    assert {:ok, result} = Content.search_posts("x", status: "published")
    assert Enum.all?(result.records, &match?(%Post{}, &1))
    assert Enum.sort(Enum.map(result.records, & &1.id)) == Enum.sort([a.id, b.id])

    assert_received {:meili, "POST", "/indexes/" <> _, body}
    assert body =~ "published"
    assert body =~ "inserted_at"
  end

  test "search_posts reports hits for rows missing from the database" do
    Req.Test.stub(WalkApp.Meili, WalkApp.MeiliStub.stub(hits: [%{"id" => 987_654}]))
    assert {:ok, result} = Content.search_posts("ghost")
    assert result.records == []
    assert result.missing_ids == [987_654]
  end

  test "a failing Meilisearch makes the upsert job return an error but keeps the row" do
    {:ok, post} = Content.create_post(%{title: "Hello", body: "World", status: "published"})
    [job] = all_enqueued(worker: Scrypath.Oban.UpsertWorker)
    Req.Test.stub(WalkApp.Meili, fn conn -> Plug.Conn.send_resp(conn, 500, "boom") end)
    assert {:error, _} = perform_job(Scrypath.Oban.UpsertWorker, job.args)
    assert Repo.get!(Post, post.id)
  end
end
