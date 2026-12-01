defmodule Scrypath.TestSupport.MeilisearchIntegration do
  @moduledoc false

  alias Ecto.Adapters.SQL
  alias Scrypath.Meilisearch.Client
  alias Scrypath.Meilisearch.Tasks
  alias Scrypath.TestSupport.IntegrationRepo

  @timeout 10_000

  def meilisearch_url! do
    System.get_env("SCRYPATH_MEILISEARCH_URL") || "http://127.0.0.1:7700"
  end

  # Set in CI, where the server runs with a master key, so the live suites prove authentication.
  def meilisearch_api_key do
    case System.get_env("SCRYPATH_MEILISEARCH_API_KEY") do
      blank when blank in [nil, ""] -> nil
      key -> key
    end
  end

  def repo_database_path do
    Path.join(System.tmp_dir!(), "scrypath-integration-#{System.unique_integer([:positive])}.db")
  end

  def setup_repo! do
    database = repo_database_path()

    start_supervised_repo!(database)
    create_tables!()

    database
  end

  def reset_repo! do
    SQL.query!(IntegrationRepo, "DELETE FROM posts", [])
    SQL.query!(IntegrationRepo, "DELETE FROM external_posts", [])
  end

  def cleanup_repo!(database) do
    case Process.whereis(IntegrationRepo) do
      pid when is_pid(pid) ->
        # ExUnit can run teardown while the repo is already down; GenServer.stop/3
        # then exits the on_exit handler with :noproc unless caught.
        try do
          if Process.alive?(pid), do: GenServer.stop(pid, :normal, :infinity)
        catch
          :exit, _ -> :ok
        end

      _ ->
        :ok
    end

    _ = File.rm(database)
    :ok
  end

  def insert_posts!(rows) do
    IntegrationRepo.insert_all("posts", rows)
  end

  def insert_external_posts!(rows) do
    IntegrationRepo.insert_all("external_posts", rows)
  end

  def index_prefix(prefix \\ "scrypath-it") do
    "#{prefix}-#{System.unique_integer([:positive])}"
  end

  # Unique across test runs as well as within one. A persistent server keeps task history after
  # an index is deleted, so a reused prefix would inherit an earlier run's tasks.
  def unique_prefix(prefix \\ "scrypath-it") do
    "#{prefix}-#{System.os_time(:millisecond)}-#{System.unique_integer([:positive])}"
  end

  # For tests that only prove something against a server that checks keys. They fail here, with
  # the way to start one; they never skip.
  def require_keyed_server! do
    case meilisearch_api_key() do
      nil ->
        raise ~S"""
        This test needs a keyed Meilisearch server and SCRYPATH_MEILISEARCH_API_KEY is not set.
        Start a throwaway one, then run the test against it:

          docker run -d --rm --name p199-meili -p 127.0.0.1:7700:7700 -e MEILI_ENV=production \
            -e MEILI_NO_ANALYTICS=true -e MEILI_MASTER_KEY=ci-only-throwaway-master-key \
            getmeili/meilisearch:v1.15

          SCRYPATH_INTEGRATION=1 SCRYPATH_MEILISEARCH_URL=http://127.0.0.1:7700 \
            SCRYPATH_MEILISEARCH_API_KEY=ci-only-throwaway-master-key \
            mix test --include integration <test file>
        """

      key ->
        key
    end
  end

  # Neither helper prints a response body: it would carry the new key.
  def create_scoped_key!(actions, indexes) when is_list(actions) and is_list(indexes) do
    body = %{
      "description" => "scrypath integration test (scoped)",
      "actions" => actions,
      "indexes" => indexes,
      "expiresAt" => DateTime.utc_now() |> DateTime.add(3600) |> DateTime.to_iso8601()
    }

    case request(:post, "/keys", body) do
      {:ok, %{status: 201, body: %{"uid" => uid, "key" => key}}} -> %{uid: uid, key: key}
      {:ok, %{status: status}} -> raise "could not create a scoped key: HTTP #{status}"
      {:error, _reason} -> raise "could not create a scoped key: transport error"
    end
  end

  def delete_key!(uid) do
    case request(:delete, "/keys/#{uid}") do
      {:ok, %{status: 204}} -> :ok
      {:ok, %{status: status}} -> raise "could not delete a scoped key: HTTP #{status}"
      {:error, _reason} -> raise "could not delete a scoped key: transport error"
    end
  end

  # The HTTP status the server answers one request with under a given key.
  def status_with_key(method, path, key) do
    req = Req.new(base_url: meilisearch_url!(), auth: {:bearer, key}, retry: false)

    {:ok, %Req.Response{status: status}} = Req.request(req, method: method, url: path)
    status
  end

  def fetch_index!(index_name) do
    case request(:get, "/indexes/#{index_name}") do
      {:ok, %{status: 200, body: body}} -> body
      {:ok, %{status: status}} -> raise "failed to fetch index #{index_name}: HTTP #{status}"
      {:error, _reason} -> raise "failed to fetch index #{index_name}: transport error"
    end
  end

  # One raw request the server accepts as a task, for seeding states Scrypath's own write
  # path cannot produce. Returns the task's uid.
  def submit_task!(path, body) do
    case request(:post, path, body) do
      {:ok, %{status: 202, body: %{"taskUid" => uid}}} -> uid
      {:ok, %{status: status}} -> raise "POST #{path} was not accepted: HTTP #{status}"
      {:error, _reason} -> raise "POST #{path} failed: transport error"
    end
  end

  # Waits until the server has finished the task, successfully or not, and returns it.
  def await_finished_task!(uid, timeout \\ @timeout) do
    wait_until!(
      fn ->
        case request(:get, "/tasks/#{uid}") do
          {:ok, %{status: 200, body: %{"status" => status} = task}}
          when status not in ["enqueued", "processing"] ->
            task

          _other ->
            false
        end
      end,
      System.monotonic_time(:millisecond) + timeout,
      "task #{uid} did not finish in #{timeout} ms"
    )
  end

  # Deletes an index and waits until the server has done it.
  def delete_index!(index_name) do
    case request(:delete, "/indexes/#{index_name}") do
      {:ok, %{status: 202, body: %{"taskUid" => uid}}} ->
        %{"status" => "succeeded"} = await_finished_task!(uid)

      {:ok, %{status: status}} ->
        raise "DELETE of index #{index_name} was not accepted: HTTP #{status}"

      {:error, _reason} ->
        raise "DELETE of index #{index_name} failed: transport error"
    end
  end

  # Every index uid on the server that starts with `prefix`, sorted.
  def index_uids!(prefix) do
    case request(:get, "/indexes?limit=1000") do
      {:ok, %{status: 200, body: %{"results" => results}}} ->
        results
        |> Enum.map(& &1["uid"])
        |> Enum.filter(&String.starts_with?(&1, prefix))
        |> Enum.sort()

      {:ok, %{status: status}} ->
        raise "failed to list indexes: HTTP #{status}"

      {:error, _reason} ->
        raise "failed to list indexes: transport error"
    end
  end

  def index_tasks!(index_name) do
    case request(:get, "/tasks?indexUids=#{index_name}&limit=100") do
      {:ok, %{status: 200, body: %{"results" => results}}} -> results
      {:ok, %{status: status}} -> raise "failed to list tasks of #{index_name}: HTTP #{status}"
      {:error, _reason} -> raise "failed to list tasks of #{index_name}: transport error"
    end
  end

  def delete_indexes(indexes) when is_list(indexes) do
    Enum.each(indexes, &delete_index/1)
  end

  def delete_index(nil), do: :ok

  def delete_index(index_name) do
    request(:delete, "/indexes/#{index_name}")
    :ok
  end

  def index_exists?(index_name) do
    case request(:get, "/indexes/#{index_name}") do
      {:ok, %{status: 200}} -> true
      _ -> false
    end
  end

  def fetch_settings!(index_name) do
    case request(:get, "/indexes/#{index_name}/settings") do
      {:ok, %{status: 200, body: body}} -> body
      other -> raise "failed to fetch settings for #{index_name}: #{inspect(other)}"
    end
  end

  def create_index!(index_name, primary_key) do
    config = client_config()

    {:ok, response} = Client.create_index(index_name, primary_key, config)
    wait_for_task!(response["taskUid"], config)
  end

  def upsert_documents!(index_name, documents) when is_list(documents) do
    config = client_config()
    {:ok, response} = Client.upsert_documents(index_name, documents, config)
    wait_for_task!(response["taskUid"], config)
  end

  def wait_for_search_count!(schema_module, index_name, expected_count, opts \\ []) do
    config = Keyword.merge(client_config(), opts)
    deadline = System.monotonic_time(:millisecond) + @timeout

    wait_until!(
      fn ->
        case Scrypath.Meilisearch.search(
               schema_module,
               %{"q" => "", "limit" => 20},
               Keyword.put(config, :index_name, index_name)
             ) do
          {:ok, %{"hits" => hits}} -> length(hits) == expected_count
          {:error, _reason} -> false
        end
      end,
      deadline,
      "expected #{expected_count} searchable documents in #{index_name}"
    )
  end

  def wait_until!(fun, deadline, failure_message) when is_function(fun, 0) do
    case fun.() do
      false ->
        wait_until_retry!(fun, deadline, failure_message)

      nil ->
        wait_until_retry!(fun, deadline, failure_message)

      true ->
        :ok

      other ->
        other
    end
  end

  defp wait_until_retry!(fun, deadline, failure_message) do
    if System.monotonic_time(:millisecond) >= deadline do
      raise failure_message
    else
      Process.sleep(100)
      wait_until!(fun, deadline, failure_message)
    end
  end

  defp start_supervised_repo!(database) do
    unless Process.whereis(IntegrationRepo) do
      {:ok, _pid} =
        IntegrationRepo.start_link(
          database: database,
          pool_size: 1,
          journal_mode: :wal,
          busy_timeout: 5_000
        )
    end
  end

  defp create_tables! do
    SQL.query!(
      IntegrationRepo,
      """
      CREATE TABLE IF NOT EXISTS posts (
        id INTEGER PRIMARY KEY,
        title TEXT,
        body TEXT,
        status TEXT,
        inserted_at TEXT,
        author_id INTEGER
      )
      """,
      []
    )

    SQL.query!(
      IntegrationRepo,
      """
      CREATE TABLE IF NOT EXISTS external_posts (
        external_id TEXT PRIMARY KEY,
        title TEXT
      )
      """,
      []
    )
  end

  defp client_config do
    [
      meilisearch_url: meilisearch_url!(),
      meilisearch_api_key: meilisearch_api_key(),
      inline_poll_interval: 100,
      inline_timeout: @timeout
    ]
  end

  defp wait_for_task!(task_uid, config) do
    {:ok, _task} = Tasks.wait_for_task(%{uid: task_uid, status: "enqueued"}, config)
  end

  defp request(method, path, body \\ nil) do
    authorization =
      case meilisearch_api_key() do
        nil -> []
        key -> [{"authorization", "Bearer " <> key}]
      end

    req =
      Req.new(
        base_url: meilisearch_url!(),
        headers: [{"content-type", "application/json"}] ++ authorization
      )

    payload = if body, do: [json: body], else: []

    case Req.request(req, [method: method, url: path] ++ payload) do
      {:ok, %Req.Response{status: status, body: body}} -> {:ok, %{status: status, body: body}}
      {:error, reason} -> {:error, reason}
    end
  end
end
