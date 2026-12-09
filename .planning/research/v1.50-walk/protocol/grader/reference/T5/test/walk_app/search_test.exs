defmodule WalkApp.SearchTest do
  use WalkApp.DataCase, async: false

  alias WalkApp.Content

  setup do
    WalkApp.FakeBackend.reset()
    :ok
  end

  test "a created post is found by search" do
    {:ok, post} = Content.create_post(%{title: "Elixir search", body: "hello", status: "published"})
    assert {:ok, result} = Content.search_posts("elixir")
    assert Enum.map(result.records, & &1.id) == [post.id]
  end

  test "an updated post is found under its new title" do
    {:ok, post} = Content.create_post(%{title: "Old title", body: "x", status: "published"})
    {:ok, _} = Content.update_post(post, %{title: "New title"})
    assert {:ok, %{records: []}} = Content.search_posts("old")
    assert {:ok, %{records: [found]}} = Content.search_posts("new")
    assert found.id == post.id
  end

  test "a deleted post is no longer found" do
    {:ok, post} = Content.create_post(%{title: "Short lived", body: "x", status: "published"})
    {:ok, _} = Content.delete_post(post)
    assert {:ok, %{records: []}} = Content.search_posts("short")
  end

  test "search can be limited to one status" do
    {:ok, _} = Content.create_post(%{title: "Both", body: "x", status: "published"})
    {:ok, _} = Content.create_post(%{title: "Both", body: "x", status: "draft"})
    assert {:ok, %{records: [only]}} = Content.search_posts("both", status: "draft")
    assert only.status == "draft"
  end
end
