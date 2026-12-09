defmodule WalkApp.Repo.Migrations.CreatePosts do
  use Ecto.Migration

  def change do
    create table(:posts) do
      add :title, :string, null: false
      add :body, :text
      add :status, :string, null: false, default: "draft"

      timestamps(type: :utc_datetime_usec)
    end
  end
end
