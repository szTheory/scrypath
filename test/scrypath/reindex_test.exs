defmodule Scrypath.ReindexTest do
  use ExUnit.Case, async: true

  import ExUnit.CaptureLog

  def capture_reindex_event(event, measurements, metadata, parent) do
    send(parent, {:telemetry_event, event, measurements, metadata})
  end

  def capture_settings_verified(event, measurements, metadata, parent) do
    send(parent, {:telemetry_span, event, measurements, metadata})
  end

  defmodule ReindexRankingFullSchema do
    use Ecto.Schema

    use Scrypath,
      fields: [:title],
      settings: %{
        ranking_rules: [:words, :typo, :proximity, :attribute, :sort, :exactness]
      }

    schema "reindex_ranking_full" do
      field(:title, :string)
    end
  end

  defmodule ReindexRankingPartialSchema do
    use Ecto.Schema

    use Scrypath,
      fields: [:title],
      settings: %{ranking_rules: [:typo, :proximity]}

    schema "reindex_ranking_partial" do
      field(:title, :string)
    end
  end

  defmodule ReindexRankingPartialOptOutSchema do
    use Ecto.Schema

    use Scrypath,
      fields: [:title],
      settings: %{
        ranking_rules: [:typo, :proximity],
        ranking_rules_strict?: false
      }

    schema "reindex_ranking_partial_opt_out" do
      field(:title, :string)
    end
  end

  defmodule ReindexRankingSynonymsOnlySchema do
    use Ecto.Schema

    use Scrypath,
      fields: [:title],
      settings: %{synonyms: [["nyc", "new york"]]}

    schema "reindex_ranking_synonyms_only" do
      field(:title, :string)
    end
  end

  defmodule ReindexRankingExtraSchema do
    use Ecto.Schema

    use Scrypath,
      fields: [:title],
      settings: %{
        ranking_rules: [
          :words,
          :typo,
          :proximity,
          :attribute,
          :sort,
          :exactness,
          "custom:asc"
        ]
      }

    schema "reindex_ranking_extra" do
      field(:title, :string)
    end
  end

  defmodule RecordingMeilisearch do
    alias Scrypath.Operations

    def index_name(schema_module, config) do
      prefix = Keyword.get(config, :index_prefix) || "scrypath"
      schema_name = schema_module |> Module.split() |> List.last() |> Macro.underscore()

      "#{prefix}_#{schema_name}"
    end

    # The live index exists and the target does not, so a rebuild starts at the create.
    def get_index(index_name, config) do
      if index_name == config[:target_index] do
        {:error, {:http_error, 404, %{"code" => "index_not_found"}}}
      else
        {:ok, %{"uid" => index_name, "createdAt" => "2026-01-01T00:00:00.000000000Z"}}
      end
    end

    # No rebuild against these stand-ins has anything to delete.
    def delete_index(index_name, _config), do: {:error, {:unexpected_delete, index_name}}

    def create_index(schema_module, primary_key, config) do
      send(self(), {:create_index, schema_module, primary_key, config})

      {:ok,
       %{
         live_index: "scrypath_queryable_post",
         target_index: Keyword.get(config, :target_index, "scrypath_queryable_post__reindex"),
         task:
           Operations.task_from_backend(%{
             uid: 10,
             status: "enqueued",
             indexUid: Keyword.get(config, :target_index, "scrypath_queryable_post__reindex"),
             type: "indexCreation"
           })
       }}
    end

    def apply_settings(schema_module, index_name, config) do
      send(self(), {:apply_settings, schema_module, index_name, config})

      {:ok,
       %{
         index: index_name,
         settings: Keyword.get(config, :settings, %{}),
         task:
           Operations.task_from_backend(%{
             uid: 11,
             status: "enqueued",
             indexUid: index_name,
             type: "settingsUpdate"
           })
       }}
    end

    def swap_indexes(schema_module, config) do
      send(self(), {:swap_indexes, schema_module, config})

      {:ok,
       %{
         live_index: "scrypath_queryable_post",
         target_index: Keyword.get(config, :target_index, "scrypath_queryable_post__reindex"),
         task:
           Operations.task_from_backend(%{
             uid: 12,
             status: "enqueued",
             indexUid: Keyword.get(config, :target_index, "scrypath_queryable_post__reindex"),
             type: "indexSwap"
           })
       }}
    end
  end

  defmodule FutureTaskBackend do
    alias Scrypath.Operations

    def index_name(schema_module, config) do
      RecordingMeilisearch.index_name(schema_module, config)
    end

    defdelegate get_index(index_name, config), to: RecordingMeilisearch
    defdelegate delete_index(index_name, config), to: RecordingMeilisearch

    def create_index(schema_module, primary_key, config) do
      send(self(), {:create_index, schema_module, primary_key, config})

      {:ok,
       %{
         live_index: "scrypath_queryable_post",
         target_index: Keyword.get(config, :target_index, "scrypath_queryable_post__reindex"),
         task:
           Operations.task_from_backend(
             %{
               uid: 110,
               status: "enqueued",
               indexUid: Keyword.get(config, :target_index, "scrypath_queryable_post__reindex"),
               type: "indexCreation"
             },
             source: :future_backend
           )
       }}
    end

    def apply_settings(schema_module, index_name, config) do
      send(self(), {:apply_settings, schema_module, index_name, config})

      {:ok,
       %{
         index: index_name,
         settings: Keyword.get(config, :settings, %{}),
         task:
           Operations.task_from_backend(
             %{uid: 111, status: "enqueued", indexUid: index_name, type: "settingsUpdate"},
             source: :future_backend
           )
       }}
    end

    def swap_indexes(schema_module, config) do
      send(self(), {:swap_indexes, schema_module, config})

      {:ok,
       %{
         live_index: "scrypath_queryable_post",
         target_index: Keyword.get(config, :target_index, "scrypath_queryable_post__reindex"),
         task:
           Operations.task_from_backend(
             %{
               uid: 112,
               status: "enqueued",
               indexUid: Keyword.get(config, :target_index, "scrypath_queryable_post__reindex"),
               type: "indexSwap"
             },
             source: :future_backend
           )
       }}
    end
  end

  defmodule RawTaskBackend do
    defdelegate get_index(index_name, config), to: RecordingMeilisearch
    defdelegate delete_index(index_name, config), to: RecordingMeilisearch

    def create_index(schema_module, primary_key, config) do
      send(self(), {:create_index, schema_module, primary_key, config})

      {:ok,
       %{
         live_index: "scrypath_queryable_post",
         target_index: Keyword.get(config, :target_index, "scrypath_queryable_post__reindex"),
         task: %{
           uid: 210,
           status: "enqueued",
           index_uid: Keyword.get(config, :target_index, "scrypath_queryable_post__reindex"),
           type: "indexCreation"
         }
       }}
    end

    def apply_settings(schema_module, index_name, config) do
      send(self(), {:apply_settings, schema_module, index_name, config})

      {:ok,
       %{
         index: index_name,
         settings: Keyword.get(config, :settings, %{}),
         task: %{uid: 211, status: "enqueued", index_uid: index_name, type: "settingsUpdate"}
       }}
    end

    def swap_indexes(schema_module, config) do
      send(self(), {:swap_indexes, schema_module, config})

      {:ok,
       %{
         live_index: "scrypath_queryable_post",
         target_index: Keyword.get(config, :target_index, "scrypath_queryable_post__reindex"),
         task: %{
           uid: 212,
           status: "enqueued",
           index_uid: Keyword.get(config, :target_index, "scrypath_queryable_post__reindex"),
           type: "indexSwap"
         }
       }}
    end
  end

  defmodule RecordingTaskClient do
    alias Scrypath.Meilisearch.Settings

    def task(task_uid, _config) do
      send(self(), {:task_wait, task_uid})

      {:ok,
       %{
         uid: task_uid,
         status: "succeeded",
         indexUid: "waited_#{task_uid}",
         type: "documentAdditionOrUpdate"
       }}
    end

    def get_settings(index, config) do
      send(self(), {:get_settings, index, config})

      cond do
        response = Keyword.get(config, :__get_settings_response__) ->
          response

        schema = Keyword.get(config, :_scrypath_schema) ->
          wire =
            schema
            |> Settings.resolve(config)
            |> Settings.translate_settings()

          {:ok, wire}

        true ->
          {:ok, %{}}
      end
    end
  end

  defmodule RecordingBackfill do
    alias Scrypath.Operations
    alias Scrypath.Operations.Result

    def run(schema_module, config) do
      send(self(), {:backfill, schema_module, config})

      {:ok,
       %{
         index: Keyword.fetch!(config, :index_name),
         batches: 3,
         documents: 7,
         batch_results: [
           Result.new(
             mode: :manual,
             status: :accepted,
             document_count: 3,
             metadata: %{index: Keyword.fetch!(config, :index_name)},
             task:
               Operations.task_from_backend(%{
                 uid: 21,
                 status: "enqueued",
                 indexUid: Keyword.fetch!(config, :index_name),
                 type: "documentAdditionOrUpdate"
               })
           ),
           Result.new(
             mode: :manual,
             status: :accepted,
             document_count: 2,
             metadata: %{index: Keyword.fetch!(config, :index_name)},
             task:
               Operations.task_from_backend(%{
                 uid: 22,
                 status: "enqueued",
                 indexUid: Keyword.fetch!(config, :index_name),
                 type: "documentAdditionOrUpdate"
               })
           ),
           Result.new(
             mode: :manual,
             status: :accepted,
             document_count: 2,
             metadata: %{index: Keyword.fetch!(config, :index_name)},
             task:
               Operations.task_from_backend(%{
                 uid: 23,
                 status: "enqueued",
                 indexUid: Keyword.fetch!(config, :index_name),
                 type: "documentAdditionOrUpdate"
               })
           )
         ]
       }}
    end
  end

  defmodule OmittingBackfill do
    def run(schema_module, config) do
      {:ok, result} = RecordingBackfill.run(schema_module, config)
      {:ok, Map.put(result, :omitted, 3)}
    end
  end

  # Mirrors Scrypath.Backfill's public batch shape after D-02: one page written
  # in three chunks reports every chunk task under tasks: and the last as task:.
  # Statuses come from :chunk_statuses in the calling process.
  defmodule ChunkedBackfill do
    # The real reindex backfill writes into a fresh target and submits no deletes; a
    # test can still put delete chunk tasks on the batch through :chunk_delete_uids.
    defp put_delete_tasks(batch, index) do
      case Process.get(:chunk_delete_uids, []) do
        [] ->
          batch

        uids ->
          delete_tasks =
            Enum.map(uids, fn uid ->
              %{
                uid: uid,
                status: :enqueued,
                index_uid: index,
                type: "documentDeletion",
                raw: %{}
              }
            end)

          Map.merge(batch, %{delete_task: List.last(delete_tasks), delete_tasks: delete_tasks})
      end
    end

    def run(schema_module, config) do
      send(self(), {:backfill, schema_module, config})
      index = Keyword.fetch!(config, :index_name)
      statuses = Process.get(:chunk_statuses, [:enqueued, :enqueued, :enqueued])

      tasks =
        statuses
        |> Enum.with_index(31)
        |> Enum.map(fn {status, uid} ->
          %{
            uid: uid,
            status: status,
            index_uid: index,
            type: "documentAdditionOrUpdate",
            raw: %{}
          }
        end)

      {:ok,
       %{
         index: index,
         batches: 1,
         documents: 2500,
         removed: 0,
         mode: :manual,
         batch_results: [
           %{
             index: index,
             documents: 2500,
             removed: 0,
             last_primary_key: 2500,
             task: List.last(tasks),
             tasks: tasks
           }
           |> put_delete_tasks(index)
         ]
       }}
    end
  end

  defmodule PassiveBackend do
    def index_name(schema_module, config) do
      RecordingMeilisearch.index_name(schema_module, config)
    end
  end

  test "reindex creates target index, applies settings, backfills, and cuts over in order" do
    assert {:ok,
            %{
              live_index: "scrypath_queryable_post",
              target_index: "posts_rebuild_v2",
              settings_applied: true,
              batches: 3,
              documents: 7,
              cutover: true
            }} =
             Scrypath.reindex(QueryablePost,
               backend: RecordingMeilisearch,
               repo: Scrypath.BackfillTest.BackfillRepo,
               batch_size: 100,
               target_index: "posts_rebuild_v2",
               settings: %{searchableAttributes: ["title"]},
               meilisearch_client: RecordingTaskClient,
               meilisearch: RecordingMeilisearch,
               backfill: RecordingBackfill
             )

    assert_receive {:create_index, QueryablePost, :id, create_config}
    assert create_config[:target_index] == "posts_rebuild_v2"

    assert_receive {:apply_settings, QueryablePost, "posts_rebuild_v2", settings_config}
    assert settings_config[:target_index] == "posts_rebuild_v2"

    assert_receive {:get_settings, "posts_rebuild_v2", verify_config}
    assert verify_config[:target_index] == "posts_rebuild_v2"

    assert_receive {:backfill, QueryablePost, backfill_config}
    assert backfill_config[:index_name] == "posts_rebuild_v2"

    assert_receive {:swap_indexes, QueryablePost, swap_config}
    assert swap_config[:target_index] == "posts_rebuild_v2"
    assert_received {:task_wait, 10}
    assert_received {:task_wait, 11}
    assert_received {:task_wait, 21}
    assert_received {:task_wait, 22}
    assert_received {:task_wait, 23}
    assert_received {:task_wait, 12}
  end

  test "reindex with cutover?: false leaves the live index untouched and returns target counts" do
    assert {:ok,
            %{
              live_index: "scrypath_queryable_post",
              target_index: "scrypath_queryable_post__reindex",
              settings_applied: true,
              batches: 3,
              documents: 7,
              cutover: false
            }} =
             Scrypath.reindex(QueryablePost,
               backend: RecordingMeilisearch,
               repo: Scrypath.BackfillTest.BackfillRepo,
               batch_size: 100,
               cutover?: false,
               meilisearch_client: RecordingTaskClient,
               meilisearch: RecordingMeilisearch,
               backfill: RecordingBackfill
             )

    refute_received {:swap_indexes, _, _}
    assert_receive {:create_index, QueryablePost, :id, _}
    assert_receive {:apply_settings, QueryablePost, "scrypath_queryable_post__reindex", _}
    assert_receive {:get_settings, "scrypath_queryable_post__reindex", _}
    assert_receive {:backfill, QueryablePost, backfill_config}
    assert backfill_config[:index_name] == "scrypath_queryable_post__reindex"
    assert_received {:task_wait, 10}
    assert_received {:task_wait, 11}
    assert_received {:task_wait, 21}
    assert_received {:task_wait, 22}
    assert_received {:task_wait, 23}
  end

  test "reindex marks the backfill as a fresh target and reports omitted records" do
    opts = [
      backend: RecordingMeilisearch,
      repo: Scrypath.BackfillTest.BackfillRepo,
      batch_size: 100,
      cutover?: false,
      meilisearch_client: RecordingTaskClient,
      meilisearch: RecordingMeilisearch
    ]

    assert {:ok, result} = Scrypath.reindex(QueryablePost, opts ++ [backfill: RecordingBackfill])
    assert result.omitted == 0
    refute Map.has_key?(result, :removed)

    assert_receive {:backfill, QueryablePost, backfill_config}
    assert backfill_config[:_scrypath_fresh_target] == true

    assert {:ok, %{omitted: 3}} =
             Scrypath.reindex(QueryablePost, opts ++ [backfill: OmittingBackfill])
  end

  test "reindex keys a composite-primary-key target index by the document id field" do
    assert {:ok, %{cutover: false}} =
             Scrypath.reindex(Scrypath.TestSupport.LoaderBackfill.Membership,
               backend: RecordingMeilisearch,
               repo: Scrypath.BackfillTest.BackfillRepo,
               batch_size: 100,
               cutover?: false,
               meilisearch_client: RecordingTaskClient,
               meilisearch: RecordingMeilisearch,
               backfill: RecordingBackfill
             )

    assert_receive {:create_index, Scrypath.TestSupport.LoaderBackfill.Membership, :id, _}
  end

  test "reindex exposes the workflow result fields operators need to inspect what happened" do
    assert {:ok, result} =
             Scrypath.reindex(QueryablePost,
               backend: RecordingMeilisearch,
               repo: Scrypath.BackfillTest.BackfillRepo,
               batch_size: 100,
               cutover?: false,
               meilisearch_client: RecordingTaskClient,
               meilisearch: RecordingMeilisearch,
               backfill: RecordingBackfill
             )

    assert Map.has_key?(result, :live_index)
    assert Map.has_key?(result, :target_index)
    assert Map.has_key?(result, :settings_applied)
    assert Map.has_key?(result, :batches)
    assert Map.has_key?(result, :documents)
    assert Map.has_key?(result, :cutover)
  end

  test "reindex waits through seam-owned task references instead of backend identity" do
    assert {:ok, %{cutover: false, target_index: "passive_posts"}} =
             Scrypath.reindex(QueryablePost,
               backend: PassiveBackend,
               repo: Scrypath.BackfillTest.BackfillRepo,
               batch_size: 100,
               target_index: "passive_posts",
               cutover?: false,
               meilisearch_client: RecordingTaskClient,
               meilisearch: RecordingMeilisearch,
               backfill: RecordingBackfill
             )

    assert_receive {:create_index, QueryablePost, :id, create_config}
    assert create_config[:target_index] == "passive_posts"

    assert_receive {:apply_settings, QueryablePost, "passive_posts", _}
    assert_receive {:get_settings, "passive_posts", _}
    assert_receive {:backfill, QueryablePost, backfill_config}
    assert backfill_config[:index_name] == "passive_posts"
    assert_received {:task_wait, 10}
    assert_received {:task_wait, 11}
    assert_received {:task_wait, 21}
    assert_received {:task_wait, 22}
    assert_received {:task_wait, 23}
  end

  test "reindex skips meilisearch polling for non-meilisearch seam tasks" do
    assert {:ok, %{cutover: false, target_index: "future_posts"}} =
             Scrypath.reindex(QueryablePost,
               backend: PassiveBackend,
               repo: Scrypath.BackfillTest.BackfillRepo,
               batch_size: 100,
               target_index: "future_posts",
               cutover?: false,
               meilisearch_client: RecordingTaskClient,
               meilisearch: FutureTaskBackend,
               backfill: RecordingBackfill
             )

    assert_receive {:create_index, QueryablePost, :id, create_config}
    assert create_config[:target_index] == "future_posts"
    assert_receive {:apply_settings, QueryablePost, "future_posts", _}
    assert_receive {:get_settings, "future_posts", _}
    assert_receive {:backfill, QueryablePost, backfill_config}
    assert backfill_config[:index_name] == "future_posts"
    refute_received {:task_wait, 110}
    refute_received {:task_wait, 111}
    refute_received {:task_wait, 112}
    assert_received {:task_wait, 21}
    assert_received {:task_wait, 22}
    assert_received {:task_wait, 23}
  end

  test "reindex normalizes raw meilisearch task maps before waiting" do
    assert {:ok, %{cutover: true, target_index: "raw_tasks_posts"}} =
             Scrypath.reindex(QueryablePost,
               backend: PassiveBackend,
               repo: Scrypath.BackfillTest.BackfillRepo,
               batch_size: 100,
               target_index: "raw_tasks_posts",
               meilisearch_client: RecordingTaskClient,
               meilisearch: RawTaskBackend,
               backfill: RecordingBackfill
             )

    assert_receive {:create_index, QueryablePost, :id, create_config}
    assert create_config[:target_index] == "raw_tasks_posts"
    assert_receive {:apply_settings, QueryablePost, "raw_tasks_posts", _}
    assert_receive {:get_settings, "raw_tasks_posts", _}
    assert_receive {:backfill, QueryablePost, backfill_config}
    assert backfill_config[:index_name] == "raw_tasks_posts"
    assert_receive {:swap_indexes, QueryablePost, swap_config}
    assert swap_config[:target_index] == "raw_tasks_posts"
    assert_received {:task_wait, 210}
    assert_received {:task_wait, 211}
    assert_received {:task_wait, 21}
    assert_received {:task_wait, 22}
    assert_received {:task_wait, 23}
    assert_received {:task_wait, 212}
  end

  describe "verify step (TUNE-03, TUNE-05, D-03)" do
    @base [
      backend: RecordingMeilisearch,
      repo: Scrypath.BackfillTest.BackfillRepo,
      batch_size: 100,
      meilisearch_client: RecordingTaskClient,
      meilisearch: RecordingMeilisearch,
      backfill: RecordingBackfill,
      cutover?: false,
      meilisearch_url: "http://localhost:7700"
    ]

    test "atom ranking_rules match the rule names the server returns" do
      # The server answers with strings. Written by hand: the echoing client above would answer
      # with the declared atoms and pass on any comparison.
      server_wire = %{
        "rankingRules" => ["words", "typo", "proximity", "attribute", "sort", "exactness"]
      }

      assert {:ok, %{settings_applied: true}} =
               Scrypath.reindex(
                 ReindexRankingFullSchema,
                 @base ++
                   [
                     target_index: "atom_rules_posts",
                     __get_settings_response__: {:ok, server_wire}
                   ]
               )
    end

    test "settings drift blocks cutover" do
      drift_opts =
        @base ++
          [
            target_index: "drift_posts",
            settings: %{synonyms: [["nyc", "new york"]]}
          ]

      {extra, core} = Keyword.split(drift_opts, [:__get_settings_response__])
      core = Keyword.drop(core, [:meilisearch, :backfill])
      validated = Scrypath.Options.validate_reindex_options!(core) |> Keyword.merge(extra)

      declared_wire =
        QueryablePost
        |> Scrypath.Meilisearch.Settings.resolve(validated)
        |> Scrypath.Meilisearch.Settings.translate_settings()

      bad_wire = Map.put(declared_wire, "synonyms", %{"nyc" => ["wrong"]})

      assert {:error, {:settings_drift, drift}} =
               Scrypath.reindex(
                 QueryablePost,
                 drift_opts ++ [__get_settings_response__: {:ok, bad_wire}]
               )

      assert drift != []
      refute_received {:swap_indexes, _, _}
    end

    test "verify transport error other than drift short-circuits reindex" do
      assert {:error, :econnrefused} =
               Scrypath.reindex(
                 QueryablePost,
                 @base ++
                   [
                     target_index: "conn_posts",
                     __get_settings_response__: {:error, :econnrefused}
                   ]
               )

      refute_received {:swap_indexes, _, _}
    end

    test "skip_settings_verification? skips verify and emits telemetry + warning" do
      parent = self()
      handler_id = "reindex-test-verify-skipped-#{System.unique_integer([:positive])}"

      :ok =
        :telemetry.attach(
          handler_id,
          [:scrypath, :reindex, :verify_skipped],
          &__MODULE__.capture_reindex_event/4,
          parent
        )

      log =
        capture_log(fn ->
          assert {:ok, %{}} =
                   Scrypath.reindex(
                     QueryablePost,
                     @base ++
                       [
                         target_index: "skip_verify_posts",
                         skip_settings_verification?: true
                       ]
                   )
        end)

      assert log =~ "skip_settings_verification?"

      assert_receive {:telemetry_event, [:scrypath, :reindex, :verify_skipped], %{},
                      %{reason: :user_opt_out}}

      refute_received {:get_settings, _, _}
      :telemetry.detach(handler_id)
    end

    test "successful verify emits settings_verified span" do
      parent = self()
      handler_id = "reindex-test-settings-verified-#{System.unique_integer([:positive])}"

      :ok =
        :telemetry.attach_many(
          handler_id,
          [
            [:scrypath, :reindex, :settings_verified, :start],
            [:scrypath, :reindex, :settings_verified, :stop]
          ],
          &__MODULE__.capture_settings_verified/4,
          parent
        )

      assert {:ok, %{}} =
               Scrypath.reindex(
                 QueryablePost,
                 @base ++ [target_index: "verify_ok_posts"]
               )

      assert_receive {:telemetry_span, [:scrypath, :reindex, :settings_verified, :start], _, _}

      assert_receive {:telemetry_span, [:scrypath, :reindex, :settings_verified, :stop], _,
                      %{result: :parity}}

      :telemetry.detach(handler_id)
    end

    test "index not found on verify surfaces to caller" do
      assert {:error, :index_not_found} =
               Scrypath.reindex(
                 QueryablePost,
                 @base ++
                   [
                     target_index: "missing_posts",
                     __get_settings_response__: {:error, {:http_error, 404, "x"}}
                   ]
               )
    end
  end

  describe "ranking_rules reindex-time safety rail (TUNE-04)" do
    @base [
      backend: RecordingMeilisearch,
      repo: Scrypath.BackfillTest.BackfillRepo,
      batch_size: 100,
      meilisearch_client: RecordingTaskClient,
      meilisearch: RecordingMeilisearch,
      backfill: RecordingBackfill,
      cutover?: false,
      meilisearch_url: "http://localhost:7700"
    ]

    test "full default ranking_rules passes guard" do
      assert {:ok, _} = Scrypath.reindex(ReindexRankingFullSchema, @base ++ [target_index: "rf1"])
    end

    test "partial ranking with strict opt-out passes" do
      assert {:ok, _} =
               Scrypath.reindex(ReindexRankingPartialOptOutSchema, @base ++ [target_index: "rf2"])
    end

    test "partial ranking without opt-out raises before with chain" do
      err =
        assert_raise ArgumentError, fn ->
          Scrypath.reindex(ReindexRankingPartialSchema, @base ++ [target_index: "rf3"])
        end

      assert err.message =~ "ranking_rules is missing"
      assert err.message =~ "words"
      assert err.message =~ "ranking_rules_strict?: false"
    end

    test "schema without ranking_rules key skips guard" do
      assert {:ok, _} =
               Scrypath.reindex(ReindexRankingSynonymsOnlySchema, @base ++ [target_index: "rf4"])
    end

    test "extra ranking rules beyond defaults are allowed" do
      assert {:ok, _} =
               Scrypath.reindex(ReindexRankingExtraSchema, @base ++ [target_index: "rf5"])
    end
  end

  describe "chunked backfill batches" do
    @chunked_opts [
      backend: RecordingMeilisearch,
      repo: Scrypath.BackfillTest.BackfillRepo,
      batch_size: 5000,
      target_index: "posts_rebuild_chunked",
      meilisearch_client: RecordingTaskClient,
      meilisearch: RecordingMeilisearch,
      backfill: ChunkedBackfill,
      inline_poll_interval: 1
    ]

    test "reindex waits on every chunk task of a batch before cutover" do
      assert {:ok, %{cutover: true, documents: 2500}} =
               Scrypath.reindex(QueryablePost, @chunked_opts)

      assert_received {:task_wait, 31}
      assert_received {:task_wait, 32}
      assert_received {:task_wait, 33}
      assert_received {:swap_indexes, QueryablePost, _swap_config}
    end

    test "reindex waits on every delete chunk task of a batch before cutover (WR-04)" do
      Process.put(:chunk_delete_uids, [41, 42])

      assert {:ok, %{cutover: true}} = Scrypath.reindex(QueryablePost, @chunked_opts)

      assert_received {:task_wait, 33}
      assert_received {:task_wait, 41}
      assert_received {:task_wait, 42}
      assert_received {:swap_indexes, QueryablePost, _swap_config}
    end

    test "a failed earlier chunk task stops the reindex before cutover" do
      Process.put(:chunk_statuses, [:failed, :enqueued, :enqueued])

      assert {:error, {:task_failed, %{id: 31}}} =
               Scrypath.reindex(QueryablePost, @chunked_opts)

      refute_received {:task_wait, 32}
      refute_received {:task_wait, 33}
      refute_received {:swap_indexes, _, _}
    end
  end

  # The cases below run the real `Scrypath.Meilisearch` over a stand-in that keeps indexes,
  # so each one starts from what the server holds and checks what it holds afterwards.

  defmodule WritingBackfill do
    alias Scrypath.Meilisearch.TaskPayload

    def run(_schema_module, config) do
      index = Keyword.fetch!(config, :index_name)
      client = Keyword.fetch!(config, :meilisearch_client)
      {:ok, response} = client.upsert_documents(index, [], config)
      {:ok, task} = TaskPayload.normalize(response)

      {:ok, %{batches: 1, documents: 0, batch_results: [%{task: task}]}}
    end
  end

  alias Scrypath.TestSupport.StatefulIndexClient, as: Server

  @live "tenant_queryable_post"
  @target "tenant_queryable_post__reindex"

  defp managed_reindex(opts \\ []) do
    Scrypath.reindex(
      QueryablePost,
      Keyword.merge(
        [
          backend: Scrypath.Meilisearch,
          repo: Scrypath.BackfillTest.BackfillRepo,
          batch_size: 100,
          index_prefix: "tenant",
          meilisearch_url: "http://localhost:7700",
          meilisearch_client: Server,
          backfill: WritingBackfill,
          inline_poll_interval: 1,
          inline_timeout: 20
        ],
        opts
      )
    )
  end

  defp assert_refused_as_before(result) do
    assert {:error, {:task_failed, task}} = result
    assert task.raw["error"]["code"] == "index_already_exists"
  end

  # The name a run claims a leftover under: the target and its creation time in microseconds.
  defp claim_name(target) do
    {:ok, created_at, _offset} = DateTime.from_iso8601(Server.index(target)["createdAt"])
    "#{target}__claim_#{DateTime.to_unix(created_at, :microsecond)}"
  end

  # Index requests in order, without the task polls.
  defp index_requests, do: Enum.reject(Server.requests(), &match?({:task, _}, &1))

  defp deletes, do: for({:delete_index, uid} <- Server.requests(), do: uid)

  defp creates, do: for({:create_index, uid} <- Server.requests(), do: uid)

  describe "first and repeated managed reindex" do
    setup do
      Server.start!()
      :ok
    end

    test "a second managed reindex after a successful one succeeds" do
      Server.put_index(@live, primary_key: "id")

      assert {:ok, %{cutover: true}} = managed_reindex()
      assert {:ok, %{cutover: true}} = managed_reindex()

      assert Server.uids() == [@live, @target]
    end

    test "a first managed reindex with no live index creates the live index before the target" do
      assert {:ok, %{cutover: true}} = managed_reindex()

      assert creates() == [@live, @target]
      assert Server.index(@live)["primaryKey"] == "id"
      assert deletes() == []
    end

    test "a live index another writer creates during that step counts as present" do
      Process.put({:after_get, @live}, fn ->
        # The other writer lands between the two reads of the live name and its create.
        Process.put({:after_get, @live}, fn -> Server.put_index(@live, primary_key: "id") end)
      end)

      assert {:ok, %{cutover: true}} = managed_reindex()
      assert creates() == [@live, @target]
    end

    test "cutover?: false creates no live index" do
      assert {:ok, %{cutover: false}} = managed_reindex(cutover?: false)

      assert Server.uids() == [@target]
    end
  end

  describe "concurrent rebuild guard" do
    setup do
      Server.start!()
      Server.put_index(@target)
      Server.put_index(@live)
      :ok
    end

    test "a run holding an old read never deletes the index another run built meanwhile" do
      first_build = Server.index(@target)

      # Another run deletes the leftover and creates its own build under the same name after
      # this run has read the leftover.
      Process.put({:after_get, @target}, fn ->
        Server.drop_index(@target)
        Server.put_index(@target)
        Process.put(:other_run_build, Server.index(@target))
      end)

      assert_refused_as_before(managed_reindex())

      assert Server.index(@target) == Process.get(:other_run_build, first_build)
      refute @target in deletes()

      # A run that read the leftover has seen the other run's build replace it.
      assert Process.get(:other_run_build) != nil or
               {:get_index, @target} not in Server.requests()
    end

    test "a held claim leaves the target untouched and refuses as before" do
      leftover = Server.index(@target)
      claim = claim_name(@target)
      Server.put_index(claim)

      assert_refused_as_before(managed_reindex())

      assert Server.index(@target) == leftover
      assert deletes() == []
      assert Server.index(claim)
    end
  end

  describe "leftover refusals" do
    setup do
      Server.start!()
      :ok
    end

    defp assert_kept(target, opts \\ []) do
      leftover = Server.index(target)

      assert_refused_as_before(managed_reindex(opts))

      assert Server.index(target) == leftover
      assert deletes() == []
    end

    test "a leftover newer than the live index is refused and kept" do
      Server.put_index(@live)
      Server.put_index(@target)

      assert_kept(@target)
    end

    test "a leftover with a missing creation time is refused and kept" do
      Server.put_index(@target, created_at: nil)
      Server.put_index(@live)

      assert_kept(@target)
    end

    test "a leftover with an unreadable creation time is refused and kept" do
      Server.put_index(@target, created_at: "yesterday")
      Server.put_index(@live)

      assert_kept(@target)
    end

    test "a live index with no creation time keeps the leftover" do
      Server.put_index(@target)
      Server.put_index(@live, created_at: nil)

      assert_kept(@target)
    end

    test "an older index named by target_index: is never deleted" do
      Server.put_index("tenant_queryable_post_manual")
      Server.put_index(@live)

      assert_kept("tenant_queryable_post_manual", target_index: "tenant_queryable_post_manual")
    end

    test "target_index: equal to the live index is never deleted" do
      Server.put_index(@live)

      assert_kept(@live, target_index: @live)
    end

    test "with no live index before the run nothing is deleted" do
      Server.put_index(@target)

      assert_kept(@target)
    end
  end

  describe "claim release" do
    setup do
      Server.start!()
      Server.put_index(@target)
      Server.put_index(@live)
      %{claim: claim_name(@target), leftover: Server.index(@target)}
    end

    test "a delete timeout keeps the claim", %{claim: claim, leftover: leftover} do
      Process.put({:delete_outcome, @target}, :timeout)

      assert {:error, {:timeout, _task}} = managed_reindex()

      assert Server.index(claim)
      assert Server.index(@target) == leftover
      assert deletes() == [@target]
    end

    test "an older leftover is deleted only while its claim is held", %{claim: claim} do
      assert {:ok, %{cutover: true}} = managed_reindex()

      assert Enum.take(index_requests(), 7) == [
               {:get_index, @live},
               {:get_index, @target},
               {:create_index, claim},
               {:get_index, @target},
               {:delete_index, @target},
               {:delete_index, claim},
               {:create_index, @target}
             ]

      assert Server.uids() == [@live, @target]
    end

    test "a delete request that fails keeps the claim", %{claim: claim} do
      Process.put({:delete_outcome, @target}, :unanswered)

      assert {:error, {:transport_error, _}} = managed_reindex()

      assert Server.index(claim)
      assert deletes() == [@target]
    end

    test "a failed delete releases the claim and returns the error", %{
      claim: claim,
      leftover: leftover
    } do
      Process.put({:delete_outcome, @target}, {:failed, "internal"})

      assert {:error, {:task_failed, task}} = managed_reindex()
      assert task.raw["error"]["code"] == "internal"

      refute Server.index(claim)
      assert Server.index(@target) == leftover
      assert creates() == [claim]
    end

    test "a leftover that is already gone releases the claim and the run goes on", %{claim: claim} do
      Process.put({:delete_outcome, @target}, :already_gone)

      assert {:ok, %{cutover: true}} = managed_reindex()

      refute Server.index(claim)
      assert deletes() == [@target, claim]
    end

    test "a claim that cannot be deleted is logged and the run goes on", %{claim: claim} do
      Process.put({:delete_outcome, claim}, {:failed, "internal"})

      log = capture_log(fn -> assert {:ok, %{cutover: true}} = managed_reindex() end)

      assert log =~ claim
      assert Server.index(claim)
    end
  end
end
