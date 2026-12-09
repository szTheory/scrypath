# This file is responsible for configuring your application
# and its dependencies with the aid of the Config module.
#
# This configuration file is loaded before any dependency and
# is restricted to this project.

# General application configuration
import Config

config :walk_app,
  ecto_repos: [WalkApp.Repo],
  generators: [timestamp_type: :utc_datetime]

config :walk_app, Oban,
  engine: Oban.Engines.Basic,
  repo: WalkApp.Repo,
  queues: [search_sync: 5],
  # keep finished jobs for a week so failed sync work can be inspected
  plugins: [{Oban.Plugins.Pruner, max_age: 60 * 60 * 24 * 7}]

# Configure the endpoint
config :walk_app, WalkAppWeb.Endpoint,
  url: [host: "localhost"],
  adapter: Bandit.PhoenixAdapter,
  render_errors: [
    formats: [html: WalkAppWeb.ErrorHTML, json: WalkAppWeb.ErrorJSON],
    layout: false
  ],
  pubsub_server: WalkApp.PubSub,
  live_view: [signing_salt: "22MTsYqp"]

# Configure LiveView
config :phoenix_live_view,
  # the attribute set on all root tags. Used for Phoenix.LiveView.ColocatedCSS.
  root_tag_attribute: "phx-r"

# Configure Elixir's Logger
config :logger, :default_formatter,
  format: "$time $metadata[$level] $message\n",
  metadata: [:request_id]

# Use Jason for JSON parsing in Phoenix
config :phoenix, :json_library, Jason

# Import environment specific config. This must remain at the bottom
# of this file so it overrides the configuration defined above.
import_config "#{config_env()}.exs"
