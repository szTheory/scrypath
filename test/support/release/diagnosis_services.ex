defmodule Scrypath.Release.DiagnosisServices.Repo do
  @moduledoc false
  use Ecto.Repo, otp_app: :scrypath, adapter: Ecto.Adapters.Postgres
end

defmodule Scrypath.Release.DiagnosisServices.Migration do
  @moduledoc false
  use Ecto.Migration
  def up, do: Oban.Migrations.up(prefix: "jobs")
  def down, do: Oban.Migrations.down(prefix: "jobs")
end

defmodule Scrypath.Release.DiagnosisServices do
  @moduledoc false

  alias Scrypath.Release.DiagnosisServices.{Migration, Repo}

  @index "scrypath_post"
  @other "scrypath_other"
  @prefix "jobs"
  @label "scrypath.diagnosis-release"
  @timeout 30_000
  @privileges """
  SELECT has_database_privilege('diagnosis_reader', current_database(), 'CONNECT'),
         has_schema_privilege('diagnosis_reader', 'jobs', 'USAGE'),
         has_table_privilege('diagnosis_reader', 'jobs.oban_jobs', 'SELECT'),
         has_table_privilege('diagnosis_reader', 'jobs.oban_jobs', 'INSERT'),
         has_table_privilege('diagnosis_reader', 'jobs.oban_jobs', 'UPDATE'),
         has_table_privilege('diagnosis_reader', 'jobs.oban_jobs', 'DELETE'),
         has_schema_privilege('diagnosis_reader', 'jobs', 'CREATE'),
         has_database_privilege('diagnosis_reader', current_database(), 'CREATE'),
         has_database_privilege('diagnosis_reader', current_database(), 'TEMP'),
         has_schema_privilege('diagnosis_reader', 'public', 'CREATE')
  """

  # Every container name is known before docker run. The after block therefore also
  # cleans up a container whose creation succeeded but whose command failed locally.
  def with_services(fun) when is_function(fun, 1) do
    token = Base.encode16(:crypto.strong_rand_bytes(8), case: :lower)
    names = ["scry204-meili-#{token}", "scry204-pg-#{token}"]
    secret = Base.url_encode64(:crypto.strong_rand_bytes(32), padding: false)
    password = Base.url_encode64(:crypto.strong_rand_bytes(24), padding: false)
    started = System.monotonic_time(:millisecond)

    try do
      [meili, postgres] = names

      docker!(
        [
          "run",
          "-d",
          "--name",
          meili,
          "--label",
          "#{@label}=#{token}",
          "-p",
          "127.0.0.1::7700",
          "-e",
          "MEILI_ENV=production",
          "-e",
          "MEILI_NO_ANALYTICS=true",
          "-e",
          "MEILI_MASTER_KEY",
          "getmeili/meilisearch:v1.15"
        ],
        [{"MEILI_MASTER_KEY", secret}]
      )

      docker!(
        [
          "run",
          "-d",
          "--name",
          postgres,
          "--label",
          "#{@label}=#{token}",
          "-p",
          "127.0.0.1::5432",
          "-e",
          "POSTGRES_PASSWORD",
          "postgres:16-alpine"
        ],
        [{"POSTGRES_PASSWORD", password}]
      )

      meili_port = port!(meili, "7700/tcp")
      pg_port = port!(postgres, "5432/tcp")
      url = "http://127.0.0.1:#{meili_port}"
      admin_url = "ecto://postgres:#{password}@127.0.0.1:#{pg_port}/postgres"
      runtime_password = Base.url_encode64(:crypto.strong_rand_bytes(24), padding: false)
      runtime_url = "ecto://diagnosis_reader:#{runtime_password}@127.0.0.1:#{pg_port}/postgres"

      wait!(fn ->
        match?(
          {:ok, %{status: 200}},
          Req.get(url <> "/health", retry: false, receive_timeout: 500)
        )
      end)

      wait!(fn ->
        match?(
          {_, 0},
          docker_command(
            ["exec", postgres, "pg_isready", "-h", "127.0.0.1", "-U", "postgres"],
            stderr_to_stdout: true
          )
        )
      end)

      {:ok, _} = Application.ensure_all_started(:ecto_sql)
      {:ok, _} = Application.ensure_all_started(:postgrex)
      {:ok, repo} = Repo.start_link(url: admin_url, pool_size: 2, log: false)

      try do
        setup_db!(runtime_password)
        target = seed_task!(url, secret, @index)
        other = seed_task!(url, secret, @other)
        key = key!(url, secret, ["tasks.get"], [@index])
        denied = key!(url, secret, ["search"], [@index])
        hidden = key!(url, secret, ["tasks.get"], [@other])
        absent = key!(url, secret, ["tasks.get"], ["absent_index"])

        env = fn k ->
          [
            {"SCRYPATH_MEILISEARCH_URL", url},
            {"SCRYPATH_MEILISEARCH_API_KEY", k},
            {"DATABASE_URL", runtime_url}
          ]
        end

        job_id = seed_jobs!()

        services = %{
          runtime_env: env.(key),
          denied_env: env.(denied),
          hidden_env: env.(hidden),
          absent_env: env.(absent),
          target_id: target,
          other_id: other,
          job_id: job_id,
          index: @index,
          prefix: @prefix,
          service_ms: System.monotonic_time(:millisecond) - started,
          meili_url: url,
          key: key,
          denied_key: denied,
          hidden_key: hidden,
          admin_key: secret,
          runtime_url: runtime_url,
          postgres_container: postgres,
          token: token
        }

        %{"uid" => ^target, "status" => "succeeded"} = get_task!(services, key, target)
        fun.(services)
      after
        if Process.alive?(repo), do: GenServer.stop(repo)
      end
    after
      Enum.each(names, fn name ->
        docker_command(["rm", "-fv", name], stderr_to_stdout: true)
      end)

      case docker_command(["ps", "-aq", "--filter", "label=#{@label}=#{token}"],
             stderr_to_stdout: true
           ) do
        {"", 0} -> :ok
        _ -> raise "diagnosis service cleanup failed"
      end
    end
  end

  def snapshot!(s) do
    %{
      target: get_task!(s, s.admin_key, s.target_id),
      other: get_task!(s, s.admin_key, s.other_id),
      jobs:
        Ecto.Adapters.SQL.query!(
          Repo,
          "SELECT id, state, args, attempt FROM jobs.oban_jobs ORDER BY id",
          [],
          log: false
        ).rows
    }
  end

  def meili_probes!(s) do
    task = "/tasks/#{s.target_id}"

    %{
      positive: status(s, s.key, :get, task),
      missing_action: status(s, s.denied_key, :get, task),
      wrong_index: status(s, s.hidden_key, :get, task),
      unrelated: status(s, s.key, :get, "/tasks/#{s.other_id}"),
      document_write: status(s, s.key, :post, "/indexes/#{@index}/documents"),
      task_write: status(s, s.key, :post, "/tasks/cancel")
    }
  end

  def db_probes!(s) do
    {:ok, conn} = Postgrex.start_link(Ecto.Repo.Supervisor.parse_url(s.runtime_url))

    try do
      sql =
        "SELECT rolsuper, rolinherit, rolcreaterole, rolcreatedb, rolreplication, rolbypassrls FROM pg_roles WHERE rolname = current_user"

      flags = Postgrex.query!(conn, sql, []).rows

      privileges = Postgrex.query!(conn, @privileges, []).rows

      memberships =
        Postgrex.query!(
          conn,
          "SELECT count(*) FROM pg_auth_members WHERE member = (SELECT oid FROM pg_roles WHERE rolname = current_user)",
          []
        ).rows

      ownership =
        Postgrex.query!(
          conn,
          "SELECT n.nspowner = (SELECT oid FROM pg_roles WHERE rolname = current_user), c.relowner = (SELECT oid FROM pg_roles WHERE rolname = current_user) FROM pg_namespace n JOIN pg_class c ON c.relnamespace = n.oid WHERE n.nspname = 'jobs' AND c.relname = 'oban_jobs'",
          []
        ).rows

      sequence =
        Postgrex.query!(
          conn,
          "SELECT has_sequence_privilege(current_user, 'jobs.oban_jobs_id_seq', 'USAGE'), has_sequence_privilege(current_user, 'jobs.oban_jobs_id_seq', 'SELECT'), has_sequence_privilege(current_user, 'jobs.oban_jobs_id_seq', 'UPDATE')",
          []
        ).rows

      public_grants =
        Postgrex.query!(
          conn,
          "SELECT count(*) FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace CROSS JOIN LATERAL aclexplode(coalesce(c.relacl, acldefault('r', c.relowner))) a WHERE n.nspname = 'jobs' AND c.relname = 'oban_jobs' AND a.grantee = 0",
          []
        ).rows

      read = result_code(Postgrex.query(conn, "SELECT id FROM jobs.oban_jobs LIMIT 1", []))

      insert =
        rollback_probe(conn, "INSERT INTO jobs.oban_jobs (worker, args) VALUES ('probe', '{}')")

      update =
        rollback_probe(conn, "UPDATE jobs.oban_jobs SET attempt = attempt WHERE false")

      delete = rollback_probe(conn, "DELETE FROM jobs.oban_jobs WHERE false")
      ddl = rollback_probe(conn, "CREATE TABLE jobs.denied_probe (id integer)")

      %{
        flags: flags,
        privileges: privileges,
        memberships: memberships,
        ownership: ownership,
        sequence: sequence,
        public_grants: public_grants,
        read: read,
        insert: insert,
        update: update,
        delete: delete,
        ddl: ddl
      }
    after
      GenServer.stop(conn)
    end
  end

  def db_read!(s) do
    case Postgrex.start_link(
           Ecto.Repo.Supervisor.parse_url(s.runtime_url) ++
             [connect_timeout: 2_000, queue_target: 2_000]
         ) do
      {:ok, conn} ->
        try do
          result_code(
            Postgrex.query(conn, "SELECT id FROM jobs.oban_jobs LIMIT 1", [], timeout: 3_000)
          )
        after
          GenServer.stop(conn)
        end

      {:error, _} ->
        :connection_denied
    end
  catch
    :exit, _ -> :connection_denied
  end

  def db_connect_probe!(s) do
    password =
      s.runtime_url
      |> URI.parse()
      |> Map.fetch!(:userinfo)
      |> String.split(":", parts: 2)
      |> List.last()

    {out, code} =
      docker_command(
        [
          "exec",
          "-e",
          "PGPASSWORD",
          s.postgres_container,
          "psql",
          "-h",
          "127.0.0.1",
          "-U",
          "diagnosis_reader",
          "-d",
          "postgres",
          "--set=VERBOSITY=verbose",
          "-c",
          "SELECT 1"
        ],
        env: [{"PGPASSWORD", password}],
        stderr_to_stdout: true
      )

    cond do
      code == 0 -> :ok
      String.contains?(out, "does not have CONNECT privilege") -> :connect_denied
      true -> :connection_error
    end
  end

  # The grant is transactional and is rolled back even when the detector succeeds.
  def overgrant_detected! do
    {:error, detected} =
      Repo.transaction(fn ->
        q!("GRANT INSERT ON jobs.oban_jobs TO diagnosis_reader")

        %{rows: rows} = Ecto.Adapters.SQL.query!(Repo, @privileges, [])
        Repo.rollback(not read_only?(rows))
      end)

    detected
  end

  def read_only?(rows),
    do: rows == [[true, true, true, false, false, false, false, false, false, false]]

  def with_revoked_grant(_s, grant, fun)
      when grant in [:connect, :schema, :select] and is_function(fun, 0) do
    {revoke, restore} =
      case grant do
        :connect ->
          {"REVOKE CONNECT ON DATABASE postgres FROM diagnosis_reader",
           "GRANT CONNECT ON DATABASE postgres TO diagnosis_reader"}

        :schema ->
          {"REVOKE USAGE ON SCHEMA jobs FROM diagnosis_reader",
           "GRANT USAGE ON SCHEMA jobs TO diagnosis_reader"}

        :select ->
          {"REVOKE SELECT ON jobs.oban_jobs FROM diagnosis_reader",
           "GRANT SELECT ON jobs.oban_jobs TO diagnosis_reader"}
      end

    Ecto.Adapters.SQL.query!(Repo, revoke, [])

    try do
      fun.()
    after
      Ecto.Adapters.SQL.query!(Repo, restore, [])
    end
  end

  defp setup_db!(password) do
    q!("REVOKE ALL ON DATABASE postgres FROM PUBLIC")
    q!("REVOKE CREATE ON SCHEMA public FROM PUBLIC")

    create_reader!(password)

    q!("GRANT CONNECT ON DATABASE postgres TO diagnosis_reader")
    q!("CREATE SCHEMA jobs")
    :ok = Ecto.Migrator.up(Repo, 1, Migration, log: false)
    q!("REVOKE ALL ON SCHEMA jobs FROM PUBLIC")
    q!("GRANT USAGE ON SCHEMA jobs TO diagnosis_reader")
    q!("GRANT SELECT ON jobs.oban_jobs TO diagnosis_reader")
  end

  defp create_reader!(password) do
    q!(
      "CREATE ROLE diagnosis_reader LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOINHERIT NOREPLICATION NOBYPASSRLS PASSWORD '#{password}'"
    )
  rescue
    _ -> reraise "failed to provision the disposable reader", __STACKTRACE__
  end

  defp seed_jobs! do
    # Postgrex encodes jsonb parameters. Passing a JSON string would store a string
    # instead of an object, so the schema and index predicates would match nothing.
    args =
      %{
        operation: "upsert",
        schema: "Elixir.MyApp.Post",
        backend: "Elixir.Scrypath.Meilisearch",
        index: @index,
        document_ids: [1],
        document_count: 1
      }

    other =
      %{
        operation: "upsert",
        schema: "Elixir.Other.Post",
        backend: "Elixir.Scrypath.Meilisearch",
        index: @other,
        document_ids: [2],
        document_count: 1
      }

    %{rows: [[id]]} =
      Ecto.Adapters.SQL.query!(
        Repo,
        "INSERT INTO jobs.oban_jobs (worker, queue, args, state) VALUES ('Scrypath.Oban.UpsertWorker', 'search_sync', $1::jsonb, 'available') RETURNING id",
        [args]
      )

    Ecto.Adapters.SQL.query!(
      Repo,
      "INSERT INTO jobs.oban_jobs (worker, queue, args, state) VALUES ('Scrypath.Oban.UpsertWorker', 'search_sync', $1::jsonb, 'available')",
      [other]
    )

    id
  end

  defp seed_task!(url, key, index) do
    %{status: 202, body: %{"taskUid" => id}} =
      request!(url, key, :post, "/indexes/#{index}/documents?primaryKey=id", [
        %{id: 1, title: "fixture"}
      ])

    wait!(fn ->
      case request!(url, key, :get, "/tasks/#{id}") do
        %{status: 200, body: %{"status" => "succeeded"}} -> true
        %{status: 200, body: %{"status" => "failed"}} -> raise "fixture task failed"
        _ -> false
      end
    end)

    id
  end

  defp key!(url, admin, actions, indexes) do
    %{status: 201, body: %{"key" => key}} =
      request!(url, admin, :post, "/keys", %{actions: actions, indexes: indexes, expiresAt: nil})

    key
  end

  defp get_task!(s, key, id) do
    %{status: 200, body: body} = request!(s.meili_url, key, :get, "/tasks/#{id}")
    body
  end

  defp status(s, key, method, path), do: request!(s.meili_url, key, method, path, %{}).status

  defp request!(url, key, method, path, body \\ nil) do
    opts = [
      method: method,
      url: url <> path,
      auth: {:bearer, key},
      retry: false,
      receive_timeout: 5_000
    ]

    opts = if body, do: Keyword.put(opts, :json, body), else: opts

    case Req.request(opts) do
      {:ok, response} -> response
      {:error, _} -> raise "disposable Meilisearch request failed"
    end
  end

  defp result_code({:ok, _}), do: :ok
  defp result_code({:error, %Postgrex.Error{postgres: %{code: code}}}), do: code
  defp result_code({:error, %DBConnection.ConnectionError{}}), do: :connection_denied

  defp rollback_probe(conn, sql) do
    {:ok, _} = Postgrex.query(conn, "BEGIN", [])
    result = result_code(Postgrex.query(conn, sql, []))
    {:ok, _} = Postgrex.query(conn, "ROLLBACK", [])
    result
  end

  defp q!(sql), do: Ecto.Adapters.SQL.query!(Repo, sql, [])

  defp port!(name, internal) do
    output = docker!(["port", name, internal]) |> String.trim()

    case Regex.run(~r/127\.0\.0\.1:(\d+)/, output) do
      [_, port] -> port
      _ -> raise "disposable service has no loopback port"
    end
  end

  defp docker_command(args, opts) do
    command =
      "import subprocess,sys; sys.exit(subprocess.run(sys.argv[1:],timeout=30).returncode)"

    System.cmd("python3", ["-c", command, "docker" | args], opts)
  end

  defp docker!(args, env \\ []) do
    case docker_command(args, stderr_to_stdout: true, env: env) do
      {out, 0} -> out
      {_, _} -> raise "disposable service command failed"
    end
  end

  defp wait!(fun), do: wait!(fun, System.monotonic_time(:millisecond) + @timeout)

  defp wait!(fun, deadline) do
    if fun.() do
      :ok
    else
      if System.monotonic_time(:millisecond) >= deadline,
        do: raise("disposable service readiness timed out")

      Process.sleep(100)
      wait!(fun, deadline)
    end
  end
end
