defmodule WalkApp.ContentTest do
  use WalkApp.DataCase, async: true
  use Oban.Testing, repo: WalkApp.Repo

  alias WalkApp.Blog.Post
  alias WalkApp.Content

  setup do
    Req.Test.stub(WalkApp.Meili, WalkApp.MeiliStub.stub())
    :ok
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

  test "creating a post enqueues an upsert job and the worker sends the document" do
    {:ok, post} = Content.create_post(%{title: "Hello", body: "World", status: "published"})

    assert_enqueued(
      worker: Scrypath.Oban.UpsertWorker,
      args: %{operation: "upsert", schema: Atom.to_string(Post), document_ids: [post.id]}
    )

    refute_received {:meili, _, _, _}

    [job] = all_enqueued(worker: Scrypath.Oban.UpsertWorker)
    assert :ok = perform_job(Scrypath.Oban.UpsertWorker, job.args)
    assert_received {:meili, "POST", "/indexes/" <> _, body}
    assert body =~ "Hello"
  end

  test "updating a post enqueues a job whose document carries the new title" do
    {:ok, post} = Content.create_post(%{title: "Old", body: "b", status: "draft"})
    {:ok, post} = Content.update_post(post, %{title: "Brand new title"})

    jobs = all_enqueued(worker: Scrypath.Oban.UpsertWorker)
    assert jobs != []
    for job <- jobs, do: assert(:ok = perform_job(Scrypath.Oban.UpsertWorker, job.args))
    assert_received {:meili, "POST", "/indexes/" <> _, body}
    assert body =~ "Brand new title"
    assert post.title == "Brand new title"
  end

  test "deleting a post enqueues a delete job and the worker sends the delete" do
    {:ok, post} = Content.create_post(%{title: "Bye", body: "b", status: "published"})
    {:ok, _} = Content.delete_post(post)

    assert_enqueued(
      worker: Scrypath.Oban.DeleteWorker,
      args: %{operation: "delete", schema: Atom.to_string(Post), document_ids: [post.id]}
    )

    [job] = all_enqueued(worker: Scrypath.Oban.DeleteWorker)
    assert :ok = perform_job(Scrypath.Oban.DeleteWorker, job.args)
    assert_received {:meili, "POST", "/indexes/" <> _, _}
    assert Content.list_posts() == []
  end

  test "search_posts loads the hit records from the database in hit order" do
    {:ok, a} = Content.create_post(%{title: "First", body: "b", status: "published"})
    {:ok, b} = Content.create_post(%{title: "Second", body: "b", status: "published"})

    Req.Test.stub(
      WalkApp.Meili,
      WalkApp.MeiliStub.stub(hits: [%{"id" => b.id}, %{"id" => a.id}])
    )

    assert {:ok, result} = Content.search_posts("anything", status: "published")
    assert [%Post{title: "Second"}, %Post{title: "First"}] = result.records
    assert_received {:meili, "POST", path, body}
    assert String.ends_with?(path, "/search")
    assert body =~ "published"
    assert body =~ "inserted_at"
  end

  test "search_posts reports hits whose rows no longer exist as missing" do
    Req.Test.stub(WalkApp.Meili, WalkApp.MeiliStub.stub(hits: [%{"id" => 999_999}]))
    assert {:ok, result} = Content.search_posts("ghost")
    assert result.records == []
    assert result.missing_ids == [999_999]
  end

  test "a failing backend makes the worker return an error" do
    {:ok, _} = Content.create_post(%{title: "Hello", body: "b", status: "published"})
    [job] = all_enqueued(worker: Scrypath.Oban.UpsertWorker)
    Req.Test.stub(WalkApp.Meili, fn conn -> Plug.Conn.send_resp(conn, 500, "boom") end)
    assert {:error, _} = perform_job(Scrypath.Oban.UpsertWorker, job.args)
  end
end
