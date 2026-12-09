defmodule WalkApp.Repo do
  use Ecto.Repo,
    otp_app: :walk_app,
    adapter: Ecto.Adapters.Postgres
end
