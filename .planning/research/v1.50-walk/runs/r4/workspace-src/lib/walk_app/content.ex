defmodule WalkApp.Content do
  @moduledoc "Blog posts: Ecto CRUD kept in step with Meilisearch through Scrypath."

  alias WalkApp.Blog.Post
  alias WalkApp.Repo

  def create_post(attrs) do
    with {:ok, post} <- %Post{} |> Post.changeset(attrs) |> Repo.insert(),
         {:ok, _} <- Scrypath.sync_record(Post, post, sync_opts()) do
      {:ok, post}
    end
  end

  def update_post(%Post{} = post, attrs) do
    with {:ok, post} <- post |> Post.changeset(attrs) |> Repo.update(),
         {:ok, _} <- Scrypath.sync_record(Post, post, sync_opts()) do
      {:ok, post}
    end
  end

  def delete_post(%Post{} = post) do
    with {:ok, post} <- Repo.delete(post),
         {:ok, _} <- Scrypath.delete_record(Post, post, sync_opts()) do
      {:ok, post}
    end
  end

  def list_posts, do: Repo.all(Post)

  @doc """
  Searches posts. Options: `:status` ("published" | "draft"), `:order`
  (`:newest` default | `:oldest`), `:page` (Scrypath page opts).
  """
  def search_posts(text, opts \\ []) do
    order = if Keyword.get(opts, :order, :newest) == :oldest, do: :asc, else: :desc

    search_opts =
      [repo: Repo, sort: [{order, :inserted_at}]]
      |> put_filter(opts[:status])
      |> put_page(opts[:page])

    Scrypath.search(Post, text, search_opts)
  end

  defp put_filter(o, nil), do: o
  defp put_filter(o, status), do: Keyword.put(o, :filter, status: status)
  defp put_page(o, nil), do: o
  defp put_page(o, page), do: Keyword.put(o, :page, page)

  # sync_mode (:oban) and queue come from the :scrypath defaults in config/runtime.exs
  defp sync_opts, do: []
end
