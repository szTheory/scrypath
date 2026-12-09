defmodule WalkApp.Content do
  @moduledoc "Ecto CRUD and Meilisearch search for blog posts."

  require Logger

  alias WalkApp.Blog.Post
  alias WalkApp.Repo

  def create_post(attrs) do
    %Post{} |> Post.changeset(attrs) |> Repo.insert() |> sync(:upsert)
  end

  def update_post(%Post{} = post, attrs) do
    post |> Post.changeset(attrs) |> Repo.update() |> sync(:upsert)
  end

  def delete_post(%Post{} = post), do: post |> Repo.delete() |> sync(:delete)

  def list_posts, do: Repo.all(Post)

  @doc """
  Searches posts. Options:

    * `:status` - "published" or "draft"; all statuses when absent
    * `:order` - `:newest` (default) or `:oldest`
    * `:page` - passed to Scrypath

  Returns `{:ok, result}`; `result.records` are `%Post{}` loaded from the database.
  """
  def search_posts(text, opts \\ []) do
    {status, opts} = Keyword.pop(opts, :status)
    {order, opts} = Keyword.pop(opts, :order, :newest)

    opts = Keyword.put(opts, :sort, [{if(order == :oldest, do: :asc, else: :desc), :inserted_at}])
    opts = if status, do: Keyword.put(opts, :filter, status: status), else: opts

    Scrypath.search(Post, text, opts)
  end

  # Runs after the database write has committed and only enqueues an Oban job (queue :scrypath). Search is eventually consistent;
  # a failed sync is logged and the database result is still returned.
  defp sync({:ok, post} = result, op) do
    outcome =
      case op do
        :upsert -> Scrypath.sync_record(Post, post, sync_mode: :oban, repo: Repo)
        :delete -> Scrypath.delete_record(Post, post, sync_mode: :oban, repo: Repo)
      end

    case outcome do
      {:ok, _} ->
        :ok

      {:error, reason} ->
        Logger.error("search sync failed for post #{post.id}: #{inspect(reason)}")
    end

    result
  end

  defp sync(other, _op), do: other
end
