defmodule WalkApp.Content do
  @moduledoc "Plain Ecto CRUD for blog posts. There is no search in this app yet."

  alias WalkApp.Blog.Post
  alias WalkApp.Repo

  def create_post(attrs) do
    %Post{} |> Post.changeset(attrs) |> Repo.insert()
  end

  def update_post(%Post{} = post, attrs) do
    post |> Post.changeset(attrs) |> Repo.update()
  end

  def delete_post(%Post{} = post), do: Repo.delete(post)

  def list_posts, do: Repo.all(Post)
end
