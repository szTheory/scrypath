defmodule WalkApp.Blog.Post do
  use Ecto.Schema
  import Ecto.Changeset

  use Scrypath,
    fields: [:title, :body, :status, :inserted_at],
    filterable: [:status],
    sortable: [:inserted_at],
    settings: %{
      searchable_attributes: ["title", "body"],
      # sort first so :newest/:oldest are strict orders, not tie-breakers after relevance
      ranking_rules: [:sort, :words, :typo, :proximity, :attribute, :exactness]
    }

  schema "posts" do
    field :title, :string
    field :body, :string
    field :status, :string, default: "draft"

    timestamps(type: :utc_datetime_usec)
  end

  def changeset(post, attrs) do
    post
    |> cast(attrs, [:title, :body, :status])
    |> validate_required([:title, :status])
  end
end
