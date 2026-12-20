defmodule ScrypathOpsWeb.SyncDriftLiveTest do
  @moduledoc false
  # Phase 47 D-10: SECURITY + prod guard tests. D-14: reconcile on mount does not bundle
  # `include_index_contract_drift`; drift loads only via explicit control.
  use ScrypathOpsWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  alias ScrypathOps.Test.OpsPostA
  alias ScrypathOps.Test.OpsPostB
  alias ScrypathOps.Integrations.Sigra.OperatorContext
  alias ScrypathOps.RecoveryObservation
  alias ScrypathOps.RecoveryView
  alias ScrypathOps.Test.HtmlCanon
  alias ScrypathOpsWeb.Components.Recovery
  alias ScrypathOpsWeb.SyncDriftLive
  alias Scrypath.Operations.Task, as: OperationTask
  alias ScrypathOps.Test.CopyStubs.SyncDrift, as: SyncDriftStubs
  alias ScrypathOps.Test.CopyStubs.SyncDrift.Client, as: SyncDriftClient
  alias ScrypathOps.Test.CopyStubs.SyncDrift.ObanInspector, as: SyncDriftObanInspector
  alias ScrypathOps.Test.CopyStubs.UnreadQueue, as: UnreadQueueStubs

  @recovery_sections "section[aria-labelledby='document-freshness'], section[aria-labelledby='ordinary-recovery']"
  @recovery_status_section "section[aria-labelledby='ordinary-recovery']"
  @document_freshness_section "section[aria-labelledby='document-freshness']"

  setup do
    previous = SyncDriftStubs.put_env()
    start_supervised!(SyncDriftStubs.agent_spec())
    on_exit(fn -> SyncDriftStubs.restore_env(previous) end)

    :ok
  end

  describe "an Oban queue that was not read" do
    defmodule UnreadableQueueInspector do
      def list_jobs(_schema_module, _config),
        do: Application.fetch_env!(:scrypath_ops, :sync_drift_queue_error)
    end

    setup do
      UnreadQueueStubs.put_env!()
      on_exit(fn -> Application.delete_env(:scrypath_ops, :sync_drift_queue_error) end)
    end

    test "the sync check says waiting and failed jobs are unknown", %{conn: conn} do
      {:ok, lv, _html} = live(conn, ~p"/ops/sync-and-index")
      html = render_async(lv)

      assert has_element?(
               lv,
               "#sync-pipeline-status",
               "The Oban queue was not read, so waiting and failed jobs are unknown."
             )

      refute html =~ "This sync mode has no queue to check."
      refute html =~ "Caught up."
    end

    test "each Oban queue error renders as a failed sync check", %{conn: conn} do
      Application.put_env(:scrypath_ops, :oban_inspector, UnreadableQueueInspector)

      for reason <- [
            {:oban_queue_read_failed, %{exception: RuntimeError, code: nil}},
            {:oban_queue_not_observed, :no_running_instance}
          ] do
        Application.put_env(:scrypath_ops, :sync_drift_queue_error, {:error, reason})

        {:ok, lv, _html} = live(conn, ~p"/ops/sync-and-index")
        render_async(lv)

        assert has_element?(lv, "#sync-pipeline-error[role='alert']", "Couldn't check sync")
        assert has_element?(lv, "#sync-pipeline-error pre", inspect(elem(reason, 0)))
      end
    end
  end

  defmodule HiddenHistoryClient do
    alias ScrypathOps.Test.CopyStubs.SyncDrift.Client

    defdelegate get_settings(index, config), to: Client

    def tasks(filters, _config),
      do: {:error, {:task_history_not_visible, %{index_uid: hd(filters[:index_uids])}}}
  end

  test "a task history the key cannot see renders as a failed sync check", %{conn: conn} do
    Application.put_env(:scrypath_ops, :meilisearch_client, HiddenHistoryClient)

    {:ok, lv, _html} = live(conn, ~p"/ops/sync-and-index")
    html = render_async(lv)

    assert has_element?(lv, "#sync-pipeline-error[role='alert']", "Couldn't check sync")
    assert has_element?(lv, "#sync-pipeline-error pre", "task_history_not_visible")
    refute html =~ "Caught up."
  end

  test "rendered schema form changes the selected target", %{conn: conn} do
    {:ok, lv, _html} = live(conn, ~p"/ops/sync-and-index?schema=ScrypathOps.Test.OpsPostA")

    lv
    |> form("#sync-and-index-schema-form", %{"schema" => "ScrypathOps.Test.OpsPostB"})
    |> render_change()

    assert_patch(lv, "/ops/sync-and-index?schema=ScrypathOps.Test.OpsPostB")
    assert :sys.get_state(lv.pid).socket.assigns.selected_schema == OpsPostB
  end

  test "old /sync-drift links redirect to Sync and index and keep the schema", %{conn: conn} do
    assert {:error, {:live_redirect, %{to: to}}} =
             live(conn, "/ops/sync-drift?schema=ScrypathOps.Test.OpsPostB")

    assert to == "/ops/sync-and-index?schema=ScrypathOps.Test.OpsPostB"

    assert {:error, {:live_redirect, %{to: "/ops/sync-and-index"}}} =
             live(conn, "/ops/sync-drift")
  end

  test "automatically reads settings and keeps their errors separate from sync", %{conn: conn} do
    {:ok, lv, _html} = live(conn, ~p"/ops/sync-and-index")
    html = render_async(lv)
    assert has_element?(lv, "h1", "Sync and index")
    assert has_element?(lv, "h2#sync-pipeline-heading", "Is sync keeping up?")
    assert has_element?(lv, "h2#index-settings-heading", "Does the live index match your schema?")

    assert has_element?(
             lv,
             "#index-settings-error[role='alert']",
             "Couldn't read the Meilisearch settings"
           )

    assert has_element?(lv, "#index-settings-error pre", ":settings")
    assert has_element?(lv, "#index-settings-error [data-ops-copy-text=':settings']")
    assert has_element?(lv, "#sync-pipeline-status")
    assert html =~ "sdv_ops_post_a"
    assert Agent.get(:sync_drift_live_test_state, & &1.settings_calls) == 1

    assert has_element?(
             lv,
             "#sync-and-index-refresh[aria-label='Refresh sync and index settings']"
           )

    refute html =~ "Settings checked"
    refute html =~ "snapshot"
  end

  test "one page-level Checked time; settings show their own checking state until they load", %{
    conn: conn
  } do
    Agent.update(:sync_drift_live_test_state, &Map.put(&1, :ready, true))
    html = conn |> get(~p"/ops/sync-and-index") |> html_response(200)
    assert html =~ "Checked"
    refute html =~ "Settings checked"
    refute html =~ "Sync checked"
    refute html =~ "Meilisearch settings match the schema."
    assert html =~ ~s(id="index-settings-checking")
    assert html =~ "Checking Meilisearch settings…"

    # Phase 187 (E-16): while the settings load, the word shows in a status node and nothing spins.
    # The word is never held: aria-busy on a live region, or on anything that contains one, asks
    # assistive technology to hold what it says until busy clears, and this node is removed when
    # the check ends (WR-01).
    document = LazyHTML.from_fragment(html)
    checking = LazyHTML.query(document, "#index-settings-checking")
    assert LazyHTML.attribute(checking, "role") == ["status"]
    assert Enum.count(LazyHTML.query(document, "#index-settings-checking[aria-busy]")) == 0
    assert Enum.count(LazyHTML.query(document, "[aria-busy] #index-settings-checking")) == 0
    refute html =~ "animate-"

    {:ok, lv, _html} = live(conn, ~p"/ops/sync-and-index")
    render_async(lv)
    refute has_element?(lv, "#index-settings-checking")
    assert has_element?(lv, ".ops-time__label", "Checked")
    assert Enum.count(LazyHTML.query(LazyHTML.from_fragment(render(lv)), ".ops-time__label")) == 1

    assert has_element?(
             lv,
             "#index-settings-status",
             "Meilisearch settings match the schema."
           )

    assert has_element?(
             lv,
             "#index-settings-status",
             "Filters, sorting and facets work as declared."
           )

    refute render(lv) =~ "Full comparison details"
    refute has_element?(lv, ".ops-settings-diff")
  end

  test "a re-check marks the earlier comparison busy and never holds its own checking word", %{
    conn: conn
  } do
    Agent.update(:sync_drift_live_test_state, &Map.put(&1, :ready, true))
    {:ok, lv, _html} = live(conn, ~p"/ops/sync-and-index")
    render_async(lv)

    # Settled: nothing in the document is busy.
    assert Enum.count(LazyHTML.query(LazyHTML.from_fragment(render(lv)), "[aria-busy]")) == 0

    # Re-checking with the earlier comparison still on show (same assigns, loading flag set).
    html =
      :sys.get_state(lv.pid).socket.assigns
      |> Map.put(:drift_loading, true)
      |> SyncDriftLive.render()
      |> Phoenix.HTML.Safe.to_iodata()
      |> IO.iodata_to_binary()

    document = LazyHTML.from_fragment(html)

    checking = LazyHTML.query(document, "#index-settings-checking")
    assert LazyHTML.attribute(checking, "role") == ["status"]
    assert Enum.count(LazyHTML.query(document, "#index-settings-checking[aria-busy]")) == 0
    assert Enum.count(LazyHTML.query(document, "[aria-busy] #index-settings-checking")) == 0

    # The earlier verdict is the content being replaced, so it is the busy region.
    earlier = LazyHTML.query(document, "#index-settings-status")
    assert LazyHTML.attribute(earlier, "aria-busy") == ["true"]
  end

  test "inline and manual sync say there is no queue instead of claiming caught up", %{
    conn: conn
  } do
    {:ok, lv, _html} = live(conn, ~p"/ops/sync-and-index")
    render_async(lv)

    assert has_element?(lv, "#sync-pipeline-status", "No Meilisearch tasks waiting or failed.")
    assert has_element?(lv, "#sync-pipeline-status", "Manual sync: ")
    assert has_element?(lv, "#sync-pipeline-status", "there's no queue to check")
    refute has_element?(lv, "#sync-pipeline-status", "Caught up")
    assert has_element?(lv, "[data-testid='sync-identity']", "Manual sync")
    assert has_element?(lv, "[data-testid='sync-identity'] code", "sdv_ops_post_a")

    Application.put_env(:scrypath_ops, :sync_mode, :inline)
    {:ok, inline_lv, _html} = live(conn, ~p"/ops/sync-and-index")
    render_async(inline_lv)

    assert has_element?(
             inline_lv,
             "#sync-pipeline-status",
             "Inline sync: writes go straight to Meilisearch, so there's no queue to check."
           )

    refute has_element?(inline_lv, "#sync-pipeline-status", "Caught up")
  end

  test "an observed empty Oban queue reads as caught up", %{conn: conn} do
    SyncDriftStubs.put_oban_env()
    {:ok, lv, _html} = live(conn, ~p"/ops/sync-and-index")
    render_async(lv)

    assert has_element?(
             lv,
             "#sync-pipeline-status[data-status-kind='success']",
             "Caught up. Nothing pending, retrying or failed."
           )

    assert has_element?(lv, "[data-testid='sync-identity']", "Oban background sync")
    refute has_element?(lv, "#sync-pipeline-status", "no queue to check")
  end

  test "sync activity counts separate pending work, scheduled retries and terminal failures", %{
    conn: conn
  } do
    [job | _] = jobs = SyncDriftStubs.pending_and_retrying_jobs()
    SyncDriftStubs.put_oban_env(jobs)
    {:ok, lv, _html} = live(conn, ~p"/ops/sync-and-index")
    render_async(lv)
    assert has_element?(lv, "#sync-pipeline-status", "Sync work is pending")
    assert has_element?(lv, ".ops-sync-work", "1 job pending, 1 scheduled retry")
    refute has_element?(lv, ".ops-sync-work [data-tone='error']")
    refute has_element?(lv, "#sync-pipeline-status", "Caught up")

    # Pending work says Pending through the shared component; the scheduled-retry line stays
    # plain text, and the arrow is a decorative text arrow, not an icon.
    assert has_element?(lv, ".ops-sync-work [data-sync-status='pending']", "Pending")
    refute has_element?(lv, ".ops-sync-work [data-sync-status='failed']")
    refute has_element?(lv, ".ops-sync-work [data-sync-status='retrying']")
    refute has_element?(lv, ".ops-sync-work svg[class*='hero-']")
    assert has_element?(lv, ".ops-sync-work a span[aria-hidden='true']", "→")

    assert has_element?(
             lv,
             ".ops-sync-work a[href='/ops/health?schema=ScrypathOps.Test.OpsPostA']"
           )

    Application.put_env(:scrypath_ops, :oban_jobs, [
      job,
      %{job | id: 2, state: "retryable"},
      %{job | id: 3, state: "discarded"}
    ])

    {:ok, updated_lv, _html} = live(conn, ~p"/ops/sync-and-index")
    render_async(updated_lv)

    assert has_element?(
             updated_lv,
             "#sync-pipeline-status[data-status-kind='error']",
             "Some sync work failed"
           )

    assert has_element?(
             updated_lv,
             ".ops-sync-work [data-tone='error']",
             "1 failed sync operation"
           )

    assert has_element?(
             updated_lv,
             ".ops-sync-work [data-tone='error'] [data-sync-status='failed']",
             "Failed"
           )

    assert has_element?(
             updated_lv,
             ".ops-sync-work a[href='/ops/failed-sync?schema=ScrypathOps.Test.OpsPostA']"
           )
  end

  test "ordinary browsing omits recovery placeholders and keeps a scoped handoff", %{conn: conn} do
    {:ok, lv, _html} = live(conn, ~p"/ops/sync-and-index?schema=ScrypathOps.Test.OpsPostB")
    render_async(lv)
    refute has_element?(lv, "#document-freshness-result")
    refute has_element?(lv, "#ordinary-recovery")
    assert has_element?(lv, "h2#sync-pipeline-heading.text-ops-h2")
    assert has_element?(lv, "h2#index-settings-heading.text-ops-h2")
    assert has_element?(lv, "h2#reindexing-heading.text-ops-h2", "Reindexing")
    assert has_element?(lv, "#reindex-idle", "No reindex in progress.")
    assert has_element?(lv, "#reindex-idle a[href='/ops/help#reindexing']")
    refute has_element?(lv, "#index-promotion")
    refute has_element?(lv, "button", "Promote target index")
    assert has_element?(lv, "a[href='/ops/health?schema=ScrypathOps.Test.OpsPostB']")
  end

  test "promotion controls appear once a prepared target index is observed", %{conn: conn} do
    Agent.update(:sync_drift_live_test_state, &Map.put(&1, :ready, true))
    {:ok, lv, _html} = live(conn, ~p"/ops/sync-and-index?schema=ScrypathOps.Test.OpsPostA")
    render_async(lv)

    refute has_element?(lv, "#reindex-idle")
    assert has_element?(lv, "#index-promotion", "sdv_ops_post_a__reindex")

    assert has_element?(
             lv,
             "#index-promotion button#promote-target-index",
             "Promote target index"
           )
  end

  describe "promotion of an index that is not newer than the live one" do
    setup do
      Agent.update(:sync_drift_live_test_state, &Map.merge(&1, %{ready: true, cut_over: true}))
    end

    test "the screen blocks it and says the index holds the previous data", %{conn: conn} do
      {:ok, lv, _html} = live(conn, ~p"/ops/sync-and-index?schema=ScrypathOps.Test.OpsPostA")
      render_async(lv)

      assert has_element?(lv, "#index-promotion", "Promotion unavailable")

      assert has_element?(
               lv,
               "#index-promotion",
               "Prepare a new index first; this one is not newer than the live index."
             )

      assert has_element?(
               lv,
               "#index-promotion",
               "This index is not newer than the live one. After a cutover it holds the previous data, and promoting it would put that data back. On a fresh install it can be the only built copy (see Help)."
             )

      assert has_element?(lv, "button#promote-target-index[disabled]")
    end

    test "a promotion event for it is refused with the same reason and no swap", %{conn: conn} do
      {:ok, lv, _html} = live(conn, ~p"/ops/sync-and-index?schema=ScrypathOps.Test.OpsPostA")
      render_async(lv)

      html = render_click(lv, "confirm_swap_live", %{})

      assert html =~
               "Index promotion blocked: prepare a new index first; this one is not newer than the live index."

      refute has_element?(lv, "#confirm-index-promotion")
      refute Agent.get(:sync_drift_live_test_state, & &1.swap_called)
    end
  end

  test "a prepared index that is newer than live carries no previous-data sentence", %{conn: conn} do
    Agent.update(:sync_drift_live_test_state, &Map.put(&1, :ready, true))
    {:ok, lv, _html} = live(conn, ~p"/ops/sync-and-index?schema=ScrypathOps.Test.OpsPostA")
    html = render_async(lv)

    assert has_element?(lv, "#index-promotion")
    refute html =~ "promoting it would put that data back"
    refute html =~ "this one is not newer than the live index"
  end

  describe "the advice before a promotion" do
    test "is shown, ahead of the button, when the prepared index is newer", %{conn: conn} do
      Agent.update(:sync_drift_live_test_state, &Map.put(&1, :ready, true))
      {:ok, lv, _html} = live(conn, ~p"/ops/sync-and-index?schema=ScrypathOps.Test.OpsPostA")
      html = render_async(lv)

      assert has_element?(lv, "#index-promotion #promotion-advice", "Before you promote")
      assert has_element?(lv, "#promotion-advice", "while a swap may still be queued")
      assert has_element?(lv, "#promotion-advice", "sdv_ops_post_a__reindex")
      assert advice_comes_before_button?(html)
    end

    test "is shown, ahead of the button, when the prepared index is not newer", %{conn: conn} do
      Agent.update(:sync_drift_live_test_state, &Map.merge(&1, %{ready: true, cut_over: true}))
      {:ok, lv, _html} = live(conn, ~p"/ops/sync-and-index?schema=ScrypathOps.Test.OpsPostA")
      html = render_async(lv)

      assert has_element?(lv, "#promotion-advice", "can delete the prepared index")
      assert advice_comes_before_button?(html)
    end

    defp advice_comes_before_button?(html) do
      {advice, _} = :binary.match(html, ~s(id="promotion-advice"))
      {button, _} = :binary.match(html, ~s(id="promote-target-index"))
      advice < button
    end
  end

  describe "promotion while the Oban queue was not read" do
    setup do
      Agent.update(:sync_drift_live_test_state, &Map.put(&1, :ready, true))
      UnreadQueueStubs.put_env!()
    end

    test "the screen blocks it and says queued sync work is unknown", %{conn: conn} do
      {:ok, lv, _html} = live(conn, ~p"/ops/sync-and-index?schema=ScrypathOps.Test.OpsPostA")
      render_async(lv)

      assert has_element?(
               lv,
               "#index-promotion",
               "Check that ScrypathOps can read the Oban queue; pending and failed sync jobs are unknown."
             )

      assert has_element?(lv, "button#promote-target-index[disabled]")
    end
  end

  describe "promotion on an unsupported Oban engine" do
    setup do
      Agent.update(
        :sync_drift_live_test_state,
        &Map.merge(&1, %{ready: true, task_status: "succeeded"})
      )

      UnreadQueueStubs.put_unsupported_engine!()
      on_exit(&UnreadQueueStubs.remove_unsupported_engine/0)
    end

    test "the screen says the queue was not checked and never calls the checks clear", %{
      conn: conn
    } do
      {:ok, lv, _html} = live(conn, ~p"/ops/sync-and-index?schema=ScrypathOps.Test.OpsPostA")
      html = render_async(lv)

      # The reason comes from Scrypath's own queue reader, not from injected assigns.
      assert %{observed?: false, not_observed_reason: :unsupported_engine} =
               :sys.get_state(lv.pid).socket.assigns.reconcile_result.status.queue

      assert has_element?(
               lv,
               "#index-promotion [data-status-kind='warning']",
               "Promotion available, queue not checked"
             )

      assert has_element?(
               lv,
               "#index-promotion [data-status-kind='warning']",
               "Scrypath doesn't read this Oban engine, so pending and failed sync jobs are unknown. Check your Oban jobs before you promote."
             )

      refute has_element?(lv, "#index-promotion [data-status-kind='success']")
      assert has_element?(lv, "button#promote-target-index:not([disabled])")
      refute_checks_called_clear(html)
    end

    test "the operator can confirm the promotion and the swap is sent", %{conn: conn} do
      {:ok, lv, _html} = live(conn, ~p"/ops/sync-and-index?schema=ScrypathOps.Test.OpsPostA")
      render_async(lv)

      assert has_element?(lv, "button#promote-target-index:not([disabled])")

      lv |> element("button#promote-target-index") |> render_click()
      assert has_element?(lv, "#confirm-index-promotion")
      refute_checks_called_clear(render(lv))

      lv |> form("#confirm-index-promotion form") |> render_submit()

      assert Agent.get(:sync_drift_live_test_state, & &1.swap_calls) == 1
      assert has_element?(lv, "#promotion-status-result")

      html = render_async(lv)
      refute html =~ "Index promotion blocked"
      refute_checks_called_clear(html)
    end

    # Guard: failed work blocked promotion before an unsupported engine stopped blocking.
    test "guard: known failed work still blocks, and the notice and flash say why", %{
      conn: conn
    } do
      Application.put_env(:scrypath_ops, :meilisearch_tasks, [
        %{
          "uid" => 55,
          "status" => "failed",
          "type" => "documentAdditionOrUpdate",
          "indexUid" => "sdv_ops_post_a",
          "error" => %{"code" => "invalid_document_id", "message" => "invalid document id"}
        }
      ])

      {:ok, lv, _html} = live(conn, ~p"/ops/sync-and-index?schema=ScrypathOps.Test.OpsPostA")
      render_async(lv)

      assert has_element?(lv, "#index-promotion", "Resolve failed sync work first.")
      assert has_element?(lv, "button#promote-target-index[disabled]")

      html = render_click(lv, "confirm_swap_live", %{})
      assert html =~ "Index promotion blocked: resolve failed sync work first."
      refute has_element?(lv, "#confirm-index-promotion")
      refute Agent.get(:sync_drift_live_test_state, & &1.swap_called)
      refute_checks_called_clear(html)
    end

    test "a settings difference still blocks with its own reason", %{conn: conn} do
      Agent.update(
        :sync_drift_live_test_state,
        &Map.put(&1, :applied_settings, %{
          "searchableAttributes" => ["other"],
          "filterableAttributes" => [],
          "sortableAttributes" => []
        })
      )

      {:ok, lv, _html} = live(conn, ~p"/ops/sync-and-index?schema=ScrypathOps.Test.OpsPostA")
      render_async(lv)

      assert has_element?(lv, "#index-promotion", "Resolve contract differences first.")
      assert has_element?(lv, "button#promote-target-index[disabled]")

      html = render_click(lv, "confirm_swap_live", %{})
      assert html =~ "Index promotion blocked: resolve contract differences first."
      refute Agent.get(:sync_drift_live_test_state, & &1.swap_called)
      refute_checks_called_clear(html)
    end
  end

  describe "E-07 and E-08 promotion dialog" do
    test "the page keeps Promote target index as an outline button and holds no Plum button", %{
      conn: conn
    } do
      Agent.update(:sync_drift_live_test_state, &Map.put(&1, :ready, true))
      {:ok, lv, _html} = live(conn, ~p"/ops/sync-and-index?schema=ScrypathOps.Test.OpsPostA")
      html = render_async(lv)

      assert has_element?(lv, "button#promote-target-index.btn-outline", "Promote target index")
      assert plum_count(html) == 0
      refute html =~ "btn-error"
    end

    test "the confirm is the dialog's single Plum button and Cancel opens focused", %{conn: conn} do
      Agent.update(:sync_drift_live_test_state, &Map.put(&1, :ready, true))
      {:ok, lv, _html} = live(conn, ~p"/ops/sync-and-index?schema=ScrypathOps.Test.OpsPostA")
      render_async(lv)

      html = lv |> element("#promote-target-index") |> render_click()
      modal = "#confirm-index-promotion"

      assert has_element?(lv, "#{modal} .btn-primary", "Replace live index with target")
      assert plum_count(html) == 1
      refute html =~ "btn-error"

      # the trigger label is not the confirm label
      refute has_element?(lv, "#{modal} button", "Promote target index")

      assert has_element?(lv, "#{modal}", "Confirm index promotion")

      assert has_element?(
               lv,
               "#{modal}[data-ops-modal-initial-focus='[data-ops-modal-cancel]']"
             )

      assert has_element?(
               lv,
               "#{modal} button[data-ops-modal-cancel].btn-outline:not(.btn-ghost)",
               "Cancel index swap"
             )

      assert has_element?(lv, "#{modal}", "Effect: replace live index contents")
    end

    defp plum_count(html) do
      html |> LazyHTML.from_fragment() |> LazyHTML.query(".btn-primary") |> Enum.count()
    end
  end

  test "a settings response from a previous selection or superseded read is ignored" do
    socket =
      sync_drift_socket(%{
        selected_schema: OpsPostB,
        context_generation: 5,
        drift_request: 3,
        drift_loading: true
      })

    for key <- [{:index_settings, 4, 3}, {:index_settings, 5, 2}] do
      {:noreply, result} = SyncDriftLive.handle_async(key, {:ok, {:error, :old_read}}, socket)
      assert result.assigns.drift_loading
      assert result.assigns.drift_error == nil
    end
  end

  test "settings show actual differences without counting overlapping categories twice", %{
    conn: conn
  } do
    Agent.update(
      :sync_drift_live_test_state,
      &Map.put(&1, :applied_settings, %{
        "searchableAttributes" => ["*"],
        "filterableAttributes" => ["unexpected"],
        "sortableAttributes" => []
      })
    )

    {:ok, lv, _html} = live(conn, ~p"/ops/sync-and-index")
    html = render_async(lv)

    assert has_element?(
             lv,
             "[role='region'][aria-label='Index settings differences'][tabindex='0']"
           )

    assert has_element?(lv, "th", "Declared in schema")
    assert has_element?(lv, "th", "Effect")
    assert html =~ "unexpected"
    assert html =~ "Not declared"
    refute html =~ "Dimension mismatches"
    refute html =~ "version 1"
    refute html =~ "Full comparison details"
    refute html =~ "snapshot"

    assert has_element?(
             lv,
             "#index-settings-status[data-status-kind='warning']",
             "Meilisearch settings differ from the schema"
           )

    assert has_element?(lv, "#index-settings-status a[href='/ops/help#settings']")

    assert has_element?(
             lv,
             ".ops-settings-diff tbody tr",
             "Works now, but applying the schema's settings would remove it."
           )

    Agent.update(
      :sync_drift_live_test_state,
      &Map.put(&1, :applied_settings, %{
        "searchableAttributes" => ["other"],
        "filterableAttributes" => [],
        "sortableAttributes" => []
      })
    )

    {:ok, missing_lv, _html} = live(conn, ~p"/ops/sync-and-index")
    render_async(missing_lv)

    assert has_element?(missing_lv, ".ops-settings-diff tbody th code", "title")

    assert has_element?(
             missing_lv,
             ".ops-settings-diff tbody td[data-label='Declared in schema']",
             "Used for search"
           )

    assert has_element?(
             missing_lv,
             ".ops-setting-live[data-missing='true']",
             "Not used for search"
           )

    assert has_element?(missing_lv, ".ops-settings-diff tbody tr", "Not used for search yet.")
  end

  test "failed settings refresh retains the previous comparison and its original check time", %{
    conn: conn
  } do
    Agent.update(:sync_drift_live_test_state, &Map.put(&1, :ready, true))
    {:ok, lv, _html} = live(conn, ~p"/ops/sync-and-index")
    render_async(lv)
    before = :sys.get_state(lv.pid).socket.assigns
    Agent.update(:sync_drift_live_test_state, &Map.put(&1, :ready, false))
    lv |> element("#sync-and-index-refresh") |> render_click()
    html = render_async(lv)
    after_check = :sys.get_state(lv.pid).socket.assigns
    assert after_check.drift_result == before.drift_result
    assert after_check.drift_loaded_at == before.drift_loaded_at
    assert after_check.drift_error == :settings
    assert html =~ "Showing the comparison from"
    assert has_element?(lv, "#index-settings-error time[datetime]")
    assert has_element?(lv, "#index-settings-error pre", ":settings")
  end

  test "verified document freshness renders the exact expected effect and index", %{conn: conn} do
    {:ok, lv, _html} = live(conn, ~p"/ops/sync-and-index?schema=ScrypathOps.Test.OpsPostB")

    assigns =
      :sys.get_state(lv.pid).socket.assigns
      |> Map.put(:recovery_document_observation, %{
        state: :verified,
        operation: :upsert,
        index: "sdv_ops_post_b",
        expected_ids: ["post-6001"],
        checked_at: DateTime.utc_now()
      })

    html =
      assigns
      |> SyncDriftLive.render()
      |> Phoenix.HTML.Safe.to_iodata()
      |> IO.iodata_to_binary()

    assert html =~ "Expected documents observed"
    assert html =~ "Expected effect"
    assert html =~ "Add or update"
    assert html =~ "sdv_ops_post_b"
    assert html =~ "post-6001"
  end

  # Defect D3 (Phase 197): a recovery handle that cannot be resolved (an expired 10-minute receipt,
  # another node, a different organization) used to crash the page at render with
  # `KeyError :replacement_job`, because the observer's "unknown" outcome left an empty evidence map
  # that the template read as if it were a full one. The recovery view makes that shape impossible:
  # an unresolved handle renders a closed "could not be checked" state with no evidence line.
  test "an unresolved recovery handle renders a closed unavailable state", %{conn: conn} do
    handle = "expired-or-other-node-handle"

    {:ok, lv, _html} =
      live(
        conn,
        "/ops/sync-and-index?schema=ScrypathOps.Test.OpsPostA&recovery=#{handle}&recovery_generation=0"
      )

    html = render_async(lv)
    doc = LazyHTML.from_fragment(html)

    # Cause: the handle resolves to nothing, so the observer reports the receipt as unavailable.
    assigns = :sys.get_state(lv.pid).socket.assigns
    assert assigns.recovery_handle == handle
    assert assigns.recovery_observation_error == :receipt_unavailable

    # The Retry status section is on the page and says the outcome could not be checked.
    status = LazyHTML.query(doc, "#recovery-observation")
    assert Enum.count(status) == 1
    assert doc |> LazyHTML.query("#recovery-observation [role='alert']") |> Enum.count() == 1
    assert text_of(status) =~ "Recovery refresh could not be checked"
    assert text_of(status) =~ "This operation's outcome could not be checked"
    assert text_of(status) =~ "Check detail: :receipt_unavailable."

    # It shows no evidence line, no queue job number, no attempt, no task and no handle.
    assert doc |> LazyHTML.query("[data-testid='recovery-evidence']") |> Enum.empty?()

    recovery_text =
      doc
      |> LazyHTML.query(@recovery_sections)
      |> text_of()

    # Both sections are on the page (the heading ids alone would not prove it).
    assert doc |> LazyHTML.query(@recovery_sections) |> Enum.count() == 2

    for fragment <- ["Queue job", "attempt", "Meilisearch task", "Active index", handle] do
      refute recovery_text =~ fragment, "the unavailable state leaked #{inspect(fragment)}"
    end

    # The document freshness section is closed the same way: unavailable, with no effect details.
    freshness = LazyHTML.query(doc, "#document-freshness-result")
    assert text_of(freshness) =~ "Not checked"
    assert text_of(freshness) =~ "Expected-document evidence is unavailable"
    refute recovery_text =~ "Expected effect"
    refute recovery_text =~ "Expected documents"

    # The page stays usable: the schema's other sections and the way back to Failed sync render.
    assert has_element?(lv, "h2#sync-pipeline-heading", "Is sync keeping up?")

    assert has_element?(
             lv,
             "section[aria-labelledby='ordinary-recovery'] a[href*='/ops/failed-sync']",
             "Review failed sync"
           )

    # Control: the same page with a resolved receipt's evidence does show the line, so the
    # refutations above can fail.
    resolved =
      assigns
      |> Map.put(:recovery_status, :accepted)
      |> Map.put(:recovery_observation_error, nil)
      |> Map.put(:recovery_evidence, %{
        replacement_job: 991,
        attempt: 1,
        task_uid: nil,
        index: "sdv_ops_post_a"
      })
      |> SyncDriftLive.render()
      |> Phoenix.HTML.Safe.to_iodata()
      |> IO.iodata_to_binary()
      |> LazyHTML.from_fragment()

    assert resolved
           |> LazyHTML.query("[data-testid='recovery-evidence']")
           |> text_of() =~ "Queue job 991 · attempt 1"
  end

  # `RecoveryView` is pure: the observer's results in, a closed status and complete-or-nil evidence out.
  describe "RecoveryView.build/1" do
    @full_evidence %{replacement_job: 991, attempt: 1, task_uid: 44, index: "sdv_ops_post_a"}
    @verified_observation %{
      state: :verified,
      operation: :upsert,
      index: "sdv_ops_post_a",
      expected_ids: ["post-6001"],
      checked_at: ~U[2026-01-02 03:04:05Z]
    }

    test "every status the page can hold maps into the closed set, with its own label and kind" do
      expected = [
        {nil, :not_checked, "Not checked", :neutral},
        {:accepted, :accepted, "Retry queued", :warning},
        {:running, :running, "Retry running", :warning},
        {:queue_only_completed, :queue_only_completed,
         "Queue job completed; backend evidence pending", :warning},
        {:verified, :verified, "Recovery verified", :success},
        {:failed, :failed, "Recovery failed", :error},
        {:cancelled, :cancelled, "Recovery canceled", :error},
        {:unknown, :unavailable, "Recovery outcome could not be checked", :neutral},
        {:something_new, :unavailable, "Recovery outcome could not be checked", :neutral}
      ]

      for {observed, status, label, kind} <- expected do
        evidence = if status in [:not_checked, :unavailable], do: nil, else: @full_evidence
        observation = if status == :verified, do: @verified_observation

        assert {:ok, view} = RecoveryView.build(recovery_input(observed, evidence, observation))
        assert view.status == status
        assert view.status in RecoveryView.statuses()
        assert view.label == label
        assert view.kind == kind
      end

      # Control: the loop above covered every status in the closed set.
      assert Enum.sort(RecoveryView.statuses()) ==
               Enum.sort(for {_, status, _, _} <- expected, uniq: true, do: status)
    end

    test "the unresolved-handle shape becomes the unavailable status with no evidence (defect D3)" do
      unchecked = %{
        state: :not_checked,
        reason: :receipt_unavailable,
        checked_at: nil,
        operation: nil,
        index: nil,
        expected_ids: nil
      }

      # The shape the page used to crash on: an unknown outcome and the empty map the observer left.
      assert {:ok, view} = RecoveryView.build(recovery_input(:unknown, %{}, unchecked))
      assert view.status == :unavailable
      assert view.evidence == nil
      assert view.copy =~ "could not be checked"

      # A partial map is no evidence either, whichever key is missing.
      for key <- [:replacement_job, :attempt, :index] do
        partial = Map.delete(@full_evidence, key)
        assert {:ok, view} = RecoveryView.build(recovery_input(:unknown, partial, nil))
        assert view.evidence == nil, "missing #{key}"
      end

      # Control: a complete map survives, and a missing task uid is a complete map (no task yet).
      assert {:ok, %{evidence: @full_evidence}} =
               RecoveryView.build(recovery_input(:accepted, @full_evidence, nil))

      no_task = Map.delete(@full_evidence, :task_uid)

      assert {:ok, %{evidence: %{task_uid: nil}}} =
               RecoveryView.build(recovery_input(:accepted, no_task, nil))
    end

    test "a combination the observer cannot emit is refused, and the page shows it as unavailable" do
      # :verified needs a document observation whose state is :verified.
      for observation <- [nil, %{state: :running}, %{state: :not_checked, reason: :x}] do
        input = recovery_input(:verified, @full_evidence, observation)

        assert RecoveryView.build(input) == {:error, :verified_without_document_evidence}

        page = RecoveryView.for_page(input)
        assert page.status == :unavailable
        assert page.evidence == nil
        refute page.label =~ "verified"
      end

      # An observed queue status needs evidence.
      for status <- [:accepted, :running, :queue_only_completed, :verified, :failed, :cancelled] do
        observation = if status == :verified, do: @verified_observation

        assert RecoveryView.build(recovery_input(status, nil, observation)) ==
                 {:error, :observed_status_without_evidence}
      end

      # Evidence cannot exist while nothing was checked.
      assert RecoveryView.build(recovery_input(nil, @full_evidence, nil)) ==
               {:error, :evidence_without_status}

      # Control: the same inputs with the missing piece supplied are accepted.
      assert {:ok, %{status: :verified}} =
               RecoveryView.build(
                 recovery_input(:verified, @full_evidence, @verified_observation)
               )
    end

    test "visibility follows a handle, an error or an observation, and needs a schema" do
      visible? = fn input -> RecoveryView.for_page(input).visible? end
      base = recovery_input(nil, nil, nil)

      refute visible?.(base)
      assert visible?.(%{base | handle: "h"})
      assert visible?.(%{base | error: :receipt_unavailable})
      assert visible?.(%{base | document_observation: @verified_observation})
      refute visible?.(%{base | schema: nil, handle: "h"})
    end

    test "a thin document observation cannot crash a render by missing a key" do
      assert {:ok, %{document: document}} =
               RecoveryView.build(
                 recovery_input(:unknown, nil, %{state: :unknown, reason: :observation_timeout})
               )

      assert document.title == "Could not check document freshness"
      assert document.copy =~ ":observation_timeout"
      assert {document.operation, document.index, document.expected_ids} == {nil, nil, nil}
    end
  end

  defp recovery_input(status, evidence, document_observation) do
    %{
      schema: OpsPostA,
      handle: nil,
      status: status,
      evidence: evidence,
      document_observation: document_observation,
      error: nil,
      checked_at: nil,
      loading?: false
    }
  end

  # The story renders the same function components the page does. The recovery status area gets a
  # seam test: the section the LiveView renders must canonicalize equal to the component's own output
  # for a view the test builds itself from the same inputs, so a wiring fault in the LiveView (a
  # wrong assign, a dropped flag) shows as a difference.
  describe "seam: recovery_status (story output equals production output)" do
    test "every status the page can show equals the component output", %{conn: conn} do
      {:ok, lv, _html} = live(conn, ~p"/ops/sync-and-index?schema=ScrypathOps.Test.OpsPostA")
      _ = render_async(lv)

      mounted_assigns = :sys.get_state(lv.pid).socket.assigns
      now = ScrypathOps.Clock.utc_now()
      checked_at = DateTime.add(now, -180, :second)
      evidence = %{replacement_job: 991, attempt: 1, task_uid: nil, index: "sdv_ops_post_a"}
      task_evidence = %{evidence | task_uid: 44}

      document = %{
        state: :verified,
        reason: nil,
        operation: :upsert,
        index: "sdv_ops_post_a",
        expected_ids: ["post-6001"],
        checked_at: checked_at
      }

      # Each case is the assigns the LiveView holds in that state.
      cases = [
        {"queued retry", %{recovery_status: :accepted, recovery_evidence: evidence}},
        {"running and checking",
         %{recovery_status: :running, recovery_evidence: task_evidence, recovery_loading: true}},
        {"queue done, backend evidence pending",
         %{recovery_status: :queue_only_completed, recovery_evidence: evidence}},
        {"verified",
         %{
           recovery_status: :verified,
           recovery_evidence: task_evidence,
           recovery_document_observation: document
         }},
        {"failed", %{recovery_status: :failed, recovery_evidence: task_evidence}},
        {"canceled", %{recovery_status: :cancelled, recovery_evidence: task_evidence}},
        {"queued retry whose refresh could not be checked",
         %{
           recovery_status: :accepted,
           recovery_evidence: evidence,
           recovery_observation_error: :task_unavailable
         }}
      ]

      for {name, overrides} <- cases do
        assigns =
          mounted_assigns
          |> Map.merge(%{
            recovery_handle: "opaque-receipt",
            recovery_checked_at: checked_at,
            recovery_loading: false
          })
          |> Map.merge(overrides)

        mounted = assigns |> rendered_page() |> LazyHTML.query(@recovery_status_section)

        # The view the test builds itself, spelling out every input.
        {:ok, view} =
          RecoveryView.build(%{
            schema: OpsPostA,
            handle: "opaque-receipt",
            status: assigns.recovery_status,
            evidence: assigns.recovery_evidence,
            document_observation: assigns.recovery_document_observation,
            error: assigns.recovery_observation_error,
            checked_at: checked_at,
            loading?: assigns.recovery_loading
          })

        component = recovery_status_html(view, now)

        assert Enum.count(mounted) == 1, "#{name}: no recovery status section on the page"
        assert Enum.count(component) == 1
        assert HtmlCanon.canon(mounted) == HtmlCanon.canon(component), "#{name}: page differs"

        # The cause is real: the section names the status, or says the refresh could not be checked.
        title = if view.error, do: "Recovery refresh could not be checked", else: view.label
        assert HtmlCanon.canon(mounted) =~ title, "#{name}: the section does not say #{title}"
      end

      # Control: the comparison can fail. Another status changes the canonical tree.
      {:ok, queued} =
        RecoveryView.build(%{
          schema: OpsPostA,
          handle: "opaque-receipt",
          status: :accepted,
          evidence: evidence,
          document_observation: nil,
          error: nil,
          checked_at: checked_at,
          loading?: false
        })

      {:ok, failed} =
        RecoveryView.build(%{recovery_input(:failed, task_evidence, nil) | handle: "h"})

      refute HtmlCanon.canon(recovery_status_html(queued, now)) ==
               HtmlCanon.canon(recovery_status_html(failed, now))
    end

    test "the real mounted unavailable section equals the component output", %{conn: conn} do
      {:ok, lv, _html} =
        live(
          conn,
          "/ops/sync-and-index?schema=ScrypathOps.Test.OpsPostA&recovery=expired-or-other-node-handle&recovery_generation=0"
        )

      _ = render_async(lv)
      assigns = :sys.get_state(lv.pid).socket.assigns

      # The cause is real data: the LiveView holds the shape the page used to crash on.
      assert assigns.recovery_status == :unknown
      assert assigns.recovery_evidence == %{}

      mounted =
        lv |> render() |> LazyHTML.from_fragment() |> LazyHTML.query(@recovery_status_section)

      {:ok, view} =
        RecoveryView.build(%{
          schema: assigns.selected_schema,
          handle: assigns.recovery_handle,
          status: assigns.recovery_status,
          evidence: assigns.recovery_evidence,
          document_observation: assigns.recovery_document_observation,
          error: assigns.recovery_observation_error,
          checked_at: assigns.recovery_checked_at,
          loading?: assigns.recovery_loading
        })

      assert view.status == :unavailable
      assert Enum.count(mounted) == 1

      assert HtmlCanon.canon(mounted) ==
               HtmlCanon.canon(recovery_status_html(view, ScrypathOps.Clock.utc_now()))

      assert HtmlCanon.canon(mounted) =~ "Recovery refresh could not be checked"
    end
  end

  describe "seam: document_freshness (story output equals production output)" do
    test "every document observation the page can show equals the component output", %{
      conn: conn
    } do
      {:ok, lv, _html} = live(conn, ~p"/ops/sync-and-index?schema=ScrypathOps.Test.OpsPostA")
      _ = render_async(lv)

      mounted_assigns = :sys.get_state(lv.pid).socket.assigns
      now = ScrypathOps.Clock.utc_now()
      checked_at = DateTime.add(now, -180, :second)

      observation = fn state, operation, extra ->
        Map.merge(
          %{
            state: state,
            reason: nil,
            operation: operation,
            index: "sdv_ops_post_a",
            expected_ids: ["post-6001", "post-6002"],
            checked_at: checked_at
          },
          extra
        )
      end

      cases = [
        {"verified upsert", observation.(:verified, :upsert, %{}), "Expected documents observed"},
        {"verified delete", observation.(:verified, :delete, %{}), "Expected documents observed"},
        {"running", observation.(:running, :upsert, %{}), "Document task is still running"},
        {"failed", observation.(:failed, :upsert, %{}), "Document task failed"},
        {"canceled", observation.(:cancelled, :upsert, %{expected_ids: nil}),
         "Document task was canceled"},
        {"could not be checked",
         observation.(:unknown, nil, %{
           reason: :observation_timeout,
           index: nil,
           expected_ids: nil,
           checked_at: nil
         }), "Could not check document freshness"},
        {"unchecked after an unresolved handle",
         observation.(:not_checked, nil, %{
           reason: :receipt_unavailable,
           index: nil,
           expected_ids: nil,
           checked_at: nil
         }), "Not checked"},
        {"no observation yet", nil, "Not checked"}
      ]

      for {name, document, title} <- cases do
        assigns =
          Map.merge(mounted_assigns, %{
            recovery_handle: "opaque-receipt",
            recovery_document_observation: document,
            recovery_loading: name == "running"
          })

        mounted = assigns |> rendered_page() |> LazyHTML.query(@document_freshness_section)

        # The view the test builds itself, spelling out every input.
        {:ok, view} =
          RecoveryView.build(%{
            schema: OpsPostA,
            handle: "opaque-receipt",
            status: nil,
            evidence: nil,
            document_observation: document,
            error: nil,
            checked_at: nil,
            loading?: name == "running"
          })

        component = document_freshness_html(view, now)

        assert Enum.count(mounted) == 1, "#{name}: no document freshness section on the page"
        assert Enum.count(component) == 1
        assert HtmlCanon.canon(mounted) == HtmlCanon.canon(component), "#{name}: page differs"

        # The cause is real: the section says what this observation means.
        assert HtmlCanon.canon(mounted) =~ title, "#{name}: the section does not say #{title}"
      end

      # Control: the comparison can fail. Another operation changes the canonical tree.
      upsert = observation.(:verified, :upsert, %{})
      delete = observation.(:verified, :delete, %{})
      input = %{recovery_input(nil, nil, upsert) | handle: "h"}
      {:ok, upsert_view} = RecoveryView.build(input)
      {:ok, delete_view} = RecoveryView.build(%{input | document_observation: delete})

      refute HtmlCanon.canon(document_freshness_html(upsert_view, now)) ==
               HtmlCanon.canon(document_freshness_html(delete_view, now))
    end
  end

  test "swap live rechecks current prerequisites and refuses a stale contract read" do
    socket =
      sync_drift_socket(%{
        selected_schema: OpsPostB,
        confirm_swap?: true,
        local_ui_state: %{compact?: true}
      })

    {:noreply, socket} = SyncDriftLive.handle_event("load_drift", %{}, socket)
    # load_drift now defers the read; it sets the loading flag and the actual
    # contract-drift read happens in the :run_drift message handler (S3).
    assert socket.assigns.drift_loading == true

    {:noreply, socket} =
      SyncDriftLive.handle_info({:run_drift, socket.assigns.context_generation}, socket)

    assert Agent.get(:sync_drift_live_test_state, & &1.settings_calls) == 1
    assert socket.assigns.drift_error == :settings
    assert socket.assigns.drift_loading == false

    assert {:noreply, updated_socket} = SyncDriftLive.handle_event("swap_live", %{}, socket)

    refute Agent.get(:sync_drift_live_test_state, & &1.swap_called)
    assert Agent.get(:sync_drift_live_test_state, & &1.tasks_calls) > 0
    assert Agent.get(:sync_drift_live_test_state, & &1.settings_calls) == 2
    assert updated_socket.assigns.selected_schema == OpsPostB
    assert updated_socket.assigns.local_ui_state == %{compact?: true}
    # One "blocked", then the reason as a sentence (E-11).
    flash = flash_value(updated_socket, "error")
    assert flash =~ ~r/\AIndex promotion blocked: [^:]+\.\z/
    assert blocked_count(flash) == 1
    assert updated_socket.assigns.drift_error == :settings
  end

  # Phase 187 E-11: the flash used to say "Index promotion blocked: Promotion is blocked: ...".
  describe "promotion that cannot go ahead flashes one sentence" do
    test "a blocked eligibility says blocked once, then the reason" do
      for {reason, sentence} <- [
            {:backend_work_pending, "wait for backend tasks to finish"},
            {:failed_work, "resolve failed sync work first"},
            {:reconcile_not_current, "refresh sync and queue status"},
            {:a_reason_nobody_named, "refresh current checks"}
          ] do
        socket = sync_drift_socket(%{promotion_eligibility: {:blocked, reason}})

        assert {:noreply, updated} = SyncDriftLive.handle_event("confirm_swap_live", %{}, socket)

        flash = flash_value(updated, "error")
        assert flash == "Index promotion blocked: #{sentence}."
        assert blocked_count(flash) == 1
        refute flash =~ "Promotion is blocked"
        refute updated.assigns.confirm_swap?
      end
    end

    test "any other ineligibility gets the generic sentence, still with one blocked" do
      for eligibility <- [nil, :unknown, :checking] do
        socket = sync_drift_socket(%{promotion_eligibility: eligibility})

        assert {:noreply, updated} = SyncDriftLive.handle_event("confirm_swap_live", %{}, socket)

        flash = flash_value(updated, "error")

        assert flash ==
                 "Index promotion blocked: refresh the current checks first, then promote."

        assert blocked_count(flash) == 1
      end
    end
  end

  test "promotion retains the backend task UID returned by the real normalization boundary" do
    Agent.update(:sync_drift_live_test_state, &Map.put(&1, :ready, true))
    socket = sync_drift_socket(%{confirm_swap?: true})

    assert {:noreply, accepted} = SyncDriftLive.handle_event("swap_live", %{}, socket)
    assert Agent.get(:sync_drift_live_test_state, & &1.swap_called)
    assert accepted.assigns.promotion_status == :accepted
    assert accepted.assigns.promotion_task_id == 201
  end

  test "guarded promotion preserves the queue inspector and refuses newly pending work" do
    Agent.update(:sync_drift_live_test_state, &Map.put(&1, :ready, true))

    opts =
      sync_drift_scrypath_opts()
      |> Keyword.put(:sync_mode, :oban)
      |> Keyword.put(:oban, Oban)
      |> Keyword.put(:oban_queue, :scrypath_sync)
      |> Keyword.put(:oban_jobs, [
        %{id: 12, state: "available", worker: "Scrypath.Oban.UpsertWorker", args: %{}}
      ])

    socket = sync_drift_socket(%{scrypath_opts: opts, confirm_swap?: true})
    assert {:noreply, blocked} = SyncDriftLive.handle_event("swap_live", %{}, socket)
    refute Agent.get(:sync_drift_live_test_state, & &1.swap_called)
    assert blocked.assigns.promotion_eligibility == {:blocked, :queue_work_pending}
  end

  test "promotion consumes confirmation and refuses duplicate in-flight or replayed events" do
    Agent.update(:sync_drift_live_test_state, &Map.put(&1, :ready, true))

    for overrides <- [
          %{confirm_swap?: true, promotion_loading: true, promotion_task_id: 201},
          %{
            confirm_swap?: false,
            promotion_loading: false,
            promotion_task_id: 201,
            promotion_status: :completed
          }
        ] do
      socket = sync_drift_socket(overrides)
      assert {:noreply, unchanged} = SyncDriftLive.handle_event("swap_live", %{}, socket)
      refute Agent.get(:sync_drift_live_test_state, & &1.swap_called)
      assert unchanged.assigns.promotion_task_id == 201
    end
  end

  test "handoff keeps the origin generation separate from this page's async generation" do
    socket = sync_drift_socket(%{selected_schema: nil})

    params = %{
      "schema" => "ScrypathOps.Test.OpsPostB",
      "recovery" => "opaque-receipt",
      "recovery_generation" => "7"
    }

    assert {:noreply, entered} =
             SyncDriftLive.handle_params(
               params,
               "https://scrypath.example/ops/sync-and-index",
               socket
             )

    assert entered.assigns.context_generation == 1
    assert entered.assigns.recovery_origin_generation == 7
    assert entered.assigns.recovery_handle == "opaque-receipt"

    assert {:noreply, invalid} =
             SyncDriftLive.handle_params(
               %{params | "recovery_generation" => "oops"},
               "https://scrypath.example/ops/sync-and-index",
               entered
             )

    assert invalid.assigns.recovery_handle == nil
    refute invalid.assigns.recovery_loading
  end

  test "observer exits from a previous schema cannot change the current screen" do
    socket =
      sync_drift_socket(%{context_generation: 4, recovery_handle: nil, promotion_task_id: nil})

    assert {:noreply, unchanged} =
             SyncDriftLive.handle_async({:promotion_swap, 3, 201}, {:exit, :shutdown}, socket)

    assert unchanged.assigns == socket.assigns

    assert {:noreply, unchanged} =
             SyncDriftLive.handle_async(
               {:recovery_observation, 3, "old"},
               {:exit, :shutdown},
               socket
             )

    assert unchanged.assigns == socket.assigns
  end

  test "schema selector rejects non-allowlisted module strings without creating atoms" do
    mod_str = "ScrypathOps.Test.NotAllowlisted#{System.unique_integer([:positive])}"

    socket =
      sync_drift_socket(%{
        schema_allowlist: [OpsPostA],
        selected_schema: OpsPostA
      })

    assert {:noreply, updated_socket} =
             SyncDriftLive.handle_event("select_schema", %{"schema" => mod_str}, socket)

    assert updated_socket.assigns.selected_schema == nil
    assert updated_socket.assigns.selection_error == :unavailable

    assert_raise ArgumentError, fn ->
      String.to_existing_atom(mod_str)
    end
  end

  test "a stale queued drift check cannot overwrite a newly selected schema" do
    socket = sync_drift_socket(%{selected_schema: OpsPostA, context_generation: 4})
    {:noreply, loading_socket} = SyncDriftLive.handle_event("load_drift", %{}, socket)
    assert loading_socket.assigns.drift_loading

    {:noreply, switched_socket} =
      SyncDriftLive.handle_params(
        %{"schema" => "ScrypathOps.Test.OpsPostB"},
        "https://scrypath.example/ops/sync-and-index?schema=ScrypathOps.Test.OpsPostB",
        loading_socket
      )

    assert switched_socket.assigns.selected_schema == OpsPostB
    assert switched_socket.assigns.context_generation == 5

    {:noreply, final_socket} = SyncDriftLive.handle_info({:run_drift, 4}, switched_socket)
    assert Agent.get(:sync_drift_live_test_state, & &1.settings_calls) == 0
    assert final_socket.assigns.selected_schema == OpsPostB
    assert final_socket.assigns.drift_result == nil
  end

  test "recovery refresh retains prior verification and stale results cannot replace it" do
    checked_at = DateTime.utc_now()

    socket =
      sync_drift_socket(%{
        selected_schema: OpsPostA,
        context_generation: 8,
        recovery_handle: "opaque-handle",
        recovery_status: :verified,
        recovery_checked_at: checked_at,
        recovery_loading: false
      })

    {:noreply, refreshing} = SyncDriftLive.handle_event("refresh_recovery_status", %{}, socket)

    assert refreshing.assigns.recovery_status == :verified
    assert refreshing.assigns.recovery_checked_at == checked_at
    assert refreshing.assigns.recovery_loading
    assert Agent.get(:sync_drift_live_test_state, & &1.tasks_calls) == 0
    assert Agent.get(:sync_drift_live_test_state, & &1.settings_calls) == 0

    {:noreply, stale} =
      SyncDriftLive.handle_async(
        {:recovery_observation, 7, "opaque-handle"},
        {:ok, {7, "opaque-handle", :verified}},
        refreshing
      )

    assert stale.assigns.recovery_status == :verified
    assert stale.assigns.recovery_checked_at == checked_at
    assert stale.assigns.recovery_loading
  end

  test "recovery results retain exact observed evidence while refresh runs" do
    evidence = %{replacement_job: 45, attempt: 1, task_uid: 780, index: "posts"}

    document_observation = %{
      state: :verified,
      operation: :upsert,
      index: "posts",
      expected_ids: ["post-45"],
      checked_at: DateTime.utc_now()
    }

    socket = sync_drift_socket(%{context_generation: 3, recovery_handle: "receipt"})

    {:noreply, checked} =
      SyncDriftLive.handle_async(
        {:recovery_observation, 3, "receipt"},
        {:ok, {3, "receipt", {:verified, evidence, document_observation}}},
        socket
      )

    assert checked.assigns.recovery_status == :verified
    assert checked.assigns.recovery_evidence == evidence
    assert checked.assigns.recovery_document_observation == document_observation
    checked_at = checked.assigns.recovery_checked_at
    {:noreply, refreshing} = SyncDriftLive.handle_event("refresh_recovery_status", %{}, checked)
    assert refreshing.assigns.recovery_evidence == evidence
    assert refreshing.assigns.recovery_document_observation == document_observation
    assert refreshing.assigns.recovery_checked_at == checked_at
    assert refreshing.assigns.recovery_loading

    {:noreply, unavailable} =
      SyncDriftLive.handle_async(
        {:recovery_observation, 3, "receipt"},
        {:ok,
         {3, "receipt",
          {:unknown, nil, %{state: :not_checked, reason: :task_unavailable, checked_at: nil}}}},
        refreshing
      )

    assert unavailable.assigns.recovery_status == :verified
    assert unavailable.assigns.recovery_evidence == evidence
    assert unavailable.assigns.recovery_document_observation == document_observation
    assert unavailable.assigns.recovery_checked_at == checked_at
    assert unavailable.assigns.recovery_observation_error == :task_unavailable
    refute unavailable.assigns.recovery_loading
  end

  test "recovery lifecycle states retain the receipt identity and distinguish observer errors" do
    evidence = %{replacement_job: 45, attempt: 2, task_uid: 781, index: "posts"}

    observation = %{
      state: :verified,
      operation: :delete,
      index: "posts",
      expected_ids: ["post-45"]
    }

    for {status, document_observation} <- [
          {:accepted, nil},
          {:running, nil},
          {:failed, nil},
          {:cancelled, %{state: :cancelled, operation: :delete, index: "posts"}},
          {:unknown, %{state: :unknown, reason: :transport_error}}
        ] do
      socket =
        sync_drift_socket(%{
          context_generation: 6,
          recovery_handle: "receipt",
          recovery_status: :verified,
          recovery_evidence: evidence,
          recovery_document_observation: observation,
          recovery_checked_at: ~U[2026-01-02 03:04:05Z]
        })

      {:noreply, result} =
        SyncDriftLive.handle_async(
          {:recovery_observation, 6, "receipt"},
          {:ok, {6, "receipt", {status, evidence, document_observation}}},
          socket
        )

      if status == :unknown do
        assert result.assigns.recovery_status == :verified
        assert result.assigns.recovery_evidence == evidence
        assert result.assigns.recovery_document_observation == observation
        assert result.assigns.recovery_checked_at == ~U[2026-01-02 03:04:05Z]
        assert result.assigns.recovery_observation_error == :transport_error
      else
        assert result.assigns.recovery_status == status
        assert result.assigns.recovery_evidence == evidence
        assert result.assigns.recovery_document_observation == document_observation
        assert result.assigns.recovery_checked_at
        assert is_nil(result.assigns.recovery_observation_error)
      end
    end
  end

  test "swap observer keeps exact task outcomes and waits for fresh evidence before completion" do
    socket =
      sync_drift_socket(%{
        context_generation: 9,
        promotion_task_id: 991,
        promotion_status: :accepted,
        promotion_loading: true
      })

    {:noreply, completed} =
      SyncDriftLive.handle_async(
        {:promotion_swap, 9, 991},
        {:ok, {9, 991, {:ok, %{id: 991, state: :succeeded}}}},
        socket
      )

    assert completed.assigns.promotion_status == :unknown
    assert completed.assigns.promotion_task_id == 991

    {:noreply, wrong_task} =
      SyncDriftLive.handle_async(
        {:promotion_swap, 9, 991},
        {:ok, {9, 991, {:ok, %{id: 992, state: :succeeded}}}},
        socket
      )

    assert wrong_task.assigns.promotion_status == :unknown
    assert wrong_task.assigns.promotion_task_id == 991

    {:noreply, failed} =
      SyncDriftLive.handle_async(
        {:promotion_swap, 9, 991},
        {:ok,
         {9, 991,
          {:error,
           {:task_failed,
            %OperationTask{source: :meilisearch, kind: :index_swap, id: 991, state: :failed}}}}},
        socket
      )

    assert failed.assigns.promotion_status ==
             {:failed,
              {:task_failed,
               %OperationTask{source: :meilisearch, kind: :index_swap, id: 991, state: :failed}}}

    assert failed.assigns.promotion_task_id == 991

    {:noreply, cancelled} =
      SyncDriftLive.handle_async(
        {:promotion_swap, 9, 991},
        {:ok,
         {9, 991,
          {:error,
           {:cancelled,
            %OperationTask{source: :meilisearch, kind: :index_swap, id: 991, state: :cancelled}}}}},
        socket
      )

    assert cancelled.assigns.promotion_status ==
             {:failed,
              {:cancelled,
               %OperationTask{source: :meilisearch, kind: :index_swap, id: 991, state: :cancelled}}}

    assert cancelled.assigns.promotion_task_id == 991

    {:noreply, wrong_terminal_task} =
      SyncDriftLive.handle_async(
        {:promotion_swap, 9, 991},
        {:ok,
         {9, 991,
          {:error,
           {:task_failed,
            %OperationTask{source: :meilisearch, kind: :index_swap, id: 992, state: :failed}}}}},
        socket
      )

    assert wrong_terminal_task.assigns.promotion_status == :unknown
    assert wrong_terminal_task.assigns.promotion_task_id == 991

    {:noreply, nonterminal_error} =
      SyncDriftLive.handle_async(
        {:promotion_swap, 9, 991},
        {:ok,
         {9, 991,
          {:error,
           {:task_failed,
            %OperationTask{source: :meilisearch, kind: :index_swap, id: 991, state: :processing}}}}},
        socket
      )

    assert nonterminal_error.assigns.promotion_status == :unknown
    assert nonterminal_error.assigns.promotion_task_id == 991

    {:noreply, transport_error} =
      SyncDriftLive.handle_async(
        {:promotion_swap, 9, 991},
        {:ok, {9, 991, {:error, {:transport_error, :econnrefused}}}},
        socket
      )

    assert transport_error.assigns.promotion_status == :unknown
    assert transport_error.assigns.promotion_task_id == 991

    {:noreply, invalid_payload} =
      SyncDriftLive.handle_async(
        {:promotion_swap, 9, 991},
        {:ok, {9, 991, {:error, {:invalid_task_payload, %{task_uid: 991}}}}},
        socket
      )

    assert invalid_payload.assigns.promotion_status == :unknown
    assert invalid_payload.assigns.promotion_task_id == 991

    {:noreply, timed_out} =
      SyncDriftLive.handle_async(
        {:promotion_swap, 9, 991},
        {:ok, {9, 991, {:error, {:timeout, %{id: 991}}}}},
        socket
      )

    assert timed_out.assigns.promotion_status == :timed_out
    assert timed_out.assigns.promotion_task_id == 991

    {:noreply, observer_exit} =
      SyncDriftLive.handle_async({:promotion_swap, 9, 991}, {:exit, :noproc}, socket)

    assert observer_exit.assigns.promotion_status == :unknown
    assert observer_exit.assigns.promotion_task_id == 991

    {:noreply, stale} =
      SyncDriftLive.handle_async(
        {:promotion_swap, 8, 991},
        {:ok, {8, 991, {:ok, %{id: 991, state: :succeeded}}}},
        socket
      )

    assert stale.assigns.promotion_status == :accepted
    assert stale.assigns.promotion_loading
  end

  test "promotion result announces its outcome and distinguishes cancellation", %{conn: conn} do
    {:ok, lv, _html} = live(conn, ~p"/ops/sync-and-index?schema=ScrypathOps.Test.OpsPostA")
    base = :sys.get_state(lv.pid).socket.assigns

    accepted_html =
      base
      |> Map.merge(%{
        promotion_task_id: 991,
        promotion_status: :accepted,
        promotion_loading: true
      })
      |> SyncDriftLive.render()
      |> Phoenix.HTML.Safe.to_iodata()
      |> IO.iodata_to_binary()

    assert accepted_html =~ ~s(id="promotion-status-result")
    assert accepted_html =~ ~s(role="status")
    assert accepted_html =~ "Index swap accepted"

    cancelled_html =
      base
      |> Map.merge(%{
        promotion_task_id: 991,
        promotion_status:
          {:failed,
           {:cancelled,
            %OperationTask{
              source: :meilisearch,
              kind: :index_swap,
              id: 991,
              state: :cancelled
            }}},
        promotion_loading: false
      })
      |> SyncDriftLive.render()
      |> Phoenix.HTML.Safe.to_iodata()
      |> IO.iodata_to_binary()

    assert cancelled_html =~ ~s(id="promotion-status-result")
    assert cancelled_html =~ ~s(role="alert")
    assert cancelled_html =~ "Index swap canceled"
    assert cancelled_html =~ "The swap task was canceled."
    assert cancelled_html =~ "991"
    refute cancelled_html =~ "The swap task failed."
  end

  # COPY-04: the promotion notice body is the next step, as one sentence. Only the flash was
  # pinned before (for four reasons); this pins the body for every `promotion_reason/1` clause
  # (18 named reasons and the fallback) and for the eligible and unchecked states.
  @promotion_notice_sentences [
    {:schema_not_allowed, "Select an available schema."},
    {:unsupported_backend, "Meilisearch is unavailable."},
    {:reconcile_failed, "Refresh sync and queue status."},
    {:reconcile_not_current, "Refresh sync and queue status."},
    {:contract_failed, "Refresh the index contract check."},
    {:contract_not_current, "Run the index contract check."},
    {:check_in_progress, "Wait for the current check."},
    {:context_mismatch, "Refresh checks for this schema and index."},
    {:indexes_not_distinct, "Confirm live and target indexes differ."},
    {:target_unobserved, "Observe the prepared target index first."},
    {:backend_work_pending, "Wait for backend tasks to finish."},
    {:queue_work_pending, "Wait for pending sync work to finish."},
    {:reindex_pending, "Wait for reindex work to finish."},
    {:cutover_pending, "Wait for the current cutover to finish."},
    {:prepared_index_not_newer,
     "Prepare a new index first; this one is not newer than the live index."},
    {:failed_work, "Resolve failed sync work first."},
    {:oban_queue_not_observed,
     "Check that ScrypathOps can read the Oban queue; pending and failed sync jobs are unknown."},
    {:contract_mismatch, "Resolve contract differences first."},
    {:a_reason_no_clause_names, "Refresh current checks."}
  ]

  test "the promotion notice says one exact sentence for every blocked reason and both other states",
       %{conn: conn} do
    # A prepared target index is observed, so the promotion block is on the page; the mounted
    # view's own assigns are the base and only the eligibility changes.
    Agent.update(:sync_drift_live_test_state, &Map.put(&1, :ready, true))
    {:ok, lv, _html} = live(conn, ~p"/ops/sync-and-index?schema=ScrypathOps.Test.OpsPostA")
    render_async(lv)
    base = :sys.get_state(lv.pid).socket.assigns

    assert length(@promotion_notice_sentences) == 19

    for {reason, sentence} <- @promotion_notice_sentences do
      seen = promotion_notice(base, {:blocked, reason})

      assert seen == {"Promotion unavailable", sentence},
             "blocked reason #{inspect(reason)} should say #{inspect(sentence)}, saw #{inspect(seen)}"
    end

    assert promotion_notice(base, :eligible) ==
             {"Ready for promotion", "Current checks are clear for this schema and index pair."}

    assert promotion_notice(base, nil) ==
             {"Promotion unavailable", "Refresh current checks before promotion."}
  end

  # The notice element alone, so a sentence elsewhere on the page cannot satisfy a pin.
  defp promotion_notice(base, eligibility) do
    document =
      base
      |> Map.put(:promotion_eligibility, eligibility)
      |> SyncDriftLive.render()
      |> Phoenix.HTML.Safe.to_iodata()
      |> IO.iodata_to_binary()
      |> LazyHTML.from_fragment()

    notice =
      LazyHTML.query(
        document,
        "#index-promotion [data-status-kind]:not(#promotion-status-result)"
      )

    assert Enum.count(notice) == 1,
           "expected one promotion notice for #{inspect(eligibility)}, got #{Enum.count(notice)}"

    {notice_text(notice, ".ops-notice-surface__title"),
     notice_text(notice, ".ops-notice-surface__body")}
  end

  defp notice_text(notice, selector) do
    notice |> LazyHTML.query(selector) |> LazyHTML.text() |> String.split() |> Enum.join(" ")
  end

  test "a successful swap task without fresh index evidence is not promotion completion" do
    socket =
      sync_drift_socket(%{
        context_generation: 9,
        promotion_task_id: 991,
        promotion_status: :accepted,
        promotion_loading: true,
        reconcile_result: nil,
        reconcile_error: :backend_unavailable,
        drift_result: nil,
        drift_error: :backend_unavailable
      })

    assert {:noreply, observed} =
             SyncDriftLive.handle_async(
               {:promotion_swap, 9, 991},
               {:ok, {9, 991, {:ok, %{id: 991, state: :succeeded}}}},
               socket
             )

    assert observed.assigns.promotion_status == :unknown
    assert observed.assigns.promotion_task_id == 991
  end

  test "a correlated prepared-target document mismatch keeps promotion unconfirmed", %{
    conn: conn
  } do
    Agent.update(:sync_drift_live_test_state, fn state ->
      state |> Map.put(:ready, true) |> Map.put(:task_status, "succeeded")
    end)

    stub = Module.concat(__MODULE__, "PromotionDocumentMismatch")
    test_pid = self()

    Req.Test.stub(stub, fn conn ->
      assert conn.method == "GET"
      assert conn.request_path == "/indexes/sdv_ops_post_a/documents/7301"
      send(test_pid, :prepared_target_document_read)

      conn
      |> Plug.Conn.put_resp_content_type("application/json")
      |> Plug.Conn.send_resp(200, Jason.encode!(%{"id" => 7301, "title" => "Stale"}))
    end)

    {:ok, lv, _html} = live(conn, ~p"/ops/sync-and-index?schema=ScrypathOps.Test.OpsPostA")
    handle = prepare_promotion_observation(lv, stub, [promotion_failed_job()])

    lv
    |> render_click("refresh_promotion_checks", %{})
    |> then(fn _ -> render_async(lv) end)

    result = :sys.get_state(lv.pid).socket.assigns
    html = render(lv)

    assert result.promotion_status == :unknown

    assert result.promotion_document_observation.reason ==
             {:prepared_target_effect_unconfirmed, :failed, :document_mismatch}

    assert result.promotion_task_id == 991
    assert result.recovery_handle == handle
    assert result.promotion_identity.live_index == "sdv_ops_post_a"
    assert result.promotion_identity.target_index == "sdv_ops_post_a__reindex"
    assert html =~ "Index swap outcome unconfirmed"
    assert html =~ "document_mismatch"
    assert html =~ "991"
    assert_receive :prepared_target_document_read
    assert has_element?(lv, "#index-promotion button", "Refresh checks")
    assert Agent.get(:sync_drift_live_test_state, & &1.swap_calls) == 0
  end

  test "a correlated receipt with unavailable expected-effect source stays unconfirmed", %{
    conn: conn
  } do
    Agent.update(:sync_drift_live_test_state, fn state ->
      state |> Map.put(:ready, true) |> Map.put(:task_status, "succeeded")
    end)

    stub = Module.concat(__MODULE__, "UnavailablePromotionEffectSource")
    Req.Test.stub(stub, fn conn -> Plug.Conn.send_resp(conn, 503, "unavailable") end)

    {:ok, lv, _html} = live(conn, ~p"/ops/sync-and-index?schema=ScrypathOps.Test.OpsPostA")
    handle = prepare_promotion_observation(lv, stub, [])

    lv
    |> render_click("refresh_promotion_checks", %{})
    |> then(fn _ -> render_async(lv) end)

    result = :sys.get_state(lv.pid).socket.assigns
    html = render(lv)

    assert result.promotion_status == :unknown

    assert result.promotion_document_observation.reason ==
             {:prepared_target_effect_unconfirmed, :unknown, :source_unavailable}

    assert result.promotion_task_id == 991
    assert result.recovery_handle == handle
    assert html =~ "Index swap outcome unconfirmed"
    assert html =~ "source_unavailable"
    refute html =~ "Index swap completed"
    assert Agent.get(:sync_drift_live_test_state, & &1.swap_calls) == 0
  end

  test "an unavailable expected-document read keeps a succeeded swap unconfirmed across refreshes",
       %{
         conn: conn
       } do
    Agent.update(:sync_drift_live_test_state, fn state ->
      state |> Map.put(:ready, true) |> Map.put(:task_status, "succeeded")
    end)

    stub = Module.concat(__MODULE__, "UnavailablePromotionDocumentRead")
    test_pid = self()

    Req.Test.stub(stub, fn conn ->
      assert conn.method == "GET"
      assert conn.request_path == "/indexes/sdv_ops_post_a/documents/7301"
      send(test_pid, :prepared_target_document_read)
      Plug.Conn.send_resp(conn, 503, "unavailable")
    end)

    {:ok, lv, _html} = live(conn, ~p"/ops/sync-and-index?schema=ScrypathOps.Test.OpsPostA")
    handle = prepare_promotion_observation(lv, stub, [promotion_failed_job()])

    lv
    |> render_click("refresh_promotion_checks", %{})
    |> then(fn _ -> render_async(lv) end)

    result = :sys.get_state(lv.pid).socket.assigns
    html = render(lv)

    assert result.promotion_status == :unknown

    assert result.promotion_document_observation.reason ==
             {:prepared_target_effect_unconfirmed, :unknown, :document_observation_http_error}

    assert result.promotion_task_id == 991
    assert result.recovery_handle == handle
    assert result.promotion_identity.schema == OpsPostA
    assert result.promotion_identity.live_index == "sdv_ops_post_a"
    assert result.promotion_identity.target_index == "sdv_ops_post_a__reindex"

    assert html =~
             "The swap task succeeded, but its expected-document observation could not be confirmed."

    assert html =~ "Expected document effect:"
    assert html =~ "document_observation_http_error"
    assert html =~ "991"
    refute html =~ "The selected live-index or contract effect could not be confirmed"
    refute html =~ "Index swap failed"
    refute html =~ "Index swap completed"
    assert_receive :prepared_target_document_read
    assert has_element?(lv, "#index-promotion button", "Refresh checks")

    lv
    |> render_click("refresh_promotion_checks", %{})
    |> then(fn _ -> render_async(lv) end)

    refreshed = :sys.get_state(lv.pid).socket.assigns
    assert refreshed.promotion_status == :unknown
    assert refreshed.promotion_task_id == 991
    assert refreshed.recovery_handle == handle
    assert Agent.get(:sync_drift_live_test_state, & &1.task_calls) == [991, 991]
    assert Agent.get(:sync_drift_live_test_state, & &1.swap_calls) == 0
  end

  test "promotion without an applicable receipt says document freshness was not checked", %{
    conn: conn
  } do
    Agent.update(:sync_drift_live_test_state, fn state ->
      state |> Map.put(:ready, true) |> Map.put(:task_status, "succeeded")
    end)

    stub = Module.concat(__MODULE__, "NoApplicablePromotionEffect")
    Req.Test.stub(stub, fn conn -> Plug.Conn.send_resp(conn, 503, "unused") end)

    {:ok, lv, _html} = live(conn, ~p"/ops/sync-and-index?schema=ScrypathOps.Test.OpsPostA")
    prepare_promotion_observation(lv, stub, [], false)

    lv
    |> render_click("refresh_promotion_checks", %{})
    |> then(fn _ -> render_async(lv) end)

    result = :sys.get_state(lv.pid).socket.assigns
    html = render(lv)

    assert result.promotion_status == :completed
    assert result.promotion_document_observation.state == :not_checked

    assert result.promotion_document_observation.reason ==
             :no_authoritative_prepared_target_effect

    assert html =~ "Expected document freshness was not checked"
    refute html =~ "Expected documents observed"
    assert Agent.get(:sync_drift_live_test_state, & &1.swap_calls) == 0
  end

  test "post-promotion evidence applies only to the current generation and task" do
    socket =
      sync_drift_socket(%{
        context_generation: 9,
        promotion_task_id: 991,
        promotion_status: :unknown,
        promotion_loading: true
      })

    observed_assigns = %{
      reconcile_result: %{schema: OpsPostA},
      reconcile_loaded_at: DateTime.utc_now(),
      reconcile_generation: 9,
      reconcile_error: nil,
      drift_result: %{schema: OpsPostA},
      drift_loaded_at: DateTime.utc_now(),
      drift_generation: 9,
      drift_error: nil,
      promotion_status: :completed,
      promotion_document_observation: %{state: :verified},
      promotion_observation_error: nil
    }

    assert {:noreply, observed} =
             SyncDriftLive.handle_async(
               {:promotion_effects, 9, 991},
               {:ok, {9, 991, observed_assigns}},
               socket
             )

    assert observed.assigns.promotion_status == :completed
    assert observed.assigns.promotion_document_observation == %{state: :verified}
    refute observed.assigns.promotion_loading

    assert {:noreply, stale} =
             SyncDriftLive.handle_async(
               {:promotion_effects, 8, 991},
               {:ok, {8, 991, observed_assigns}},
               socket
             )

    assert stale.assigns == socket.assigns
  end

  test "promotion task refresh failure clears the previous document observation", %{
    conn: conn
  } do
    {:ok, lv, _html} = live(conn, ~p"/ops/sync-and-index?schema=ScrypathOps.Test.OpsPostA")
    mounted_socket = :sys.get_state(lv.pid).socket
    generation = mounted_socket.assigns.context_generation

    pending_html =
      mounted_socket.assigns
      |> Map.merge(%{
        promotion_task_id: 991,
        promotion_status: :unknown,
        promotion_loading: true,
        promotion_document_observation: %{state: :verified},
        promotion_observation_error: nil
      })
      |> SyncDriftLive.render()
      |> Phoenix.HTML.Safe.to_iodata()
      |> IO.iodata_to_binary()

    assert pending_html =~ "Checking the retained swap task and current index evidence."
    refute pending_html =~ "Expected document effect:"

    refute pending_html =~
             "The swap task succeeded, but its expected-document observation could not be confirmed."

    refute pending_html =~ "The task result could not be confirmed."

    socket = %{
      mounted_socket
      | assigns:
          Map.merge(mounted_socket.assigns, %{
            promotion_task_id: 991,
            promotion_status: :completed,
            promotion_loading: true,
            promotion_document_observation: %{state: :verified},
            promotion_observation_error: nil
          })
    }

    assert {:noreply, refreshed} =
             SyncDriftLive.handle_async(
               {:promotion_refresh, generation, 991},
               {:exit, :task_unavailable},
               socket
             )

    assert refreshed.assigns.promotion_status == :unknown
    refute refreshed.assigns.promotion_loading
    assert is_nil(refreshed.assigns.promotion_document_observation)
    assert is_nil(refreshed.assigns.promotion_observation_error)
    assert refreshed.assigns.promotion_task_read_error == :task_observation_exit

    html =
      refreshed.assigns
      |> SyncDriftLive.render()
      |> Phoenix.HTML.Safe.to_iodata()
      |> IO.iodata_to_binary()

    assert html =~ "The retained task result could not be confirmed (task_observation_exit)."
    assert html =~ "Refresh to inspect this same task; do not submit another operation."
    refute html =~ "Expected document effect:"
    refute html =~ "The selected live-index or contract effect could not be confirmed"

    refute html =~
             "The swap task succeeded, but its expected-document observation could not be confirmed."
  end

  test "mounted promotion refresh reads the retained UID once without swapping again", %{
    conn: conn
  } do
    {:ok, lv, _html} = live(conn, ~p"/ops/sync-and-index?schema=ScrypathOps.Test.OpsPostA")

    :sys.replace_state(lv.pid, fn state ->
      socket = %{
        state.socket
        | assigns:
            Map.merge(state.socket.assigns, %{
              promotion_task_id: 991,
              promotion_status: :unknown,
              promotion_loading: false,
              promotion_identity: nil,
              __changed__:
                Map.merge(state.socket.assigns.__changed__, %{
                  promotion_task_id: true,
                  promotion_status: true,
                  promotion_loading: true
                })
            })
      }

      %{state | socket: socket}
    end)

    assert :sys.get_state(lv.pid).socket.assigns.promotion_status == :unknown

    lv
    |> element("button[phx-click='refresh_reconcile']")
    |> render_click()

    lv
    |> element("#index-promotion button", "Refresh checks")
    |> render_click()
    |> then(fn _ -> render_async(lv) end)

    lv
    |> element("#index-promotion button", "Refresh checks")
    |> render_click()
    |> then(fn _ -> render_async(lv) end)

    assert Agent.get(:sync_drift_live_test_state, & &1.task_calls) == [991, 991]
    assert Agent.get(:sync_drift_live_test_state, & &1.swap_calls) == 0
    assert :sys.get_state(lv.pid).socket.assigns.promotion_task_id == 991
  end

  test "rendered sync drift links preserve the selected schema", %{conn: conn} do
    {:ok, lv, html} = live(conn, ~p"/ops/sync-and-index?schema=ScrypathOps.Test.OpsPostB")

    assert html =~ "OpsPostB"
    assert has_element?(lv, "a[href='/ops']", "Return to Control room")
    assert has_element?(lv, "a[href='/ops/health?schema=ScrypathOps.Test.OpsPostB']")
    assert :sys.get_state(lv.pid).socket.assigns.selected_schema == OpsPostB
  end

  test "swap live blocks impersonation before any refresh" do
    socket =
      sync_drift_socket(%{
        confirm_swap?: true,
        operator_context: operator_context(impersonator: "impersonator_789"),
        local_ui_state: :keep
      })

    assert {:noreply, updated_socket} = SyncDriftLive.handle_event("swap_live", %{}, socket)

    assert flash_value(updated_socket, "error") =~ "Impersonation must be cleared"
    assert Agent.get(:sync_drift_live_test_state, & &1.swap_called) != true
    assert Agent.get(:sync_drift_live_test_state, & &1.tasks_calls) == 0
    assert Agent.get(:sync_drift_live_test_state, & &1.settings_calls) == 0
    assert updated_socket.assigns.local_ui_state == :keep
    assert updated_socket.assigns.selected_schema == OpsPostA
  end

  test "swap live stale sudo redirects with return_to only" do
    socket =
      sync_drift_socket(%{
        confirm_swap?: true,
        operator_context:
          operator_context(sudo_at: DateTime.add(DateTime.utc_now(), -600, :second)),
        local_ui_state: :keep
      })

    assert {:noreply, updated_socket} = SyncDriftLive.handle_event("swap_live", %{}, socket)

    assert inspect(updated_socket.redirected) =~ "/sudo/confirm"
    assert inspect(updated_socket.redirected) =~ "return_to=%2Fops%2Fsync-and-index"
    assert Agent.get(:sync_drift_live_test_state, & &1.swap_called) != true
    assert Agent.get(:sync_drift_live_test_state, & &1.tasks_calls) == 0
    assert Agent.get(:sync_drift_live_test_state, & &1.settings_calls) == 0
    assert updated_socket.assigns.local_ui_state == :keep
  end

  defp prepare_promotion_observation(lv, stub, oban_jobs, register_receipt? \\ true) do
    socket = :sys.get_state(lv.pid).socket
    assigns = socket.assigns
    schema_name = Atom.to_string(OpsPostA) |> String.replace_prefix("Elixir.", "")

    host_context = %{
      host: socket.host_uri.host || "unknown",
      org: nil,
      schema: schema_name,
      generation: assigns.recovery_origin_generation
    }

    handle =
      if register_receipt? do
        {:ok, handle} =
          RecoveryObservation.register(host_context, %{
            replacement_job: 520,
            attempt: 2,
            operation: :upsert,
            schema: schema_name,
            index: "sdv_ops_post_a__reindex",
            backend: "Elixir.Scrypath.Meilisearch",
            source_failure: %{id: 520},
            task_uid: 812,
            endpoint: "http://localhost:7700"
          })

        handle
      end

    opts =
      Keyword.merge(assigns.scrypath_opts,
        sync_mode: :oban,
        oban: Oban,
        oban_queue: :scrypath_sync,
        oban_inspector: SyncDriftObanInspector,
        oban_jobs: oban_jobs,
        req_options: [plug: {Req.Test, stub}]
      )

    :sys.replace_state(lv.pid, fn state ->
      current = state.socket

      next_assigns =
        Map.merge(current.assigns, %{
          scrypath_opts: opts,
          promotion_task_id: 991,
          promotion_status: :unknown,
          promotion_loading: false,
          promotion_identity: %{
            schema: OpsPostA,
            generation: current.assigns.context_generation,
            live_index: "sdv_ops_post_a",
            target_index: "sdv_ops_post_a__reindex"
          },
          recovery_handle: handle
        })

      %{state | socket: %{current | assigns: next_assigns}}
    end)

    handle
  end

  defp promotion_failed_job do
    schema_name = Atom.to_string(OpsPostA) |> String.replace_prefix("Elixir.", "")

    %{
      id: 520,
      state: "discarded",
      worker: "Scrypath.Oban.UpsertWorker",
      queue: "scrypath_sync",
      args: %{
        "operation" => "upsert",
        "schema" => schema_name,
        "backend" => "Elixir.Scrypath.Meilisearch",
        "index" => "sdv_ops_post_a__reindex",
        "document_count" => 1,
        "document_ids" => [7301],
        "documents" => [%{"id" => 7301, "data" => %{"title" => "Prepared"}}]
      }
    }
  end

  defp sync_drift_socket(overrides) do
    scope = %{
      user: %{id: "user_123"},
      active_organization: %{id: "org_456"},
      impersonating_from: Map.get(overrides, :impersonating_from)
    }

    operator_context = Map.get(overrides, :operator_context, operator_context())

    base_assigns = %{
      __changed__: %{},
      flash: %{},
      page_title: "Sync and index",
      schema_allowlist: [OpsPostA, OpsPostB],
      scrypath_opts: sync_drift_scrypath_opts(),
      selected_schema: OpsPostA,
      context_generation: 0,
      selection_error: nil,
      mount_path: "/ops",
      reconcile_result: nil,
      reconcile_loaded_at: nil,
      reconcile_generation: nil,
      reconcile_error: nil,
      drift_result: nil,
      drift_loaded_at: nil,
      drift_generation: nil,
      drift_error: nil,
      drift_loading: false,
      recovery_handle: nil,
      recovery_origin_generation: nil,
      promotion_loading: false,
      promotion_task_id: nil,
      promotion_status: nil,
      promotion_task_read_error: nil,
      confirm_swap?: false,
      recovery_status: nil,
      recovery_evidence: nil,
      recovery_checked_at: nil,
      recovery_loading: false,
      current_scope: scope,
      operator_context: operator_context,
      local_ui_state: nil
    }

    %Phoenix.LiveView.Socket{
      assigns: Map.merge(base_assigns, overrides),
      host_uri: URI.parse("https://scrypath.example/ops/sync-and-index")
    }
  end

  defp sync_drift_scrypath_opts do
    [
      backend: Scrypath.Meilisearch,
      sync_mode: :manual,
      index_prefix: "sdv",
      meilisearch_url: "http://localhost:7700",
      meilisearch_client: SyncDriftClient,
      meilisearch_tasks: [],
      oban: nil,
      oban_queue: nil,
      oban_inspector: SyncDriftObanInspector,
      oban_jobs: []
    ]
  end

  defp operator_context(opts \\ []) do
    scope = %{
      user: %{id: "user_123"},
      active_organization: %{id: "org_456"},
      impersonating_from:
        Keyword.get(opts, :impersonator) && %{id: Keyword.fetch!(opts, :impersonator)}
    }

    session = %Sigra.Session{
      sudo_at: Keyword.get(opts, :sudo_at, DateTime.add(DateTime.utc_now(), -60, :second)),
      impersonator_user_id: Keyword.get(opts, :impersonator)
    }

    OperatorContext.build(scope, session)
  end

  defp blocked_count(text), do: length(String.split(text, "blocked")) - 1

  # No rendered text, flash included, may say or imply that the checks came back clear.
  defp refute_checks_called_clear(html) do
    text = html |> LazyHTML.from_fragment() |> LazyHTML.text()

    refute text =~ ~r/\bclear\b/i
    refute text =~ "Caught up"
    refute text =~ "Ready for promotion"
  end

  # The Sync and index page rendered through the LiveView's own render/1 over the given assigns, as a
  # parsed fragment (a route cannot reach every recovery state, so a mounted view's assigns are
  # merged with the state, as `CopySurfaces` does).
  defp rendered_page(assigns) do
    assigns
    |> SyncDriftLive.render()
    |> Phoenix.HTML.Safe.to_iodata()
    |> IO.iodata_to_binary()
    |> LazyHTML.from_fragment()
  end

  # The Retry status section rendered by the shared component, as a parsed selection.
  defp recovery_status_html(view, now) do
    (&Recovery.recovery_status/1)
    |> render_component(view: view, now: now, mount_path: "/ops")
    |> LazyHTML.from_fragment()
    |> LazyHTML.query(@recovery_status_section)
  end

  # The Document freshness section rendered by the shared component, as a parsed selection.
  defp document_freshness_html(view, now) do
    (&Recovery.document_freshness/1)
    |> render_component(view: view, now: now)
    |> LazyHTML.from_fragment()
    |> LazyHTML.query(@document_freshness_section)
  end

  # The text of a parsed selection with whitespace runs collapsed to one space.
  defp text_of(selection) do
    selection |> LazyHTML.text() |> String.replace(~r/\s+/, " ") |> String.trim()
  end

  defp flash_value(socket, key) do
    socket.assigns |> Map.get(:flash, %{}) |> Map.get(key)
  end
end
