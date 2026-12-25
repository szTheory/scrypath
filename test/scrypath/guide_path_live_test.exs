defmodule Scrypath.GuidePathLiveTest do
  # Runs guides/golden-path.md from its own fences against a keyed Meilisearch.
  #
  # The harness is a closed list. Anything else the path needs has to be in the guide:
  #
  #   1. the top namespace `MyApp` is renamed to a unique namespace for each run;
  #   2. the repo module and the `posts` table the guide assumes are defined here, on SQLite;
  #   3. `SCRYPATH_MEILISEARCH_URL` and `SCRYPATH_MEILISEARCH_API_KEY` are set in the
  #      environment the guide's config fence reads;
  #   4. an `index_prefix` is added to the defaults the config fence sets.
  #
  # No API key, URL, function or changeset is put into guide code. The seed rows are data, and
  # the guide's own context function publishes them.
  #
  # The release command is evaluated in a `mix run --no-start` subprocess
  # (test/support/guide_release_eval.exs). That is not a real release, and this file does not
  # claim one.
  use ExUnit.Case, async: false

  alias Ecto.Adapters.SQL
  alias Scrypath.TestSupport.Guides
  alias Scrypath.TestSupport.MeilisearchIntegration

  @moduletag :integration

  @golden_path "guides/golden-path.md"

  @schema_needle "use Scrypath,"
  @context_needle "defmodule MyApp.Content do"
  @settings_needle "Scrypath.apply_settings("
  @publish_needle "Content.publish_post("
  @search_needle "page: [number:"
  @fields_line "fields: [:title, :body, :status, :inserted_at]"

  # The same words in every row, so relevance ties and only the sort decides the order. The
  # unpublished row is the newest, so a filter that lets it through puts it first. The expected
  # order matches neither ascending nor descending id order.
  @seeds [
    %{id: 1, status: "published", inserted_at: ~N[2026-01-03 00:00:00]},
    %{id: 2, status: "published", inserted_at: ~N[2026-01-02 00:00:00]},
    %{id: 3, status: "draft", inserted_at: ~N[2026-01-05 00:00:00]},
    %{id: 4, status: "published", inserted_at: ~N[2026-01-04 00:00:00]}
  ]
  @newest_published_first [4, 1, 2]

  # The actions the golden path tells an adopter to put on a scoped key (D-09).
  @scoped_actions ~w(search documents.add documents.delete indexes.create indexes.get settings.update settings.get tasks.get)

  defmodule FilterOnlyPost do
    use Ecto.Schema

    use Scrypath,
      fields: [:title, :status],
      filterable: [:status],
      document_id: :slug

    embedded_schema do
      field(:slug, :string)
      field(:title, :string)
      field(:status, :string)
    end
  end

  setup_all do
    key = MeilisearchIntegration.require_keyed_server!()
    %{key: key}
  end

  setup do
    original = Application.fetch_env(:scrypath, :defaults)

    on_exit(fn ->
      case original do
        {:ok, defaults} -> Application.put_env(:scrypath, :defaults, defaults)
        :error -> Application.delete_env(:scrypath, :defaults)
      end
    end)
  end

  describe "golden path as written" do
    test "the guide's own steps return the published posts newest first", %{key: key} do
      assert {:ok, @newest_published_first} == run_guide(File.read!(@golden_path), key)
    end

    test "the guide's config authenticates against a keyed server", %{key: key} do
      app = boot!(File.read!(@golden_path), key)
      insert_seeds!(app)
      post = app.repo.get!(app.post, 1)

      assert {:ok, %{status: :completed}} =
               Scrypath.sync_record(app.post, post, sync_mode: :inline)
    end

    test "the guide's publish example is what its search then returns", %{key: key} do
      guide = File.read!(@golden_path)
      app = boot!(guide, key)

      assert :ok == run_step(guide, app, @settings_needle, :settings)
      assert :ok == run_step(guide, app, @publish_needle, :publish_example)
      assert {:ok, [id]} = search_step(guide, app)
      assert app.repo.get!(app.post, id).status == "published"
    end
  end

  describe "planted failures" do
    test "without the settings step the filtered search is rejected", %{key: key} do
      guide = File.read!(@golden_path)

      planted =
        guide
        |> Guides.fences(@settings_needle)
        |> Enum.reduce(guide, &String.replace(&2, &1, ""))

      assert planted != guide, "the plant did not change the guide: no settings step to remove"

      assert {:error, :search, {:http_error, 400, %{"code" => "invalid_search_filter"}}} =
               run_guide(planted, key)
    end

    test "with :status out of fields the filter returns nothing and no error", %{key: key} do
      guide = File.read!(@golden_path)
      planted = plant_fields(guide, "fields: [:title, :body, :inserted_at]")

      assert planted != guide, "the plant did not change the guide's fields:"
      assert {:ok, []} == run_guide(planted, key)
    end

    test "with :inserted_at out of fields the order is wrong and no error", %{key: key} do
      guide = File.read!(@golden_path)
      planted = plant_fields(guide, "fields: [:title, :body, :status]")

      assert planted != guide, "the plant did not change the guide's fields:"
      assert {:ok, ids} = run_guide(planted, key)
      assert Enum.sort(ids) == [1, 2, 4]
      refute ids == @newest_published_first
    end
  end

  describe "apply_settings/2 against a keyed server" do
    setup %{key: key} do
      prefix = MeilisearchIntegration.unique_prefix("scrypath-apply")
      index = "#{prefix}_filter_only_post"
      on_exit(fn -> MeilisearchIntegration.delete_indexes([index]) end)

      Application.put_env(:scrypath, :defaults,
        backend: Scrypath.Meilisearch,
        meilisearch_url: MeilisearchIntegration.meilisearch_url!(),
        meilisearch_api_key: key,
        index_prefix: prefix
      )

      %{index: index}
    end

    test "creates the missing live index keyed on the document id and waits", %{index: index} do
      refute MeilisearchIntegration.index_exists?(index)

      assert {:ok, %{index: ^index, settings: settings, task: %{status: :succeeded, uid: uid}}} =
               apply_settings([FilterOnlyPost])

      assert is_integer(uid)
      assert settings["filterableAttributes"] == ["status"]
      assert MeilisearchIntegration.fetch_index!(index)["primaryKey"] == "slug"
      assert MeilisearchIntegration.fetch_settings!(index)["filterableAttributes"] == ["status"]
    end

    test "a rerun creates no second index and returns ok", %{index: index} do
      assert {:ok, %{task: %{status: :succeeded}}} = apply_settings([FilterOnlyPost])
      assert {:ok, %{task: %{status: :succeeded}}} = apply_settings([FilterOnlyPost])

      tasks = MeilisearchIntegration.index_tasks!(index)

      assert Enum.count(tasks, &(&1["type"] == "indexCreation")) == 1
      assert Enum.count(tasks, &(&1["type"] == "settingsUpdate")) == 2
      assert Enum.all?(tasks, &(&1["status"] == "succeeded"))
    end
  end

  describe "scoped key (D-09)" do
    test "the documented actions are enough for the whole golden path" do
      prefix = MeilisearchIntegration.unique_prefix("scrypath-scoped")
      scoped = MeilisearchIntegration.create_scoped_key!(@scoped_actions, ["#{prefix}_post"])
      on_exit(fn -> MeilisearchIntegration.delete_key!(scoped.uid) end)

      # The scoped key is not the master key: it may not list keys.
      assert MeilisearchIntegration.status_with_key(:get, "/keys", scoped.key) == 403

      assert {:ok, @newest_published_first} ==
               run_guide(File.read!(@golden_path), scoped.key, prefix: prefix)
    end
  end

  describe "release eval shape (D-08)" do
    test "the documented release command applies settings with no application started", %{
      key: key
    } do
      prefix = MeilisearchIntegration.unique_prefix("scrypath-eval")
      index = "#{prefix}_post"
      on_exit(fn -> MeilisearchIntegration.delete_indexes([index]) end)

      {output, status} =
        System.cmd("mix", ["run", "--no-start", "test/support/guide_release_eval.exs"],
          env: [
            {"MIX_ENV", "test"},
            {"SCRYPATH_MEILISEARCH_URL", MeilisearchIntegration.meilisearch_url!()},
            {"SCRYPATH_MEILISEARCH_API_KEY", key},
            {"SCRYPATH_GUIDE_NAMESPACE", unique_namespace()},
            {"SCRYPATH_GUIDE_INDEX_PREFIX", prefix}
          ],
          stderr_to_stdout: true
        )

      assert status == 0, "the release command failed:\n" <> String.replace(output, key, "[key]")
      assert "status" in MeilisearchIntegration.fetch_settings!(index)["filterableAttributes"]
    end
  end

  # Called by name so this file compiles without a warning on a tree that lacks the function.
  defp apply_settings(args), do: apply(Scrypath, :apply_settings, args)

  # The whole path: boot the app from the guide, seed, apply settings, publish, search.
  # The settings step is optional here, so a guide without one fails at the search, which is
  # what an adopter sees.
  defp run_guide(guide, key, opts \\ []) do
    app = boot!(guide, key, opts)
    insert_seeds!(app)

    with :ok <- run_step(guide, app, @settings_needle, :settings),
         :ok <- publish_seeds(app) do
      search_step(guide, app)
    end
  end

  defp boot!(guide, key, opts \\ []) do
    namespace = unique_namespace()
    prefix = Keyword.get(opts, :prefix) || MeilisearchIntegration.unique_prefix("scrypath-guide")
    index = "#{prefix}_post"
    on_exit(fn -> MeilisearchIntegration.delete_indexes([index, "#{index}__reindex"]) end)

    repo = start_repo!(namespace)
    load_config!(guide, namespace, prefix, key)
    Guides.compile!(Guides.fence!(guide, @schema_needle), namespace)
    Guides.compile!(Guides.fence!(guide, @context_needle), namespace)

    %{
      namespace: namespace,
      repo: repo,
      post: Module.concat([namespace, "Blog", "Post"]),
      content: Module.concat(namespace, "Content")
    }
  end

  defp unique_namespace do
    "GuidePath#{System.os_time(:millisecond)}N#{System.unique_integer([:positive])}"
  end

  defp start_repo!(namespace) do
    Code.compile_string("""
    defmodule #{namespace}.Repo do
      use Ecto.Repo, otp_app: :scrypath, adapter: Ecto.Adapters.SQLite3
    end
    """)

    repo = Module.concat(namespace, "Repo")
    database = Path.join(System.tmp_dir!(), "scrypath-#{namespace}.db")
    on_exit(fn -> File.rm(database) end)

    start_supervised!(
      {repo,
       database: database, pool_size: 1, journal_mode: :wal, busy_timeout: 5_000, log: false}
    )

    SQL.query!(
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

  defp load_config!(guide, namespace, prefix, key) do
    source = guide |> Guides.fence!("config :scrypath") |> Guides.rename(namespace)

    variables = %{
      "SCRYPATH_MEILISEARCH_URL" => MeilisearchIntegration.meilisearch_url!(),
      "SCRYPATH_MEILISEARCH_API_KEY" => key
    }

    source
    |> with_system_env(variables, &Config.Reader.eval!("golden-path-config.exs", &1, env: :dev))
    |> put_in([:scrypath, :defaults, :index_prefix], prefix)
    |> Application.put_all_env()
  end

  defp with_system_env(argument, variables, fun) do
    previous = Map.new(variables, fn {name, _value} -> {name, System.get_env(name)} end)
    System.put_env(variables)

    try do
      fun.(argument)
    after
      Enum.each(previous, fn
        {name, nil} -> System.delete_env(name)
        {name, value} -> System.put_env(name, value)
      end)
    end
  end

  defp insert_seeds!(app) do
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

    app.repo.insert_all("posts", rows)
  end

  # Publishes through the guide's context. The unpublished row goes through the same function
  # with a draft status, so it is in the index and only the filter keeps it out of the result.
  defp publish_seeds(app) do
    Enum.reduce_while(@seeds, :ok, fn seed, :ok ->
      post = app.repo.get!(app.post, seed.id)

      case app.content.publish_post(post, %{status: seed.status}) do
        {:ok, _post} -> {:cont, :ok}
        other -> {:halt, {:error, :publish, other}}
      end
    end)
  rescue
    error -> {:error, :publish, Exception.message(error)}
  end

  # Runs the guide's fence for a step verbatim, when the guide has one.
  defp run_step(guide, app, needle, step) do
    if Guides.fences(guide, needle) == [] do
      :ok
    else
      guide |> Guides.fence!(needle) |> Guides.rename(app.namespace) |> Code.eval_string()
      :ok
    end
  rescue
    error in MatchError -> {:error, step, reason(error.term)}
    error -> {:error, step, Exception.message(error)}
  end

  # The guide's one search block, verbatim. Returns the ids of the hydrated records.
  defp search_step(guide, app) do
    {_value, binding} =
      guide |> Guides.fence!(@search_needle) |> Guides.rename(app.namespace) |> Code.eval_string()

    result = Keyword.fetch!(binding, :result)
    ids = Enum.map(result.records, & &1.id)

    if ids == Enum.map(result.hits, & &1["id"]) and result.missing_ids == [] do
      {:ok, ids}
    else
      {:error, :search, {:records_differ_from_hits, ids, result.missing_ids}}
    end
  rescue
    error in MatchError -> {:error, :search, reason(error.term)}
    error -> {:error, :search, Exception.message(error)}
  end

  # A guide fence matches on `{:ok, _}`; the interesting part of a failed match is the reason.
  defp reason({:error, reason}), do: reason
  defp reason(term), do: term

  # Replaces the `fields:` line inside the schema fence only.
  defp plant_fields(guide, replacement) do
    [schema] = Guides.fences(guide, @schema_needle)

    String.replace(guide, schema, String.replace(schema, @fields_line, replacement))
  end
end
