defmodule WalkApp.Content do
  @moduledoc "Blog content. Every write is followed by a search sync; reads go through search."

  alias WalkApp.Blog.Post
  alias WalkApp.Repo

  def create_post(attrs) do
    with {:ok, post} <- %Post{} |> Post.changeset(attrs) |> Repo.insert(),
         {:ok, _sync} <- sync(post) do
      {:ok, post}
    end
  end

  def update_post(%Post{} = post, attrs) do
    with {:ok, post} <- post |> Post.changeset(attrs) |> Repo.update(),
         {:ok, _sync} <- sync(post) do
      {:ok, post}
    end
  end

  def delete_post(%Post{} = post) do
    with {:ok, post} <- Repo.delete(post),
         {:ok, _sync} <- Scrypath.delete_record(Post, post, search_opts()) do
      {:ok, post}
    end
  end

  def list_posts, do: Repo.all(Post)

  def search_posts(text, opts \\ []) do
    filter =
      case Keyword.get(opts, :status) do
        nil -> []
        status -> [filter: [status: status]]
      end

    direction = if Keyword.get(opts, :order, :newest) == :newest, do: :desc, else: :asc
    paging = if opts[:page], do: [page: opts[:page]], else: []

    Scrypath.search(
      Post,
      text,
      [backend: backend(), repo: Repo, sort: [{direction, :inserted_at}]] ++ filter ++ paging
    )
  end

  defp backend, do: Application.get_env(:walk_app, :search_backend, Scrypath.Meilisearch)

  defp sync(post), do: Scrypath.sync_record(Post, post, search_opts())

  defp search_opts, do: [backend: backend(), sync_mode: :oban, oban_queue: :scrypath, repo: Repo]
end
