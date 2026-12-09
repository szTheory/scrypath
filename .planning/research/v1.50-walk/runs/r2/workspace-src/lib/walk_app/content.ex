defmodule WalkApp.Content do
  @moduledoc "Ecto CRUD for blog posts, kept in sync with Meilisearch through Scrypath."

  require Logger

  alias WalkApp.Blog.Post
  alias WalkApp.Repo

  def create_post(attrs) do
    %Post{} |> Post.changeset(attrs) |> Repo.insert() |> sync_upsert()
  end

  def update_post(%Post{} = post, attrs) do
    post |> Post.changeset(attrs) |> Repo.update() |> sync_upsert()
  end

  def delete_post(%Post{} = post) do
    case Repo.delete(post) do
      {:ok, deleted} = ok ->
        log_sync(Scrypath.delete_record(Post, deleted, sync_opts()), :delete, deleted)
        ok

      error ->
        error
    end
  end

  def list_posts, do: Repo.all(Post)

  @doc """
  Searches posts. Options: `:status` ("published" | "draft"), `:order`
  (`:newest` default, or `:oldest`), plus `:page` (`[number: n, size: s]`).
  """
  def search_posts(text, opts \\ []) do
    direction = if Keyword.get(opts, :order, :newest) == :oldest, do: :asc, else: :desc

    search_opts =
      [repo: Repo, sort: [{direction, :inserted_at}]]
      |> put_if(:filter, status_filter(opts[:status]))
      |> put_if(:page, opts[:page])

    Scrypath.search(Post, text, search_opts)
  end

  defp status_filter(nil), do: nil
  defp status_filter(status), do: [status: status]

  defp put_if(kw, _key, nil), do: kw
  defp put_if(kw, key, value), do: Keyword.put(kw, key, value)

  defp sync_upsert({:ok, post} = ok) do
    log_sync(Scrypath.sync_record(Post, post, sync_opts()), :upsert, post)
    ok
  end

  defp sync_upsert(error), do: error

  defp log_sync({:ok, _}, _, _), do: :ok

  defp log_sync({:error, reason}, op, post) do
    Logger.warning("search #{op} failed for post #{post.id}: #{inspect(reason)}")
  end

  defp sync_opts,
    do: [sync_mode: Application.get_env(:walk_app, :search_sync_mode, :oban), repo: Repo]
end
