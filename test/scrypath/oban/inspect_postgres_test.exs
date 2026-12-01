defmodule Scrypath.ObanInspectPostgresTest.Repo do
  @moduledoc false
  use Ecto.Repo, otp_app: :scrypath, adapter: Ecto.Adapters.Postgres

  # Same server and the same throwaway database as the other Postgres suite.
  @impl true
  def init(type, config), do: Scrypath.TestSupport.PostgresRepo.init(type, config)

  # A guard like the tenant guards host apps write: a query Oban did not mark is rejected.
  @impl true
  def prepare_query(_operation, query, options) do
    if options[:oban] || options[:schema_migration] do
      {query, options}
    else
      raise "query rejected: it is not marked as an Oban query"
    end
  end
end

defmodule Scrypath.ObanInspectPostgresTest.Migration do
  @moduledoc false
  use Ecto.Migration

  def up, do: Oban.Migrations.up(prefix: "jobs")
  def down, do: Oban.Migrations.down(prefix: "jobs")
end

defmodule Scrypath.ObanInspectPostgresTest.Oban do
  @moduledoc false
  use Oban, otp_app: :scrypath
end

defmodule Scrypath.ObanInspectPostgresTest do
  # Oban on Postgres under a non-default prefix: the reader has to take the prefix and the
  # repo from the running instance.
  use ExUnit.Case, async: false

  # Excluded unless SCRYPATH_POSTGRES_URL is set (see test/test_helper.exs).
  @moduletag :postgres

  alias Scrypath.ObanInspectPostgresTest.Migration
  alias Scrypath.ObanInspectPostgresTest.Repo
  alias Scrypath.Operator.FailedWork

  @oban Scrypath.ObanInspectPostgresTest.Oban
  @index "tenant_searchable_post"

  defmodule MeilisearchClient do
    def tasks(_filters, _config), do: {:ok, %{results: []}}
  end

  setup_all do
    adapter = Repo.__adapter__()
    config = Repo.config()

    {:ok, _apps} = Application.ensure_all_started(:ecto_sql)
    {:ok, _apps} = Application.ensure_all_started(:postgrex)

    _ = adapter.storage_down(config)

    case adapter.storage_up(config) do
      :ok -> :ok
      {:error, :already_up} -> :ok
    end

    start_supervised!(Repo)

    :ok = Ecto.Migrator.up(Repo, 1, Migration, log: false)
    :ok = Ecto.Adapters.SQL.Sandbox.mode(Repo, :manual)

    start_supervised!(
      {@oban,
       repo: Repo,
       prefix: "jobs",
       testing: :manual,
       notifier: Oban.Notifiers.PG,
       queues: false,
       plugins: false}
    )

    :ok
  end

  setup do
    :ok = Ecto.Adapters.SQL.Sandbox.checkout(Repo)
    Ecto.Adapters.SQL.Sandbox.mode(Repo, {:shared, self()})
    :ok
  end

  test "the repo rejects a query Oban did not mark" do
    assert_raise RuntimeError, ~r/not marked as an Oban query/, fn ->
      Repo.all(Oban.Job, prefix: "jobs")
    end
  end

  test "returns a discarded upsert job from the prefixed table" do
    job = insert_job!(state: "discarded")
    id = job.id

    assert {:ok, [%FailedWork{id: ^id, source: :oban, state: :failed, retryable?: true}]} =
             Scrypath.failed_sync_work(SearchablePost, opts())

    assert {:ok, status} = Scrypath.sync_status(SearchablePost, opts())
    assert status.queue.observed? == true
    assert [%{id: ^id}] = status.queue.failed
  end

  test "reads pending, retrying and completed jobs on Postgres" do
    available = insert_job!(state: "available")
    retryable = insert_job!(state: "retryable")
    completed = insert_job!(state: "completed", completed_at: ~U[2026-11-30 09:00:00.000000Z])

    assert {:ok, status} = Scrypath.sync_status(SearchablePost, opts())
    assert Enum.map(status.queue.pending, & &1.id) == [available.id]
    assert Enum.map(status.queue.retrying, & &1.id) == [retryable.id]

    completed_id = completed.id
    assert %{id: ^completed_id} = status.queue.last_succeeded
  end

  test "a missing table is a read error carrying the Postgres code" do
    Repo.query!("DROP TABLE jobs.oban_jobs")

    assert {:error,
            {:oban_queue_read_failed, %{exception: Postgrex.Error, code: :undefined_table}}} =
             Scrypath.sync_status(SearchablePost, opts())
  end

  test "a cancelled statement is reported as a timeout" do
    insert_job!(state: "scheduled")

    # A view that sleeps makes the read outlast a short statement timeout. Both the view
    # and the setting are rolled back with the test's transaction.
    Repo.query!("ALTER TABLE jobs.oban_jobs RENAME TO oban_jobs_slow")

    Repo.query!(
      "CREATE VIEW jobs.oban_jobs AS " <>
        "SELECT * FROM jobs.oban_jobs_slow WHERE (SELECT true FROM pg_sleep(1))"
    )

    Repo.query!("SET LOCAL statement_timeout = 50")

    assert {:error, {:oban_queue_read_failed, %{exception: Postgrex.Error, code: :timeout}}} =
             Scrypath.sync_status(SearchablePost, opts())
  end

  defp opts do
    [
      backend: Scrypath.Meilisearch,
      sync_mode: :oban,
      index_prefix: "tenant",
      meilisearch_url: "http://localhost:7700",
      meilisearch_client: MeilisearchClient,
      oban: @oban,
      oban_queue: :search_sync
    ]
  end

  defp insert_job!(attrs) do
    defaults = %{
      worker: "Scrypath.Oban.UpsertWorker",
      queue: "search_sync",
      args: %{
        "operation" => "upsert",
        "schema" => "Elixir.SearchablePost",
        "backend" => "Elixir.Scrypath.Meilisearch",
        "index" => @index,
        "document_ids" => [1],
        "document_count" => 1
      },
      errors: [],
      attempt: 1,
      max_attempts: 8,
      scheduled_at: ~U[2026-11-30 08:00:00.000000Z]
    }

    %Oban.Job{}
    |> Ecto.Changeset.change(Map.merge(defaults, Map.new(attrs)))
    |> Repo.insert!(prefix: "jobs")
  end
end
