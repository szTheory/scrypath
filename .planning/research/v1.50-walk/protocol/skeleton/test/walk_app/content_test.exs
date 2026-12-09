defmodule WalkApp.ContentTest do
  use WalkApp.DataCase, async: true

  alias WalkApp.Content

  test "create, update, delete and list posts" do
    {:ok, post} = Content.create_post(%{title: "Hello", body: "World", status: "published"})
    assert [%{id: id}] = Content.list_posts()
    assert id == post.id

    {:ok, post} = Content.update_post(post, %{title: "Hello again"})
    assert post.title == "Hello again"

    {:ok, _} = Content.delete_post(post)
    assert Content.list_posts() == []
  end
end
