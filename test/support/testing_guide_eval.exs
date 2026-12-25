# Run as `mix run --no-start test/support/testing_guide_eval.exs` (MIX_ENV=test) by
# test/release/testing_guide_run_test.exs. It compiles and runs the test code that
# guides/testing-your-app.md prints, in its own OS process, with no network and no Meilisearch.
#
# The harness is a closed list. Anything else the guide's code needs has to be in the guide:
#
#   1. the runtime config, schema and context are read from guides/golden-path.md;
#   2. the repo `MyApp.Repo`, the `posts` and `oban_jobs` tables are defined here, on SQLite
#      (the guide uses `MyApp.Repo` and never says what database sits behind it);
#   3. `MyApp.DataCase` is defined here as `mix phx.gen` writes it (an Ecto sandbox checkout);
#   4. Oban is started with the options its host app's `application.ex` would add (repo, and the
#      SQLite engine, with queues and plugins off) on top of the `config :my_app, Oban` fence;
#   5. ExUnit runs with the `:integration` tag excluded and one test module at a time, because
#      the SQLite file allows one writer;
#   6. the summary is printed and the process halts with exit 0 (no failure) or 1.
#
# No guide code is edited: the namespace `MyApp` is used as written, so there is no renaming. The
# path of the guide comes from TESTING_GUIDE_PATH, so a planted copy can stand in for it. This
# script never nests ExUnit.run inside a test.

Code.require_file("guides.ex", __DIR__)
Code.require_file("oban_sqlite_migration.ex", __DIR__)

alias Ecto.Adapters.SQL
alias Scrypath.TestSupport.Guides

guide = System.get_env("TESTING_GUIDE_PATH", "guides/testing-your-app.md")
golden = "guides/golden-path.md"

# Loading first keeps the configuration below from being replaced by the application file.
case Application.load(:scrypath) do
  :ok -> :ok
  {:error, {:already_loaded, :scrypath}} -> :ok
end

guide
|> Guides.fence!("config :my_app, Oban")
|> then(&Config.Reader.eval!("testing-guide-config.exs", &1, env: :test))
|> Application.put_all_env()

# Runtime config loads after test config. Check the stub before any request can run.
test_defaults = Application.fetch_env!(:scrypath, :defaults)

golden
|> Guides.fence!("config :scrypath")
|> then(&Config.Reader.eval!("runtime.exs", &1, env: :test))
|> Application.put_all_env()

defaults = Application.fetch_env!(:scrypath, :defaults)

if defaults != test_defaults or defaults[:meilisearch_api_key] != nil do
  raise "runtime config replaced the test endpoint or introduced a key"
end

{:ok, _apps} = Application.ensure_all_started([:req, :plug, :ecto_sql, :ecto_sqlite3, :oban])

defmodule MyApp.Repo do
  use Ecto.Repo, otp_app: :scrypath, adapter: Ecto.Adapters.SQLite3
end

database =
  Path.join(System.tmp_dir!(), "scrypath-testing-guide-#{System.unique_integer([:positive])}.db")

{:ok, _repo} =
  MyApp.Repo.start_link(
    database: database,
    pool: SQL.Sandbox,
    pool_size: 2,
    journal_mode: :wal,
    busy_timeout: 5_000,
    log: false
  )

SQL.query!(
  MyApp.Repo,
  """
  CREATE TABLE posts (
    id INTEGER PRIMARY KEY,
    title TEXT,
    body TEXT,
    status TEXT,
    inserted_at TEXT,
    updated_at TEXT
  )
  """,
  []
)

:ok = Ecto.Migrator.up(MyApp.Repo, 1, Scrypath.TestSupport.ObanSQLiteMigration, log: false)

oban_options =
  :my_app
  |> Application.fetch_env!(Oban)
  |> Keyword.merge(
    repo: MyApp.Repo,
    engine: Oban.Engines.Lite,
    notifier: Oban.Notifiers.PG,
    queues: false,
    plugins: false
  )

{:ok, _oban} = Oban.start_link(oban_options)

SQL.Sandbox.mode(MyApp.Repo, :manual)

defmodule MyApp.DataCase do
  use ExUnit.CaseTemplate

  setup tags do
    pid = SQL.Sandbox.start_owner!(MyApp.Repo, shared: not tags[:async])
    on_exit(fn -> SQL.Sandbox.stop_owner(pid) end)
    :ok
  end
end

golden |> Guides.fence!("use Scrypath,") |> Guides.compile!("MyApp")
golden |> Guides.fence!("defmodule MyApp.Content do") |> Guides.compile!("MyApp")
guide |> Guides.fence!("defmodule MyApp.MeiliStub do") |> Guides.compile!("MyApp")

ExUnit.start(
  autorun: false,
  trace: true,
  max_cases: 1,
  exclude: [:integration],
  colors: [enabled: false]
)

for source <- Guides.fences(guide, "use MyApp.DataCase") do
  Guides.compile!(source, "MyApp")
end

summary = ExUnit.run()

Enum.each(["", "-wal", "-shm"], &File.rm("#{database}#{&1}"))

System.halt(if summary.failures == 0 and summary.total > 0, do: 0, else: 1)
