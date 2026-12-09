defmodule WalkApp.ContentTest do
  # Oban runs with `testing: :manual` (config/test.exs): sync jobs are enqueued through
  # Scrypath's real :oban path into oban_jobs, but nothing talks to Meilisearch.
  use WalkApp.DataCase, async: true
  use Oban.Testing, repo: WalkApp.Repo

  alias WalkApp.Content

  @attrs %{title: "Hello", body: "World", status: "published"}

  defp scrypath_jobs, do: all_enqueued(queue: :scrypath)

  test "create_post/1 stores the post and enqueues a search sync job" do
    assert {:ok, post} = Content.create_post(@attrs)
    assert [%{id: id}] = Content.list_posts()
    assert id == post.id
    assert [job] = scrypath_jobs()
    assert job.state == "available"
    assert post.id in Enum.flat_map(scrypath_jobs(), &List.wrap(job_ids(&1)))
  end

  test "create_post/1 with invalid data enqueues nothing" do
    assert {:error, %Ecto.Changeset{}} = Content.create_post(%{body: "no title"})
    assert scrypath_jobs() == []
  end

  test "update_post/2 updates the row and enqueues another sync job" do
    {:ok, post} = Content.create_post(@attrs)
    assert {:ok, updated} = Content.update_post(post, %{title: "Changed", status: "draft"})
    assert updated.title == "Changed"
    assert Repo.get!(WalkApp.Blog.Post, post.id).status == "draft"
    assert length(scrypath_jobs()) >= 1
  end

  test "delete_post/1 removes the row and enqueues a delete job" do
    {:ok, post} = Content.create_post(@attrs)
    before = length(scrypath_jobs())
    assert {:ok, _} = Content.delete_post(post)
    assert Content.list_posts() == []
    assert length(scrypath_jobs()) > before
  end

  test "search_posts/2 goes through Scrypath and reports an error when Meilisearch is down" do
    assert {:error, _reason} =
             Content.search_posts("hello",
               status: "published",
               order: :oldest,
               meilisearch_url: "http://127.0.0.1:1"
             )
  end

  defp job_ids(job), do: job.args |> Map.values() |> List.flatten()
end
