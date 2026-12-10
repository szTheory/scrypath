defmodule WalkApp.Content do
  @moduledoc "Ecto CRUD for blog posts, kept in step with Meilisearch via Scrypath."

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
  Searches posts. Options: `:status` ("published" | "draft"), `:order`
  (`:newest` default | `:oldest`), `:page` (keyword, e.g. `[number: 1, size: 5]`).
  """
  def search_posts(text, opts \\ []) do
    order = Keyword.get(opts, :order, :newest)
    dir = if order == :oldest, do: :asc, else: :desc
    page = Keyword.get(opts, :page, number: 1, size: 100)

    search_opts = [sort: [{dir, :inserted_at}], page: page]

    search_opts =
      case Keyword.get(opts, :status) do
        nil -> search_opts
        status -> Keyword.put(search_opts, :filter, status: status)
      end

    with {:ok, result} <- Scrypath.search(Post, text, search_opts) do
      records =
        case dir do
          :desc -> Enum.sort_by(result.records, & &1.inserted_at, {:desc, DateTime})
          :asc -> Enum.sort_by(result.records, & &1.inserted_at, {:asc, DateTime})
        end

      {:ok, %{result | records: records}}
    end
  end

  defp sync({:ok, post} = ok, op) do
    res =
      case op do
        :upsert -> Scrypath.sync_record(Post, post)
        :delete -> Scrypath.delete_record(Post, post)
      end

    case res do
      {:ok, _} -> :ok
      other -> Logger.error("search sync #{op} failed: #{inspect(other)}")
    end

    ok
  end

  defp sync(other, _op), do: other
end
