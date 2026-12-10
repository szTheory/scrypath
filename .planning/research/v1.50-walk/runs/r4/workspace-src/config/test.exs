import Config

# Configure your database
#
# The MIX_TEST_PARTITION environment variable can be used
# to provide built-in test partitioning in CI environment.
# Run `mix help test` for more information.
config :walk_app, WalkApp.Repo,
  username: "postgres",
  password: "postgres",
  hostname: System.get_env("WALK_DB_HOST", "postgres"),
  database: "walk_app_test#{System.get_env("MIX_TEST_PARTITION")}",
  pool: Ecto.Adapters.SQL.Sandbox,
  pool_size: System.schedulers_online() * 2

# We don't run a server during test. If one is required,
# you can enable the server option below.
config :walk_app, WalkAppWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: 4002],
  secret_key_base: "S/xOqJEA/ZYw6NcjAHaWXcgWlR0rXxbKY8VR4OIZO/aUeveT8Mz7HYslOLFB+b8J",
  server: false

# Print only warnings and errors during test
config :logger, level: :warning

# Initialize plugs at runtime for faster test compilation
config :phoenix, :plug_init_mode, :runtime

# Enable helpful, but potentially expensive runtime checks
config :phoenix_live_view,
  enable_expensive_runtime_checks: true

# Sort query params output of verified routes for robust url comparisons
config :phoenix,
  sort_verified_routes_query_params: true

# No Meilisearch server in tests: Scrypath's HTTP calls go to a Req.Test stub
# (test/support/meili_stub.ex); Oban stores jobs and runs none of them.
config :scrypath, :defaults,
  backend: Scrypath.Meilisearch,
  meilisearch_url: "http://meili.test:7700",
  repo: WalkApp.Repo,
  sync_mode: :oban,
  oban_queue: :scrypath_sync,
  inline_poll_interval: 1,
  req_options: [plug: {Req.Test, WalkApp.Meili}, retry: false]

config :walk_app, Oban, testing: :manual
