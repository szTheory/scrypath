# Throwaway smoke: installs Scrypath and runs the golden path read from the installed package
# against a keyed Meilisearch. It exits non-zero on any mismatch.
#
#   SMOKE_SCRYPATH=0.4.0 SCRYPATH_MEILISEARCH_URL=... SCRYPATH_MEILISEARCH_API_KEY=... \
#     elixir <this file>
#
# `SMOKE_SCRYPATH=path:<dir>` installs a checkout instead, for a dry run; its `mix.lock` then
# fixes the versions of the other dependencies. A published version resolves as an adopter's
# project would.
#
# The harness is the closed list of test/scrypath/guide_path_live_test.exs: the top namespace
# `MyApp` is renamed, the repo and the `posts` table are defined here on SQLite, the two
# `SCRYPATH_MEILISEARCH_*` variables are read by the guide's own config fence, and an
# `index_prefix` is added to its defaults. No key, URL or function is put into guide code.

source = System.fetch_env!("SMOKE_SCRYPATH")

for name <- ["SCRYPATH_MEILISEARCH_URL", "SCRYPATH_MEILISEARCH_API_KEY"],
    System.get_env(name) in [nil, ""] do
  raise "set #{name}: the smoke runs against a keyed server"
end

{scrypath, install_options} =
  case source do
    "path:" <> directory ->
      directory = Path.expand(directory)
      {{:scrypath, path: directory}, [lockfile: Path.join(directory, "mix.lock")]}

    version ->
      {{:scrypath, "== " <> version}, []}
  end

# `ecto_sqlite3` is the version the repository's mix.lock holds.
Mix.install([scrypath, {:ecto_sqlite3, "== 0.26.0"}], install_options)

defmodule Smoke do
  # The same words in every row, so relevance ties and only the sort decides the order. The
  # unpublished row is the newest. The expected order is neither ascending nor descending ids.
  @seeds [
    %{id: 1, status: "published", inserted_at: ~N[2026-01-03 00:00:00]},
    %{id: 2, status: "published", inserted_at: ~N[2026-01-02 00:00:00]},
    %{id: 3, status: "draft", inserted_at: ~N[2026-01-05 00:00:00]},
    %{id: 4, status: "published", inserted_at: ~N[2026-01-04 00:00:00]}
  ]
  @newest_published_first [4, 1, 2]

  def run(source) do
    package = Mix.in_install_project(fn -> Mix.Project.deps_paths() end) |> Map.fetch!(:scrypath)
    installed = :scrypath |> Application.spec(:vsn) |> to_string()
    IO.puts("scrypath #{installed} installed from #{origin(source)}")

    unless String.starts_with?(source, "path:") do
      check!(installed == source, "installed #{installed}, asked for #{source}")
    end

    guide = File.read!(Path.join(package, "guides/golden-path.md"))
    namespace = "Smoke#{System.os_time(:millisecond)}"
    prefix = "scrypath-smoke-#{System.os_time(:millisecond)}"
    index = "#{prefix}_post"

    try do
      golden_path!(guide, namespace, prefix)
    after
      delete_indexes([index, "#{index}__reindex"])
    end
  end

  defp golden_path!(guide, namespace, prefix) do
    repo = start_repo!(namespace)
    load_config!(guide, namespace, prefix)

    compile!(guide, "use Scrypath,", namespace)
    compile!(guide, "defmodule MyApp.Content do", namespace)
    post = Module.concat([namespace, "Blog", "Post"])
    content = Module.concat(namespace, "Content")

    insert_seeds!(repo)
    eval!(guide, "Scrypath.apply_settings(", namespace)

    for seed <- @seeds do
      {:ok, _post} = content.publish_post(repo.get!(post, seed.id), %{status: seed.status})
    end

    binding = eval!(guide, "page: [number:", namespace)
    result = Keyword.fetch!(binding, :result)
    ids = Enum.map(result.records, & &1.id)

    check!(ids == Enum.map(result.hits, & &1["id"]), "the records differ from the hits")
    check!(result.missing_ids == [], "the search reported missing ids")

    check!(
      ids == @newest_published_first,
      "ordered ids #{inspect(ids)}, expected #{inspect(@newest_published_first)}"
    )

    IO.puts("ordered ids: #{inspect(ids)}")

    case Scrypath.sync_status(post) do
      {:ok, _status} -> IO.puts("sync_status: ok")
      {:error, reason} -> check!(false, "sync_status failed: #{inspect(reason)}")
    end
  end

  # The one `elixir` fence of the guide that holds `needle`, renamed to the namespace.
  defp fence!(guide, needle, namespace) do
    found =
      ~r/^```elixir[^\n]*\n(.*?)^```[ \t]*$/ms
      |> Regex.scan(guide, capture: :all_but_first)
      |> Enum.map(&hd/1)
      |> Enum.filter(&String.contains?(&1, needle))

    case found do
      [body] -> Regex.replace(~r/\bMyApp\b/, body, namespace)
      _ -> check!(false, "expected one fence with #{inspect(needle)}, found #{length(found)}")
    end
  end

  defp compile!(guide, needle, namespace),
    do: guide |> fence!(needle, namespace) |> Code.compile_string()

  defp eval!(guide, needle, namespace) do
    {_value, binding} = guide |> fence!(needle, namespace) |> Code.eval_string()
    binding
  end

  defp load_config!(guide, namespace, prefix) do
    source = fence!(guide, "config :scrypath", namespace)

    "golden-path-config.exs"
    |> Config.Reader.eval!(source)
    |> put_in([:scrypath, :defaults, :index_prefix], prefix)
    |> Application.put_all_env()
  end

  defp start_repo!(namespace) do
    Code.compile_string("""
    defmodule #{namespace}.Repo do
      use Ecto.Repo, otp_app: :scrypath, adapter: Ecto.Adapters.SQLite3
    end
    """)

    repo = Module.concat(namespace, "Repo")
    database = Path.join(System.tmp_dir!(), "#{namespace}.db")
    System.at_exit(fn _status -> Enum.each(["", "-wal", "-shm"], &File.rm(database <> &1)) end)

    {:ok, _pid} = repo.start_link(database: database, pool_size: 1, log: false)

    Ecto.Adapters.SQL.query!(
      repo,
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

    repo
  end

  defp insert_seeds!(repo) do
    rows =
      Enum.map(@seeds, fn seed ->
        %{
          id: seed.id,
          title: "Hello search",
          body: "Hello from Ecto",
          status: "draft",
          inserted_at: seed.inserted_at,
          updated_at: seed.inserted_at
        }
      end)

    repo.insert_all("posts", rows)
  end

  # Cleanup only, so it asks the server directly and ignores the answer.
  defp delete_indexes(indexes) do
    url = System.fetch_env!("SCRYPATH_MEILISEARCH_URL")
    key = System.fetch_env!("SCRYPATH_MEILISEARCH_API_KEY")

    for index <- indexes do
      Req.request(method: :delete, url: "#{url}/indexes/#{index}", auth: {:bearer, key})
    end
  end

  defp origin("path:" <> _), do: "a checkout"
  defp origin(_version), do: "Hex"

  defp check!(true, _message), do: :ok

  defp check!(false, message) do
    IO.puts(:stderr, "smoke failed: " <> message)
    raise "smoke failed"
  end
end

Smoke.run(source)
