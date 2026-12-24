defmodule Scrypath.LiveOperatorVerificationTest do
  use ExUnit.Case, async: false

  import Ecto.Query, only: [from: 2]

  alias Scrypath.Meilisearch.Tasks
  alias Scrypath.TestSupport.Guides
  alias Scrypath.TestSupport.IntegrationRepo
  alias Scrypath.TestSupport.MeilisearchIntegration

  @moduletag :integration
  @observer_process_key {__MODULE__, :request_observer_reference}

  defmodule RequestObserver do
    @observer_process_key {Scrypath.LiveOperatorVerificationTest, :request_observer_reference}

    def handle(_event_name, _measurements, metadata, {expected_owner, expected_ref}) do
      if self() == expected_owner and Process.get(@observer_process_key) == expected_ref do
        send(expected_owner, {
          :phase166_meilisearch_request,
          expected_ref,
          Map.take(metadata, [:method, :path, :index, :task_uid, :filters])
        })
      end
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
    prefix = MeilisearchIntegration.index_prefix("scrypath-op")
    live_index = "#{prefix}_queryable_post"
    target_index = "#{live_index}__reindex"

    on_exit(fn ->
      MeilisearchIntegration.delete_indexes([live_index, target_index, "#{live_index}-candidate"])
    end)

    %{
      index_prefix: prefix,
      live_index: live_index,
      target_index: target_index
    }
  end

  test "sync_status/2 reports live backend visibility while keeping queue state unobserved outside oban mode",
       %{
         index_prefix: prefix,
         live_index: live_index
       } do
    MeilisearchIntegration.insert_posts!([
      %{
        id: 1,
        title: "Operator One",
        body: "Body One",
        status: "published",
        inserted_at: DateTime.utc_now()
      }
    ])

    assert {:ok, %{mode: :manual, task: %{uid: task_uid}}} =
             Scrypath.sync_record(
               QueryablePost,
               %QueryablePost{
                 id: 1,
                 title: "Operator One",
                 body: "Body One",
                 status: "published",
                 inserted_at: DateTime.utc_now()
               },
               backend: Scrypath.Meilisearch,
               index_prefix: prefix,
               sync_mode: :manual,
               meilisearch_url: MeilisearchIntegration.meilisearch_url!(),
               meilisearch_api_key: MeilisearchIntegration.meilisearch_api_key()
             )

    assert :ok = MeilisearchIntegration.wait_for_search_count!(QueryablePost, live_index, 1)

    deadline = System.monotonic_time(:millisecond) + 10_000

    MeilisearchIntegration.wait_until!(
      fn ->
        match?(
          {:ok,
           %Scrypath.Operator.Status{
             backend: %{
               last_succeeded: %Scrypath.Operator.State{id: ^task_uid, state: :completed}
             },
             queue: %{observed?: false}
           }},
          Scrypath.sync_status(QueryablePost,
            backend: Scrypath.Meilisearch,
            index_prefix: prefix,
            sync_mode: :manual,
            meilisearch_url: MeilisearchIntegration.meilisearch_url!(),
            meilisearch_api_key: MeilisearchIntegration.meilisearch_api_key()
          )
        )
      end,
      deadline,
      "expected sync_status/2 to surface completed backend visibility for #{live_index}"
    )
  end

  test "reconcile_sync/2 reports target-index visibility without mutating the live index by default",
       %{
         index_prefix: prefix,
         live_index: live_index,
         target_index: target_index
       } do
    MeilisearchIntegration.insert_posts!([
      %{
        id: 10,
        title: "Reconcile One",
        body: "Body Ten",
        status: "published",
        inserted_at: DateTime.utc_now()
      },
      %{
        id: 11,
        title: "Reconcile Two",
        body: "Body Eleven",
        status: "published",
        inserted_at: DateTime.utc_now()
      }
    ])

    # Reconcile compares the prepared index with the live one, so the live one comes first.
    MeilisearchIntegration.create_index!(live_index, "id")
    live_before = MeilisearchIntegration.fetch_index!(live_index)

    assert {:ok, %{target_index: ^target_index, cutover: false}} =
             Scrypath.reindex(QueryablePost,
               backend: Scrypath.Meilisearch,
               repo: IntegrationRepo,
               batch_size: 1,
               index_prefix: prefix,
               cutover?: false,
               meilisearch_url: MeilisearchIntegration.meilisearch_url!(),
               meilisearch_api_key: MeilisearchIntegration.meilisearch_api_key()
             )

    assert MeilisearchIntegration.index_exists?(target_index)
    assert MeilisearchIntegration.fetch_index!(live_index) == live_before

    deadline = System.monotonic_time(:millisecond) + 10_000

    report =
      MeilisearchIntegration.wait_until!(
        fn ->
          case Scrypath.reconcile_sync(QueryablePost,
                 backend: Scrypath.Meilisearch,
                 index_prefix: prefix,
                 sync_mode: :manual,
                 target_index: target_index,
                 meilisearch_url: MeilisearchIntegration.meilisearch_url!(),
                 meilisearch_api_key: MeilisearchIntegration.meilisearch_api_key()
               ) do
            {:ok,
             %Scrypath.Operator.Reconcile{
               reindex: %Scrypath.Operator.Reconcile.ReindexVisibility{observed?: true} = reindex
             } = report} ->
              {:ok, report, reindex}

            _other ->
              false
          end
        end,
        deadline,
        "expected reconcile_sync/2 to observe reindex visibility for #{target_index}"
      )

    assert {:ok, %Scrypath.Operator.Reconcile{} = reconcile, reindex} = report
    assert reconcile.index == live_index
    assert reindex.live_index == live_index
    assert reindex.target_index == target_index
    assert reindex.task_state in [:pending, :completed]
    assert reindex.cutover == :not_started
    assert MeilisearchIntegration.index_exists?(target_index)
    assert MeilisearchIntegration.fetch_index!(live_index) == live_before
  end

  @tag :bounded_repair
  test "bounded manual repair restores the selected raw document", %{
    index_prefix: prefix,
    live_index: live_index,
    target_index: target_index
  } do
    started_at = System.monotonic_time(:millisecond)
    token = unique_repair_token()
    [target, source_only, visible_control] = repair_records(token)
    source_rows = [target, source_only, visible_control]
    MeilisearchIntegration.insert_posts!(Enum.map(source_rows, &post_row/1))

    target_source = IntegrationRepo.get!(QueryablePost, target.id)
    source_only_before = IntegrationRepo.get!(QueryablePost, source_only.id)
    visible_control_before = IntegrationRepo.get!(QueryablePost, visible_control.id)
    sync_options = sync_options(prefix)
    search_options = search_options(prefix)

    {setup_result, setup_events} =
      observe_meilisearch_requests(fn ->
        Scrypath.sync_records(
          QueryablePost,
          [target_source, visible_control_before],
          sync_options
        )
      end)

    assert {:ok, %{document_ids: [target_id, control_id], task: %{uid: setup_uid} = setup_task}} =
             setup_result

    assert target_id == target.id
    assert control_id == visible_control.id
    assert is_integer(setup_uid)
    assert setup_task.index_uid == live_index

    assert Enum.any?(setup_events, fn event ->
             event.method == :post and event.path == "/indexes/#{live_index}/documents" and
               event.index == live_index
           end),
           "request observer must capture the calibrated setup write"

    assert {:ok, setup_terminal} = Tasks.wait_for_task(setup_task, sync_options)
    assert setup_terminal.id == setup_uid
    assert setup_terminal.state == :succeeded
    assert setup_terminal.reference.index_uid == live_index

    assert :ok =
             wait_for_raw_ids!(token, search_options, MapSet.new([target.id, visible_control.id]))

    initial_hits = search_raw_hits!(token, search_options)

    assert MapSet.new(Enum.map(initial_hits, &raw_id!/1)) ==
             MapSet.new([target.id, visible_control.id])

    assert raw_projection(initial_hits, target.id) == expected_projection(target)

    assert raw_projection(initial_hits, visible_control.id) ==
             expected_projection(visible_control)

    refute Enum.any?(initial_hits, &(raw_id!(&1) == source_only.id))

    assert IntegrationRepo.get!(QueryablePost, target.id) == target_source

    assert {:ok, %{task: %{uid: deletion_uid} = deletion_task}} =
             Scrypath.delete_document(QueryablePost, target.id, sync_options)

    assert is_integer(deletion_uid)
    assert deletion_task.index_uid == live_index
    assert {:ok, deletion_terminal} = Tasks.wait_for_task(deletion_task, sync_options)
    assert deletion_terminal.id == deletion_uid
    assert deletion_terminal.state == :succeeded
    assert deletion_terminal.reference.index_uid == live_index
    assert IntegrationRepo.get!(QueryablePost, target.id) == target_source

    assert :ok = wait_for_raw_ids!(token, search_options, MapSet.new([visible_control.id]))
    missing_hits = search_raw_hits!(token, search_options)
    assert MapSet.new(Enum.map(missing_hits, &raw_id!/1)) == MapSet.new([visible_control.id])

    assert raw_projection(missing_hits, visible_control.id) ==
             expected_projection(visible_control)

    refute Enum.any?(missing_hits, &(raw_id!(&1) in [target.id, source_only.id]))

    task_config = task_options()
    indices = [live_index, target_index]
    tasks_before_report = task_snapshots!(indices, task_config)

    {{:ok, report}, report_events} =
      observe_meilisearch_requests(fn ->
        Scrypath.reconcile_sync(QueryablePost,
          backend: Scrypath.Meilisearch,
          index_prefix: prefix,
          sync_mode: :manual,
          target_index: target_index,
          meilisearch_url: MeilisearchIntegration.meilisearch_url!(),
          meilisearch_api_key: MeilisearchIntegration.meilisearch_api_key()
        )
      end)

    assert report.index == live_index
    assert report.reindex.live_index == live_index
    assert report.reindex.target_index == target_index
    assert report.reindex.task_state == :idle
    assert report.actions == []

    assert Enum.any?(report_events, fn event ->
             event.method == :get and event.path == "/tasks" and
               request_filters_index?(event, live_index)
           end),
           "report observer must capture the expected live task-history read"

    refute Enum.any?(report_events, &mutation_request?/1),
           "no-action reconcile must not issue a mutation request"

    tasks_after_report = task_snapshots!(indices, task_config)
    assert tasks_after_report == tasks_before_report

    assert :ok = wait_for_raw_ids!(token, search_options, MapSet.new([visible_control.id]))
    assert search_raw_hits!(token, search_options) == missing_hits

    selected_ids = [target.id]
    selected_query = from(post in QueryablePost, where: post.id in ^selected_ids)

    assert {:ok,
            %{
              index: ^live_index,
              documents: 1,
              batches: 1,
              mode: :manual,
              batch_results: [%{index: ^live_index, documents: 1, task: first_task}]
            }} =
             Scrypath.backfill(QueryablePost,
               backend: Scrypath.Meilisearch,
               repo: IntegrationRepo,
               query: selected_query,
               batch_size: 1,
               sync_mode: :manual,
               index_prefix: prefix,
               meilisearch_url: MeilisearchIntegration.meilisearch_url!(),
               meilisearch_api_key: MeilisearchIntegration.meilisearch_api_key()
             )

    first_terminal = assert_repair_task!(first_task, live_index, task_config)

    assert :ok =
             wait_for_raw_ids!(token, search_options, MapSet.new([target.id, visible_control.id]))

    repaired_hits = search_raw_hits!(token, search_options)

    assert MapSet.new(Enum.map(repaired_hits, &raw_id!/1)) ==
             MapSet.new([target.id, visible_control.id])

    assert raw_projection(repaired_hits, target.id) == expected_projection(target)

    assert raw_projection(repaired_hits, visible_control.id) ==
             expected_projection(visible_control)

    refute Enum.any?(repaired_hits, &(raw_id!(&1) == source_only.id))

    assert {:ok,
            %{
              index: ^live_index,
              documents: 1,
              batches: 1,
              mode: :manual,
              batch_results: [%{index: ^live_index, documents: 1, task: repeat_task}]
            }} =
             Scrypath.backfill(QueryablePost,
               backend: Scrypath.Meilisearch,
               repo: IntegrationRepo,
               query: selected_query,
               batch_size: 1,
               sync_mode: :manual,
               index_prefix: prefix,
               meilisearch_url: MeilisearchIntegration.meilisearch_url!(),
               meilisearch_api_key: MeilisearchIntegration.meilisearch_api_key()
             )

    refute repeat_task.uid == first_task.uid
    repeat_terminal = assert_repair_task!(repeat_task, live_index, task_config)

    assert :ok =
             wait_for_raw_ids!(token, search_options, MapSet.new([target.id, visible_control.id]))

    repeated_hits = search_raw_hits!(token, search_options)

    assert MapSet.new(Enum.map(repeated_hits, &raw_id!/1)) ==
             MapSet.new([target.id, visible_control.id])

    assert raw_projection(repeated_hits, target.id) == expected_projection(target)

    assert raw_projection(repeated_hits, visible_control.id) ==
             expected_projection(visible_control)

    refute Enum.any?(repeated_hits, &(raw_id!(&1) == source_only.id))

    assert IntegrationRepo.get!(QueryablePost, source_only.id) == source_only_before
    assert IntegrationRepo.get!(QueryablePost, visible_control.id) == visible_control_before
    assert IntegrationRepo.get!(QueryablePost, target.id) == target_source

    receipt = %{
      scenario: "bounded manual repair restores the selected raw document",
      index: live_index,
      selected_ids: selected_ids,
      first_task: %{uid: first_task.uid, state: first_terminal.state},
      repeat_task: %{uid: repeat_task.uid, state: repeat_terminal.state},
      raw_target: %{id: target.id, projection: expected_projection(target)},
      controls: %{source_only_id: source_only.id, visible_id: visible_control.id},
      no_write_observation: %{
        read_requests: Enum.count(report_events, &(&1.method == :get)),
        mutation_requests: Enum.count(report_events, &mutation_request?/1)
      },
      elapsed_ms: System.monotonic_time(:millisecond) - started_at
    }

    IO.puts("SCRYPATH_PHASE166_REPAIR #{Jason.encode!(receipt)}")
  end

  @tag :bounded_repair_empty
  test "empty selected-ID repair submits no task and preserves raw controls", %{
    index_prefix: prefix,
    live_index: live_index
  } do
    token = unique_repair_token()
    [_target, source_only, visible_control] = repair_records(token)
    MeilisearchIntegration.insert_posts!(Enum.map([source_only, visible_control], &post_row/1))

    source_only_before = IntegrationRepo.get!(QueryablePost, source_only.id)
    visible_control_before = IntegrationRepo.get!(QueryablePost, visible_control.id)
    sync_options = sync_options(prefix)
    search_options = search_options(prefix)

    assert {:ok, %{task: setup_task}} =
             Scrypath.sync_record(QueryablePost, visible_control_before, sync_options)

    assert {:ok, setup_terminal} = Tasks.wait_for_task(setup_task, sync_options)
    assert setup_terminal.state == :succeeded
    assert setup_terminal.reference.index_uid == live_index
    assert :ok = wait_for_raw_ids!(token, search_options, MapSet.new([visible_control.id]))

    empty_selected_ids = []
    empty_query = from(post in QueryablePost, where: post.id in ^empty_selected_ids)

    {empty_result, empty_events} =
      observe_meilisearch_requests(fn ->
        Scrypath.backfill(QueryablePost,
          backend: Scrypath.Meilisearch,
          repo: IntegrationRepo,
          query: empty_query,
          batch_size: 1,
          sync_mode: :manual,
          index_prefix: prefix,
          meilisearch_url: MeilisearchIntegration.meilisearch_url!(),
          meilisearch_api_key: MeilisearchIntegration.meilisearch_api_key()
        )
      end)

    assert {:ok,
            %{index: ^live_index, documents: 0, batches: 0, batch_results: [], mode: :manual}} =
             empty_result

    refute Enum.any?(empty_events, &mutation_request?/1)
    assert empty_events == []

    assert :ok = wait_for_raw_ids!(token, search_options, MapSet.new([visible_control.id]))
    hits = search_raw_hits!(token, search_options)
    assert MapSet.new(Enum.map(hits, &raw_id!/1)) == MapSet.new([visible_control.id])
    assert raw_projection(hits, visible_control.id) == expected_projection(visible_control)
    refute Enum.any?(hits, &(raw_id!(&1) == source_only.id))

    assert IntegrationRepo.get!(QueryablePost, source_only.id) == source_only_before
    assert IntegrationRepo.get!(QueryablePost, visible_control.id) == visible_control_before
  end

  describe "history past 1,000 tasks" do
    setup do
      prefix = MeilisearchIntegration.unique_prefix("scrypath-history")
      index = "#{prefix}_queryable_post"

      on_exit(fn -> MeilisearchIntegration.delete_indexes([index, "#{index}__reindex"]) end)

      %{history_prefix: prefix, history_index: index}
    end

    @tag :diagnosis_visibility
    test "scoped diagnosis agrees with master history and never clears hidden or denied reads", %{
      history_prefix: prefix,
      history_index: index
    } do
      MeilisearchIntegration.require_keyed_server!()
      alias Scrypath.Operator.Diagnosis

      %{uid: scoped_uid, key: scoped} =
        MeilisearchIntegration.create_scoped_key!(["tasks.get"], [index])

      %{uid: wrong_uid, key: wrong} =
        MeilisearchIntegration.create_scoped_key!(["tasks.get"], ["#{prefix}-elsewhere*"])

      %{uid: denied_uid, key: denied} =
        MeilisearchIntegration.create_scoped_key!(["indexes.get"], [index])

      on_exit(fn ->
        Enum.each([scoped_uid, wrong_uid, denied_uid], &MeilisearchIntegration.delete_key!/1)
      end)

      options = sync_options(prefix)

      assert {:ok, empty} =
               Diagnosis.collect(
                 QueryablePost,
                 Keyword.put(options, :meilisearch_api_key, scoped),
                 []
               )

      assert {:incomplete, nil} = Diagnosis.verdict(empty)
      assert {:ok, master_empty} = Diagnosis.collect(QueryablePost, options, [])
      assert master_empty.backend.inputs == empty.backend.inputs

      creation =
        MeilisearchIntegration.submit_task!("/indexes", %{"uid" => index, "primaryKey" => "id"})

      assert %{"status" => "succeeded"} = MeilisearchIntegration.await_finished_task!(creation)

      success_uid =
        MeilisearchIntegration.submit_task!("/indexes/#{index}/documents", [%{"id" => 99}])

      assert %{"status" => "succeeded"} = MeilisearchIntegration.await_finished_task!(success_uid)

      assert {:ok, success} =
               Diagnosis.collect(
                 QueryablePost,
                 Keyword.put(options, :meilisearch_api_key, scoped),
                 []
               )

      assert {:ok, master_success} = Diagnosis.collect(QueryablePost, options, [])

      assert Enum.map(success.backend.inputs, & &1.id) ==
               Enum.map(master_success.backend.inputs, & &1.id)

      assert {:clear, nil} = Diagnosis.verdict(success)

      failed_uid =
        MeilisearchIntegration.submit_task!("/indexes/#{index}/documents", [
          %{"id" => "not a valid id!"}
        ])

      assert %{"status" => "failed"} = MeilisearchIntegration.await_finished_task!(failed_uid)

      for id <- 1..2 do
        uid = MeilisearchIntegration.submit_task!("/indexes/#{index}/documents", [%{"id" => id}])
        assert %{"status" => "succeeded"} = MeilisearchIntegration.await_finished_task!(uid)
      end

      {{:ok, master}, events} =
        observe_meilisearch_requests(fn ->
          Diagnosis.collect(QueryablePost, options, task_history_limit: 1)
        end)

      assert Enum.all?(
               events,
               &(&1.method == :get and &1.path == "/tasks" and request_filters_index?(&1, index))
             )

      assert length(events) == 4

      assert {:ok, target} =
               Diagnosis.collect(
                 QueryablePost,
                 Keyword.put(options, :meilisearch_api_key, scoped),
                 task_history_limit: 1
               )

      assert Enum.map(target.backend.inputs, & &1.id) == Enum.map(master.backend.inputs, & &1.id)
      assert target.backend.cuts == master.backend.cuts
      assert target.backend.success_cuts == master.backend.success_cuts
      assert target.backend.success_cuts == [:succeeded]
      assert [%{id: ^failed_uid}] = target.backend.summary.failed
      assert {:problem, :failed} = Diagnosis.verdict(target)

      assert {:ok, hidden} =
               Diagnosis.collect(
                 QueryablePost,
                 Keyword.put(options, :meilisearch_api_key, wrong),
                 []
               )

      refute Diagnosis.verdict(hidden) == {:clear, nil}

      assert {:ok, rejected} =
               Diagnosis.collect(
                 QueryablePost,
                 Keyword.put(options, :meilisearch_api_key, denied),
                 []
               )

      assert rejected.backend.state == :error
      assert {:incomplete, nil} = Diagnosis.verdict(rejected)
    end

    @tag timeout: 180_000
    test "status, failed work and reconcile return one older failure above 1,200 additions", %{
      history_prefix: prefix,
      history_index: index
    } do
      failed_uid = seed_older_failure!(index)

      last_uid =
        1..1_200
        |> Task.async_stream(
          fn id ->
            MeilisearchIntegration.submit_task!("/indexes/#{index}/documents", [%{"id" => id}])
          end,
          max_concurrency: 16,
          timeout: 30_000
        )
        |> Enum.map(fn {:ok, uid} -> uid end)
        |> Enum.max()

      assert %{"status" => "succeeded"} =
               MeilisearchIntegration.await_finished_task!(last_uid, 120_000)

      options = sync_options(prefix)

      assert {:ok, status} = Scrypath.sync_status(QueryablePost, options)
      assert [%{id: ^failed_uid, state: :failed}] = status.backend.failed
      assert %{truncated?: true, truncated_lists: []} = status.backend

      assert {:ok, [%{id: ^failed_uid}]} = Scrypath.failed_sync_work(QueryablePost, options)

      assert {:ok, inspection} =
               Scrypath.failed_sync_work(QueryablePost, options ++ [reason_class_counts: true])

      assert [%{id: ^failed_uid}] = inspection.entries
      assert %{truncated?: true, truncated_lists: []} = inspection.backend

      assert {:ok, report} = Scrypath.reconcile_sync(QueryablePost, options)
      assert [%{id: ^failed_uid}] = report.failed_work
      assert %{truncated?: true, truncated_lists: []} = report.status.backend
    end

    test "a key scoped to other indexes gets an error, never an empty history", %{
      history_prefix: prefix,
      history_index: index
    } do
      MeilisearchIntegration.require_keyed_server!()
      seed_older_failure!(index)

      %{uid: key_uid, key: key} =
        MeilisearchIntegration.create_scoped_key!(["tasks.get"], ["#{prefix}-elsewhere*"])

      on_exit(fn -> MeilisearchIntegration.delete_key!(key_uid) end)

      options = Keyword.put(sync_options(prefix), :meilisearch_api_key, key)

      assert {:error, {:task_history_not_visible, %{index_uid: ^index}}} =
               Scrypath.sync_status(QueryablePost, options)

      assert {:error, {:task_history_not_visible, %{index_uid: ^index}}} =
               Scrypath.failed_sync_work(QueryablePost, options)

      assert {:error, {:task_history_not_visible, %{index_uid: ^index}}} =
               Scrypath.reconcile_sync(QueryablePost, options)
    end

    test "a key that includes the index reads its history", %{
      history_prefix: prefix,
      history_index: index
    } do
      MeilisearchIntegration.require_keyed_server!()
      failed_uid = seed_older_failure!(index)

      %{uid: key_uid, key: key} =
        MeilisearchIntegration.create_scoped_key!(["tasks.get"], [index])

      on_exit(fn -> MeilisearchIntegration.delete_key!(key_uid) end)

      options = Keyword.put(sync_options(prefix), :meilisearch_api_key, key)

      assert {:ok, status} = Scrypath.sync_status(QueryablePost, options)
      assert [%{id: ^failed_uid, state: :failed}] = status.backend.failed
    end
  end

  describe "reconcile backfill as the guide writes it" do
    # The closed list of changes between the guide's line and what runs here, and nothing else:
    #   1. `MyApp.Blog.Post` becomes QueryablePost and `MyApp.Repo` becomes IntegrationRepo;
    #   2. the guide's `--index-prefix` value becomes a prefix no earlier run used;
    #   3. the keyed server's URL and API key go into the `:scrypath, :defaults` environment,
    #      where a project configures them (restored on exit);
    #   4. rows are seeded, and one older failed task is seeded so reconcile reports failed work
    #      and recommends the backfill.
    test "runs the recommended backfill and the repo's records reach the index" do
      MeilisearchIntegration.require_keyed_server!()

      prefix = MeilisearchIntegration.unique_prefix("scrypath-guide-backfill")
      index = "#{prefix}_queryable_post"
      original_defaults = Application.get_env(:scrypath, :defaults)

      Application.put_env(:scrypath, :defaults,
        meilisearch_url: MeilisearchIntegration.meilisearch_url!(),
        meilisearch_api_key: MeilisearchIntegration.meilisearch_api_key()
      )

      on_exit(fn ->
        if original_defaults,
          do: Application.put_env(:scrypath, :defaults, original_defaults),
          else: Application.delete_env(:scrypath, :defaults)

        MeilisearchIntegration.delete_indexes([index])
      end)

      MeilisearchIntegration.insert_posts!(
        for id <- 1..3 do
          %{
            id: id,
            title: "Guide backfill #{id}",
            body: "Body #{id}",
            status: "published",
            inserted_at: DateTime.utc_now()
          }
        end
      )

      seed_older_failure!(index)

      argv = guide_backfill_argv(prefix)

      result = run_reconcile(argv)

      output =
        case result do
          {:ok, output} ->
            output

          other ->
            flunk(
              "the guide's command #{Enum.join(argv, " ")} did not run: " <> raised_message(other)
            )
        end

      assert output =~ "Applied action: backfill"

      MeilisearchIntegration.wait_for_search_count!(QueryablePost, index, 3)
    end
  end

  defp guide_backfill_argv(prefix) do
    line =
      "guides/operator-mix-tasks.md"
      |> Guides.fence!("--action backfill", lang: "bash")
      |> String.split("\n")
      |> Enum.find(&String.contains?(&1, "--action backfill"))

    line
    |> String.replace("MyApp.Blog.Post", inspect(QueryablePost))
    |> String.replace("MyApp.Repo", inspect(IntegrationRepo))
    |> String.replace("--index-prefix tenant", "--index-prefix #{prefix}")
    |> OptionParser.split()
    |> Enum.drop(2)
  end

  defp run_reconcile(argv) do
    parent = self()

    output =
      ExUnit.CaptureIO.capture_io(fn ->
        Mix.Task.reenable("scrypath.reconcile")

        result =
          try do
            Mix.Task.run("scrypath.reconcile", argv)
            :ok
          rescue
            error -> {:raised, error}
          end

        send(parent, {:reconcile_result, result})
      end)

    receive do
      {:reconcile_result, :ok} -> {:ok, output}
      {:reconcile_result, {:raised, error}} -> {:raised, error}
    end
  end

  defp raised_message({:raised, error}), do: Exception.message(error)
  defp raised_message(other), do: inspect(other)

  # One failed task, finished before anything else is queued on the index. A space and `!`
  # are not allowed in a document id, so the server accepts the task and then fails it.
  defp seed_older_failure!(index) do
    creation =
      MeilisearchIntegration.submit_task!("/indexes", %{"uid" => index, "primaryKey" => "id"})

    assert %{"status" => "succeeded"} = MeilisearchIntegration.await_finished_task!(creation)

    uid =
      MeilisearchIntegration.submit_task!("/indexes/#{index}/documents", [
        %{"id" => "not a valid id!"}
      ])

    assert %{"status" => "failed", "error" => %{"code" => "invalid_document_id"}} =
             MeilisearchIntegration.await_finished_task!(uid)

    uid
  end

  defp sync_options(prefix) do
    [
      backend: Scrypath.Meilisearch,
      index_prefix: prefix,
      sync_mode: :manual,
      meilisearch_url: MeilisearchIntegration.meilisearch_url!(),
      meilisearch_api_key: MeilisearchIntegration.meilisearch_api_key(),
      inline_poll_interval: 100,
      inline_timeout: 10_000
    ]
  end

  defp task_options do
    [
      meilisearch_url: MeilisearchIntegration.meilisearch_url!(),
      meilisearch_api_key: MeilisearchIntegration.meilisearch_api_key(),
      inline_poll_interval: 100,
      inline_timeout: 10_000,
      task_history_limit: 100
    ]
  end

  defp search_options(prefix) do
    [
      backend: Scrypath.Meilisearch,
      index_prefix: prefix,
      page: [number: 1, size: 20],
      meilisearch_url: MeilisearchIntegration.meilisearch_url!(),
      meilisearch_api_key: MeilisearchIntegration.meilisearch_api_key()
    ]
  end

  defp repair_records(token) do
    first_id = 166_000_000 + System.unique_integer([:positive, :monotonic]) * 10

    [
      %QueryablePost{
        id: first_id,
        title: "Phase 166 #{token} target",
        body: "target projection for #{token}",
        status: "published"
      },
      %QueryablePost{
        id: first_id + 1,
        title: "Phase 166 #{token} source-only control",
        body: "source-only projection for #{token}",
        status: "published"
      },
      %QueryablePost{
        id: first_id + 2,
        title: "Phase 166 #{token} visible control",
        body: "visible control projection for #{token}",
        status: "published"
      }
    ]
  end

  defp post_row(%QueryablePost{} = post) do
    %{
      id: post.id,
      title: post.title,
      body: post.body,
      status: post.status,
      inserted_at: DateTime.utc_now()
    }
  end

  defp unique_repair_token do
    "phase166repair#{System.unique_integer([:positive, :monotonic])}"
  end

  defp search_raw_hits!(token, options) do
    assert {:ok, %Scrypath.SearchResult{hits: hits}} =
             Scrypath.search(QueryablePost, token, options)

    hits
  end

  defp wait_for_raw_ids!(token, options, expected_ids) do
    deadline = System.monotonic_time(:millisecond) + 10_000

    MeilisearchIntegration.wait_until!(
      fn ->
        case Scrypath.search(QueryablePost, token, options) do
          {:ok, %Scrypath.SearchResult{hits: hits}} ->
            MapSet.new(Enum.map(hits, &raw_id!/1)) == expected_ids

          {:error, _reason} ->
            false
        end
      end,
      deadline,
      "expected raw search IDs #{inspect(MapSet.to_list(expected_ids))}"
    )
  end

  defp raw_id!(hit) do
    case Map.fetch(hit, "id") do
      {:ok, id} -> id
      :error -> Map.fetch!(hit, :id)
    end
  end

  defp raw_projection(hits, id) do
    hit = Enum.find(hits, &(raw_id!(&1) == id))
    assert is_map(hit)
    Map.take(hit, ["id", "title", "body"])
  end

  defp expected_projection(%QueryablePost{id: id, title: title, body: body}) do
    %{"id" => id, "title" => title, "body" => body}
  end

  defp assert_repair_task!(task, expected_index, task_config) do
    assert is_integer(task.uid)
    assert task.status in [:enqueued, :processing]
    assert task.index_uid == expected_index

    assert {:ok, terminal_task} = Tasks.wait_for_task(task, task_config)
    assert terminal_task.id == task.uid
    assert terminal_task.state == :succeeded
    assert terminal_task.reference.index_uid == expected_index
    terminal_task
  end

  defp task_snapshots!(indices, config) do
    Map.new(indices, fn index ->
      assert {:ok, sync_tasks} = Tasks.list_sync_tasks(index, config)
      assert {:ok, index_tasks} = Tasks.list_index_tasks(index, config)

      snapshot =
        (sync_tasks ++ index_tasks)
        |> Enum.uniq_by(& &1.id)
        |> Enum.map(fn task ->
          %{
            uid: task.id,
            state: task.state,
            index_uid: Map.get(task.reference, :index_uid),
            type: Map.get(task.metadata, :type)
          }
        end)
        |> Enum.sort_by(& &1.uid)

      {index, snapshot}
    end)
  end

  defp observe_meilisearch_requests(fun) when is_function(fun, 0) do
    owner = self()
    correlation_ref = make_ref()
    handler_id = {__MODULE__, owner, correlation_ref}
    previous_ref = Process.get(@observer_process_key, :observer_not_set)

    :ok =
      :telemetry.attach_many(
        handler_id,
        [[:scrypath, :meilisearch, :request, :start]],
        &RequestObserver.handle/4,
        {owner, correlation_ref}
      )

    Process.put(@observer_process_key, correlation_ref)

    try do
      result = fun.()
      {result, collect_observed_requests(correlation_ref, [])}
    after
      if previous_ref == :observer_not_set do
        Process.delete(@observer_process_key)
      else
        Process.put(@observer_process_key, previous_ref)
      end

      :telemetry.detach(handler_id)
    end
  end

  defp collect_observed_requests(correlation_ref, acc) do
    receive do
      {:phase166_meilisearch_request, ^correlation_ref, event} ->
        collect_observed_requests(correlation_ref, [event | acc])
    after
      0 -> Enum.reverse(acc)
    end
  end

  defp request_filters_index?(event, index) do
    event
    |> Map.get(:filters, [])
    |> Keyword.get(:index_uids, [])
    |> Enum.member?(index)
  end

  defp mutation_request?(event), do: event.method in [:post, :put, :patch, :delete]
end
