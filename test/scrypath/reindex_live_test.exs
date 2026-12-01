defmodule Scrypath.ReindexLiveTest do
  # Primary keys, managed reindex and the age rule against a keyed Meilisearch. Every test
  # uses a prefix no earlier run has used, because a persistent server keeps task history
  # after an index is deleted.
  use ExUnit.Case, async: false

  alias Scrypath.TestSupport.IntegrationRepo
  alias Scrypath.TestSupport.MeilisearchIntegration

  @moduletag :integration

  # Two attributes end in "id", so the server cannot guess the primary key.
  defmodule TenantPost do
    use Ecto.Schema

    use Scrypath, fields: [:title, :tenant_id]

    schema "tenant_posts" do
      field(:title, :string)
      field(:tenant_id, :integer)
    end
  end

  # Only `tenant_id` ends in "id", so a guessing server keys both records on the tenant.
  defmodule SlugPost do
    use Ecto.Schema

    use Scrypath, fields: [:title, :tenant_id], document_id: :slug

    schema "slug_posts" do
      field(:slug, :string)
      field(:title, :string)
      field(:tenant_id, :integer)
    end
  end

  setup_all do
    key = MeilisearchIntegration.require_keyed_server!()
    database = MeilisearchIntegration.setup_repo!()
    on_exit(fn -> MeilisearchIntegration.cleanup_repo!(database) end)

    %{key: key}
  end

  setup %{key: key} do
    MeilisearchIntegration.reset_repo!()
    prefix = MeilisearchIntegration.unique_prefix("scrypath-reindex")

    # Claim indexes share the prefix, so everything a test left behind goes with it.
    on_exit(fn ->
      prefix |> MeilisearchIntegration.index_uids!() |> MeilisearchIntegration.delete_indexes()
    end)

    config = [
      backend: Scrypath.Meilisearch,
      index_prefix: prefix,
      meilisearch_url: MeilisearchIntegration.meilisearch_url!(),
      meilisearch_api_key: key,
      inline_timeout: 30_000
    ]

    live = "#{prefix}_queryable_post"

    %{config: config, prefix: prefix, live: live, target: "#{live}__reindex"}
  end

  describe "fresh install" do
    test "a schema that projects id and tenant_id syncs its first record", %{
      config: config,
      prefix: prefix
    } do
      sync_inline!(TenantPost, %TenantPost{id: 1, title: "First", tenant_id: 7}, config)

      assert MeilisearchIntegration.fetch_index!("#{prefix}_tenant_post")["primaryKey"] == "id"
      assert [%{"id" => 1}] = hits(TenantPost, config)
    end

    test "a schema keyed by slug keeps two records as two documents", %{
      config: config,
      prefix: prefix
    } do
      for {id, slug} <- [{1, "first"}, {2, "second"}] do
        sync_inline!(SlugPost, %SlugPost{id: id, slug: slug, title: slug, tenant_id: 7}, config)
      end

      assert MeilisearchIntegration.fetch_index!("#{prefix}_slug_post")["primaryKey"] == "slug"

      assert SlugPost |> hits(config) |> Enum.map(& &1["slug"]) |> Enum.sort() ==
               ["first", "second"]
    end

    test "a keyless empty index accepts the first write and takes the document id as its key", %{
      config: config,
      prefix: prefix
    } do
      index = "#{prefix}_tenant_post"
      MeilisearchIntegration.create_index!(index, nil)
      assert MeilisearchIntegration.fetch_index!(index)["primaryKey"] == nil

      sync_inline!(TenantPost, %TenantPost{id: 1, title: "First", tenant_id: 7}, config)

      assert MeilisearchIntegration.fetch_index!(index)["primaryKey"] == "id"
      assert [%{"id" => 1}] = hits(TenantPost, config)
    end

    test "a schema keyed by slug keeps both documents when the later record syncs first", %{
      config: config,
      prefix: prefix
    } do
      for {id, slug} <- [{2, "second"}, {1, "first"}] do
        sync_inline!(SlugPost, %SlugPost{id: id, slug: slug, title: slug, tenant_id: 7}, config)
      end

      assert MeilisearchIntegration.fetch_index!("#{prefix}_slug_post")["primaryKey"] == "slug"

      assert SlugPost |> hits(config) |> Enum.map(& &1["slug"]) |> Enum.sort() ==
               ["first", "second"]
    end

    test "a first managed reindex with no live index returns cutover: true", %{
      config: config,
      live: live
    } do
      insert_posts!()
      refute MeilisearchIntegration.index_exists?(live)

      assert {:ok, %{cutover: true, documents: 2}} = reindex(config)

      assert MeilisearchIntegration.fetch_index!(live)["primaryKey"] == "id"
      assert QueryablePost |> hits(config) |> Enum.map(& &1["id"]) |> Enum.sort() == [1, 2]
    end
  end

  describe "repeat reindex" do
    setup :live_index_first

    test "a second reindex directly after a successful one leaves no claim index", %{
      config: config,
      prefix: prefix,
      live: live,
      target: target
    } do
      assert {:ok, %{cutover: true}} = reindex(config)
      assert {:ok, %{cutover: true}} = reindex(config)

      assert MeilisearchIntegration.index_uids!(prefix) == [live, target]
    end

    test "a leftover created after the live index is refused and still exists", %{
      config: config,
      target: target
    } do
      MeilisearchIntegration.create_index!(target, "id")
      created_at = MeilisearchIntegration.fetch_index!(target)["createdAt"]

      assert {:error, {:task_failed, task}} = reindex(config)
      assert task.raw["error"]["code"] == "index_already_exists"

      assert MeilisearchIntegration.fetch_index!(target)["createdAt"] == created_at
    end
  end

  describe "cutover by index age" do
    setup :live_index_first

    test "after a reindex with cutover, reconcile reports cutover: :completed", %{config: config} do
      assert {:ok, %{cutover: true}} = reindex(config)

      assert %{observed?: true, cutover: :completed} = reconcile!(config).reindex
    end

    test "with cutover?: false it stays :not_started", %{config: config} do
      assert {:ok, %{cutover: false}} = reindex(config, cutover?: false)

      assert %{observed?: true, cutover: :not_started} = reconcile!(config).reindex
    end

    test "a failed task older than the prepared index does not mark it failed", %{
      config: config,
      target: target
    } do
      uid =
        MeilisearchIntegration.submit_task!("/indexes/#{target}/documents", [
          %{"id" => "not a valid id"}
        ])

      assert %{"status" => "failed"} = MeilisearchIntegration.await_finished_task!(uid)
      # The index goes, its task history stays under the name.
      MeilisearchIntegration.delete_index!(target)

      assert {:ok, %{cutover: false}} = reindex(config, cutover?: false)

      assert %{observed?: true, task_state: :completed} = reconcile!(config).reindex
    end
  end

  defp live_index_first(%{config: config}) do
    insert_posts!()
    # The live index exists first, so these cases do not depend on a first reindex making it.
    assert {:ok, _} = Scrypath.apply_settings(QueryablePost, config)

    :ok
  end

  defp insert_posts! do
    MeilisearchIntegration.insert_posts!(
      for id <- [1, 2] do
        %{
          id: id,
          title: "Post #{id}",
          body: "Body #{id}",
          status: "published",
          inserted_at: DateTime.utc_now()
        }
      end
    )
  end

  defp reindex(config, opts \\ []) do
    Scrypath.reindex(
      QueryablePost,
      [repo: IntegrationRepo, batch_size: 10] ++ opts ++ config
    )
  end

  defp reconcile!(config) do
    assert {:ok, report} =
             Scrypath.reconcile_sync(QueryablePost, [sync_mode: :manual] ++ config)

    report
  end

  defp sync_inline!(schema, record, config) do
    assert {:ok, %{status: :completed}} =
             Scrypath.sync_record(schema, record, [sync_mode: :inline] ++ config)
  end

  defp hits(schema, config) do
    assert {:ok, %{"hits" => hits}} = Scrypath.Meilisearch.search(schema, %{"q" => ""}, config)

    hits
  end
end
