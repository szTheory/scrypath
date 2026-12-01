defmodule Scrypath.LiveMeilisearchVerificationTest do
  use ExUnit.Case, async: false

  alias Scrypath.Meilisearch.Settings
  alias Scrypath.Meilisearch.Tasks
  alias Scrypath.TestSupport.IntegrationRepo
  alias Scrypath.TestSupport.MeilisearchIntegration

  @moduletag :integration

  # Sortables declared out of alphabetical order, and stop words the server will store sorted.
  defmodule SortedPost do
    use Ecto.Schema

    use Scrypath,
      fields: [:title, :body, :status, :inserted_at],
      filterable: [:status],
      sortable: [:title, :inserted_at],
      settings: %{stop_words: ["the", "a"]}

    schema "posts" do
      field(:title, :string)
      field(:body, :string)
      field(:status, :string)
      field(:inserted_at, :utc_datetime)
    end
  end

  setup_all do
    database = MeilisearchIntegration.setup_repo!()

    on_exit(fn ->
      MeilisearchIntegration.cleanup_repo!(database)
    end)

    :ok
  end

  setup do
    MeilisearchIntegration.reset_repo!()
    prefix = MeilisearchIntegration.index_prefix()
    live_index = "#{prefix}_queryable_post"
    target_index = "#{live_index}__reindex"
    external_index = "#{prefix}_queryable_external_post"

    on_exit(fn ->
      MeilisearchIntegration.delete_indexes([
        live_index,
        target_index,
        external_index,
        "#{live_index}-candidate"
      ])
    end)

    %{
      index_prefix: prefix,
      live_index: live_index,
      target_index: target_index,
      external_index: external_index
    }
  end

  test "inline sync writes and waits against live Meilisearch", %{
    index_prefix: prefix,
    live_index: live_index
  } do
    post = %QueryablePost{
      id: 1,
      title: "First",
      body: "Body 1",
      status: "published",
      inserted_at: DateTime.utc_now()
    }

    assert {:ok, %{mode: :inline, status: :completed, task: %{status: :succeeded}}} =
             Scrypath.sync_record(QueryablePost, post,
               backend: Scrypath.Meilisearch,
               index_prefix: prefix,
               meilisearch_url: MeilisearchIntegration.meilisearch_url!(),
               meilisearch_api_key: MeilisearchIntegration.meilisearch_api_key()
             )

    assert :ok = MeilisearchIntegration.wait_for_search_count!(QueryablePost, live_index, 1)
  end

  test "reindex with cutover?: false builds and verifies a target index without touching live", %{
    index_prefix: prefix,
    live_index: live_index,
    target_index: target_index
  } do
    MeilisearchIntegration.insert_posts!([
      %{
        id: 10,
        title: "Tenth",
        body: "Body 10",
        status: "published",
        inserted_at: DateTime.utc_now()
      },
      %{
        id: 11,
        title: "Eleventh",
        body: "Body 11",
        status: "published",
        inserted_at: DateTime.utc_now()
      }
    ])

    assert {:ok,
            %{
              live_index: ^live_index,
              target_index: ^target_index,
              settings_applied: true,
              batches: 2,
              documents: 2,
              cutover: false
            }} =
             Scrypath.reindex(QueryablePost,
               backend: Scrypath.Meilisearch,
               repo: IntegrationRepo,
               batch_size: 1,
               index_prefix: prefix,
               cutover?: false,
               settings: %{
                 searchableAttributes: ["title"],
                 sortableAttributes: ["inserted_at"]
               },
               meilisearch_url: MeilisearchIntegration.meilisearch_url!(),
               meilisearch_api_key: MeilisearchIntegration.meilisearch_api_key()
             )

    refute MeilisearchIntegration.index_exists?(live_index)
    assert MeilisearchIntegration.index_exists?(target_index)
    assert :ok = MeilisearchIntegration.wait_for_search_count!(QueryablePost, target_index, 2)

    settings = MeilisearchIntegration.fetch_settings!(target_index)
    assert settings["searchableAttributes"] == ["title"]
    assert settings["sortableAttributes"] == ["inserted_at"]
  end

  test "backfill preserves custom document ids against a real index", %{
    index_prefix: prefix,
    external_index: external_index
  } do
    MeilisearchIntegration.insert_external_posts!([
      %{external_id: "ext-1", title: "External One"},
      %{external_id: "ext-2", title: "External Two"}
    ])

    assert {:ok, %{index: ^external_index, documents: 2}} =
             Scrypath.backfill(QueryableExternalPost,
               backend: Scrypath.Meilisearch,
               repo: IntegrationRepo,
               batch_size: 10,
               index_prefix: prefix,
               meilisearch_url: MeilisearchIntegration.meilisearch_url!(),
               meilisearch_api_key: MeilisearchIntegration.meilisearch_api_key()
             )

    assert :ok =
             MeilisearchIntegration.wait_for_search_count!(
               QueryableExternalPost,
               external_index,
               2
             )

    assert {:ok, %{"hits" => hits}} =
             Scrypath.Meilisearch.search(QueryableExternalPost, %{"q" => "", "limit" => 10},
               index_prefix: prefix,
               meilisearch_url: MeilisearchIntegration.meilisearch_url!(),
               meilisearch_api_key: MeilisearchIntegration.meilisearch_api_key()
             )

    assert Enum.sort(Enum.map(hits, & &1["external_id"])) == ["ext-1", "ext-2"]
  end

  describe "declared sortables and server-ordered settings" do
    setup do
      prefix = MeilisearchIntegration.unique_prefix("scrypath-sorted")
      live = "#{prefix}_sorted_post"

      on_exit(fn -> MeilisearchIntegration.delete_indexes([live, "#{live}__reindex"]) end)

      MeilisearchIntegration.insert_posts!([
        sorted_row(21, "Alpha", ~U[2026-01-01 00:00:00Z]),
        sorted_row(22, "Bravo", ~U[2026-01-03 00:00:00Z]),
        sorted_row(23, "Charlie", ~U[2026-01-02 00:00:00Z])
      ])

      config = [
        backend: Scrypath.Meilisearch,
        index_prefix: prefix,
        meilisearch_url: MeilisearchIntegration.meilisearch_url!(),
        meilisearch_api_key: MeilisearchIntegration.meilisearch_api_key(),
        inline_poll_interval: 100,
        inline_timeout: 10_000
      ]

      %{live: live, config: config}
    end

    test "declared sortables reach the live index and a sorted search returns their order", %{
      live: live,
      config: config
    } do
      apply_and_wait!(SortedPost, live, config)
      sync_sorted!(config)

      assert {:ok, result} =
               Scrypath.search(
                 SortedPost,
                 "",
                 config ++ [repo: IntegrationRepo, sort: [desc: :inserted_at]]
               )

      assert Enum.map(result.records, & &1.id) == [22, 23, 21]
    end

    test "settings the server stores in its own order are not reported as drift", %{
      live: live,
      config: config
    } do
      apply_and_wait!(SortedPost, live, config)

      assert :ok = Settings.verify_applied(SortedPost, live, Scrypath.Config.resolve!(config))
      assert {:ok, report} = Scrypath.index_contract_drift(SortedPost, config)

      for {name, dimension} <- report.dimensions do
        assert dimension.details == [], "contract drift in #{name}"
      end
    end

    test "a managed reindex with cutover succeeds on an existing live index", %{
      config: config
    } do
      sync_sorted!(config)

      assert {:ok, %{cutover: true, documents: documents}} =
               Scrypath.reindex(
                 SortedPost,
                 config ++ [repo: IntegrationRepo, batch_size: 10, cutover?: true]
               )

      assert documents >= 3

      assert {:ok, result} =
               Scrypath.search(
                 SortedPost,
                 "",
                 config ++ [repo: IntegrationRepo, sort: [asc: :title]]
               )

      assert Enum.map(result.records, & &1.id) == [21, 22, 23]
    end
  end

  defp sorted_row(id, title, inserted_at) do
    %{id: id, title: title, body: "Sorted body", status: "published", inserted_at: inserted_at}
  end

  defp apply_and_wait!(schema, index, config) do
    resolved = Scrypath.Config.resolve!(config)

    assert {:ok, %{task: task}} = Scrypath.Meilisearch.apply_settings(schema, index, resolved)
    assert {:ok, _task} = Tasks.wait_for_task(task, resolved)
  end

  defp sync_sorted!(config) do
    records = IntegrationRepo.all(SortedPost)

    assert {:ok, %{status: :completed}} =
             Scrypath.sync_records(SortedPost, records, config ++ [sync_mode: :inline])
  end
end
