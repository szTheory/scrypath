defmodule ScrypathOpsWeb.ControlRoomLiveTest do
  @moduledoc false
  use ScrypathOpsWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  alias ScrypathOps.Test.CopyStubs.ControlRoom, as: ControlRoomStubs
  alias ScrypathOps.Test.CopyStubs.UnreadQueue, as: UnreadQueueStubs
  alias ScrypathOps.Test.OpsPostA

  defmodule FailedQueueInspector do
    def list_jobs(_schema, _config), do: {:error, :private_queue_error}
  end

  defmodule FailedBackendClient do
    def tasks(_filters, _config), do: {:error, :private_backend_error}
  end

  defmodule FailedJobInspector do
    def list_jobs(_schema, _config), do: {:ok, [%{id: 42, state: "discarded"}]}
  end

  defmodule ParityClient do
    def tasks(filters, config) do
      statuses = String.split(filters[:statuses], ",")

      tasks =
        Enum.filter(config[:meilisearch_tasks], fn task ->
          task["indexUid"] in filters[:index_uids] and task["status"] in statuses
        end)

      {:ok, %{results: tasks}}
    end
  end

  defmodule CutClient do
    def tasks(filters, _config) do
      wanted = Application.fetch_env!(:scrypath_ops, :parity_cut_status)

      if wanted in String.split(filters[:statuses], ",") do
        results =
          for uid <- 2..1001,
              do: %{
                "uid" => uid,
                "status" => wanted,
                "type" => "documentAdditionOrUpdate",
                "indexUid" => hd(filters[:index_uids])
              }

        {:ok, %{results: results, next: 1, total: 1001}}
      else
        {:ok, %{results: []}}
      end
    end
  end

  defmodule CountingClient do
    def tasks(filters, config) do
      send(
        Application.fetch_env!(:scrypath_ops, :parity_test_pid),
        {:task_window, filters[:statuses]}
      )

      ParityClient.tasks(filters, config)
    end
  end

  defmodule CountingInspector do
    def list_jobs(_schema, _config) do
      send(Application.fetch_env!(:scrypath_ops, :parity_test_pid), :queue_read)
      {:ok, []}
    end
  end

  @tag :review_regression
  test "both screens retain historical failures on a failed refresh", %{conn: conn} do
    ControlRoomStubs.put_degraded_posture!()
    Application.put_env(:scrypath_ops, :schema_allowlist, [OpsPostA])
    {:ok, room, _} = live(conn, ~p"/ops")
    {:ok, health, _} = live(conn, ~p"/ops/health")

    room_at =
      :sys.get_state(room.pid).socket.assigns.posture.refreshed_at |> DateTime.to_iso8601()

    health_at =
      :sys.get_state(health.pid).socket.assigns.posture_summary.refreshed_at
      |> DateTime.to_iso8601()

    for view <- [room, health] do
      :sys.replace_state(view.pid, fn state ->
        opts = Keyword.put(state.socket.assigns.scrypath_opts, :meilisearch_tasks, :invalid)
        %{state | socket: Phoenix.Component.assign(state.socket, :scrypath_opts, opts)}
      end)
    end

    room |> element("#control-room-refresh") |> render_click()
    health |> element("#search-health-refresh") |> render_click()
    assert render(room) =~ "historical failures: 1"
    assert render(room) =~ room_at
    assert render(health) =~ "Historical failures: 1"
    assert render(health) =~ health_at
    refute has_element?(room, "[data-testid='control-room-verdict'] [data-sync-status='failed']")
    refute has_element?(health, "[data-testid='posture-row'] [data-sync-status='failed']")
  end

  setup do
    previous = ControlRoomStubs.put_env()
    on_exit(fn -> ControlRoomStubs.restore_env(previous) end)

    :ok
  end

  @tag :partial_reference
  test "Control room retains newer partial failures after source and whole-row errors", %{
    conn: conn
  } do
    ControlRoomStubs.put_degraded_posture!()
    Application.put_env(:scrypath_ops, :schema_allowlist, [OpsPostA])
    {:ok, room, _} = live(conn, ~p"/ops")
    assigns = :sys.get_state(room.pid).socket.assigns
    initial = assigns.posture
    [{schema, {:ok, row}}] = initial.rows
    t1 = initial.refreshed_at
    t2 = DateTime.add(t1, 60)
    cut = row |> put_in([:backend, :counts, :failed], 5) |> put_in([:backend, :cuts], [:failed])
    partial = ScrypathOps.Posture.build([{schema, {:ok, cut}}], t2, initial)

    current_html =
      render_component(
        &ScrypathOpsWeb.ControlRoomLive.render/1,
        Map.put(assigns, :posture, partial)
      )

    refute current_html =~ "historical failures: at least 5"

    source_error =
      row
      |> put_in([:backend, :state], :error)
      |> put_in([:backend, :counts], nil)
      |> Map.put(:verdict, {:incomplete, nil})

    for rows <- [[{schema, {:ok, source_error}}], [{schema, {:error, :not_checked}}]] do
      summary = ScrypathOps.Posture.build(rows, DateTime.add(t1, 120), partial)

      html =
        render_component(
          &ScrypathOpsWeb.ControlRoomLive.render/1,
          Map.put(assigns, :posture, summary)
        )

      assert html =~ "historical failures: at least 5"
      assert html =~ DateTime.to_iso8601(t2)
      assert html =~ "historical failures: 1"
      refute html =~ ~s(data-sync-status="failed")
    end
  end

  @tag :review_regression
  test "a whole-row failure shows dated historical failures without a current Failed verdict", %{
    conn: conn
  } do
    ControlRoomStubs.put_degraded_posture!()
    Application.put_env(:scrypath_ops, :schema_allowlist, [OpsPostA])
    {:ok, room, _} = live(conn, ~p"/ops")
    assigns = :sys.get_state(room.pid).socket.assigns
    initial = assigns.posture
    now = initial.refreshed_at

    summary =
      ScrypathOps.Posture.build(
        [{OpsPostA, {:error, :not_checked}}],
        DateTime.add(now, 60),
        initial
      )

    html =
      render_component(
        &ScrypathOpsWeb.ControlRoomLive.render/1,
        Map.put(assigns, :posture, summary)
      )

    assert html =~ "historical failures: 1"
    assert html =~ DateTime.to_iso8601(now)
    refute html =~ ~s(data-sync-status="failed")
    refute html =~ ~s(data-sync-status="clear")
  end

  @tag :diagnosis_parity
  test "both screens disclose a success-only history cut while keeping Clear", %{conn: conn} do
    ControlRoomStubs.put_healthy_posture!()
    Application.put_env(:scrypath_ops, :schema_allowlist, [OpsPostA])
    Application.put_env(:scrypath_ops, :meilisearch_client, CutClient)
    Application.put_env(:scrypath_ops, :parity_cut_status, "succeeded")
    on_exit(fn -> Application.delete_env(:scrypath_ops, :parity_cut_status) end)

    {:ok, room, room_html} = live(conn, ~p"/ops")
    {:ok, health, health_html} = live(conn, ~p"/ops/health")
    assert has_element?(room, "[data-testid='control-room-verdict'] [data-sync-status='clear']")
    assert has_element?(health, "[data-testid='posture-row'] [data-sync-status='clear']")
    assert room_html =~ "Meilisearch success history is partial."
    assert health_html =~ "Meilisearch success history is partial."
  end

  @tag :diagnosis_parity
  test "both screens disclose a failed history lower bound", %{conn: conn} do
    ControlRoomStubs.put_healthy_posture!()
    Application.put_env(:scrypath_ops, :schema_allowlist, [OpsPostA])
    Application.put_env(:scrypath_ops, :meilisearch_client, CutClient)
    Application.put_env(:scrypath_ops, :parity_cut_status, "failed")
    on_exit(fn -> Application.delete_env(:scrypath_ops, :parity_cut_status) end)

    {:ok, room, room_html} = live(conn, ~p"/ops")
    {:ok, health, health_html} = live(conn, ~p"/ops/health")
    assert has_element?(room, "[data-testid='control-room-verdict'] [data-sync-status='failed']")
    assert has_element?(health, "[data-testid='posture-row'] [data-sync-status='failed']")
    assert room_html =~ "Meilisearch failed: at least 1000."
    assert health_html =~ "at least 1000 failed"
    assert has_element?(health, "[data-step='meilisearch'][data-reached='false']")
  end

  @tag :diagnosis_parity
  test "empty task history is unverified on both screens", %{conn: conn} do
    ControlRoomStubs.put_healthy_posture!()
    Application.put_env(:scrypath_ops, :schema_allowlist, [OpsPostA])
    Application.put_env(:scrypath_ops, :meilisearch_tasks, [])
    {:ok, room, room_html} = live(conn, ~p"/ops")
    {:ok, health, health_html} = live(conn, ~p"/ops/health")

    for html <- [room_html, health_html] do
      assert html =~ "Meilisearch task history could not be verified. Check access."
      refute html =~ "historical"
    end

    refute has_element?(room, "[data-testid='control-room-verdict'] [data-sync-status='clear']")
    refute has_element?(health, "[data-testid='posture-row'] [data-sync-status='clear']")
  end

  @tag :diagnosis_parity
  test "a zero observed lower bound remains incomplete on both screens", %{conn: conn} do
    ControlRoomStubs.put_healthy_posture!()
    Application.put_env(:scrypath_ops, :schema_allowlist, [OpsPostA])
    {:ok, room, _} = live(conn, ~p"/ops")
    {:ok, health, _} = live(conn, ~p"/ops/health")

    summary = :sys.get_state(health.pid).socket.assigns.posture_summary
    [{schema, {:ok, row}}] = summary.rows
    row = row |> put_in([:backend, :cuts], [:pending]) |> Map.put(:verdict, {:incomplete, nil})
    summary = ScrypathOps.Posture.build([{schema, {:ok, row}}], summary.refreshed_at, nil)

    room_assigns = :sys.get_state(room.pid).socket.assigns |> Map.put(:posture, summary)

    health_assigns =
      :sys.get_state(health.pid).socket.assigns
      |> Map.put(:posture_summary, summary)
      |> Map.put(:posture_rows, {:ok, summary.rows})

    room_html = render_component(&ScrypathOpsWeb.ControlRoomLive.render/1, room_assigns)
    health_html = render_component(&ScrypathOpsWeb.PostureLive.render/1, health_assigns)
    assert room_html =~ "Meilisearch pending: at least 0."
    assert health_html =~ "at least 0 pending"
    refute room_html =~ ~s(data-sync-status="clear")
    refute health_html =~ ~s(data-sync-status="clear")
  end

  @tag :diagnosis_parity
  test "a scan reads one bounded task history and one queue per schema" do
    Application.put_env(:scrypath_ops, :parity_test_pid, self())
    on_exit(fn -> Application.delete_env(:scrypath_ops, :parity_test_pid) end)

    opts = [
      backend: Scrypath.Meilisearch,
      sync_mode: :oban,
      oban_queue: :default,
      index_prefix: "ctrl",
      meilisearch_url: "http://localhost:7700",
      meilisearch_client: CountingClient,
      oban_inspector: CountingInspector,
      meilisearch_tasks: [
        %{
          "uid" => 1,
          "status" => "succeeded",
          "type" => "documentAdditionOrUpdate",
          "indexUid" => "ctrl_ops_post_a"
        }
      ]
    ]

    assert [{OpsPostA, {:ok, %{verdict: {:clear, nil}}}}] =
             ScrypathOps.Posture.scan([OpsPostA], opts)

    assert_receive {:task_window, "enqueued,processing"}
    assert_receive {:task_window, "failed"}
    assert_receive {:task_window, "canceled"}
    assert_receive {:task_window, "succeeded"}
    assert_receive :queue_read
    refute_receive {:task_window, _}, 20
    refute_receive :queue_read, 20
  end

  @tag :diagnosis_parity
  test "failed backend work survives a queue read failure on both screens", %{conn: conn} do
    ControlRoomStubs.put_degraded_posture!()
    Application.put_env(:scrypath_ops, :schema_allowlist, [OpsPostA])
    Application.put_env(:scrypath_ops, :sync_mode, :oban)
    Application.put_env(:scrypath_ops, :oban_queue, :default)
    Application.put_env(:scrypath_ops, :oban_inspector, FailedQueueInspector)
    Application.put_env(:scrypath_ops, :meilisearch_client, ParityClient)

    opts = [
      backend: Scrypath.Meilisearch,
      sync_mode: :oban,
      oban_queue: :default,
      index_prefix: "ctrl",
      meilisearch_url: "http://localhost:7700",
      meilisearch_client: ParityClient,
      meilisearch_tasks: Application.fetch_env!(:scrypath_ops, :meilisearch_tasks),
      oban_inspector: FailedQueueInspector,
      observed_at: ~U[2026-10-06 17:18:42Z]
    ]

    {:problem, json} = Scrypath.diagnose(OpsPostA, opts)
    report = Jason.decode!(json)
    assert report["priority"] == "failed"
    assert report["sources"]["queue"]["counts"] == nil

    {:ok, room, room_html} = live(conn, ~p"/ops")
    {:ok, health, health_html} = live(conn, ~p"/ops/health")
    assert has_element?(room, "[data-testid='control-room-verdict'] [data-sync-status='failed']")
    assert has_element?(health, "[data-testid='posture-row'] [data-sync-status='failed']")
    assert room_html =~ "Could not read the Oban queue."
    assert health_html =~ "Could not read the Oban queue."
    assert has_element?(health, "[data-testid='posture-failed-sync-link']")
    refute room_html =~ "private_queue_error"
    refute health_html =~ "private_queue_error"
    refute room_html =~ "No sync failures found"
  end

  @tag :diagnosis_parity
  test "failed queue work survives a backend read failure on both screens", %{conn: conn} do
    ControlRoomStubs.put_degraded_posture!()
    Application.put_env(:scrypath_ops, :schema_allowlist, [OpsPostA])
    Application.put_env(:scrypath_ops, :sync_mode, :oban)
    Application.put_env(:scrypath_ops, :oban_queue, :default)
    Application.put_env(:scrypath_ops, :meilisearch_client, FailedBackendClient)
    Application.put_env(:scrypath_ops, :oban_inspector, FailedJobInspector)

    opts = [
      backend: Scrypath.Meilisearch,
      sync_mode: :oban,
      oban_queue: :default,
      index_prefix: "ctrl",
      meilisearch_url: "http://localhost:7700",
      meilisearch_client: FailedBackendClient,
      oban_inspector: FailedJobInspector,
      observed_at: ~U[2026-10-06 17:18:42Z]
    ]

    {:problem, json} = Scrypath.diagnose(OpsPostA, opts)
    report = Jason.decode!(json)
    assert report["priority"] == "failed"
    assert report["sources"]["backend"]["counts"] == nil
    assert report["sources"]["queue"]["counts"]["failed"]["value"] == 1

    {:ok, room, room_html} = live(conn, ~p"/ops")
    {:ok, health, health_html} = live(conn, ~p"/ops/health")
    assert has_element?(room, "[data-testid='control-room-verdict'] [data-sync-status='failed']")
    assert has_element?(health, "[data-testid='posture-row'] [data-sync-status='failed']")
    assert room_html =~ "Could not connect to the search backend."
    assert health_html =~ "Could not connect to the search backend."
    assert has_element?(health, "[data-testid='posture-failed-sync-link']")
    refute room_html =~ "private_backend_error"
    refute health_html =~ "private_backend_error"
  end

  describe "an Oban queue that was not read" do
    defmodule UnreadableQueueInspector do
      def list_jobs(_schema_module, _config),
        do: Application.fetch_env!(:scrypath_ops, :control_room_queue_error)
    end

    setup do
      ControlRoomStubs.put_healthy_posture!()
      UnreadQueueStubs.put_env!()
      on_exit(fn -> Application.delete_env(:scrypath_ops, :control_room_queue_error) end)
    end

    test "the verdict does not say no failed sync jobs were found", %{conn: conn} do
      {:ok, lv, html} = live(conn, ~p"/ops")

      assert has_element?(
               lv,
               "[data-testid='control-room-verdict']",
               "Search health could not be fully checked"
             )

      assert html =~ "The Oban queue was not read."
      assert html =~ "The Oban queue was not read."
      refute html =~ "No sync failures found"
      refute html =~ "No failed sync jobs"
      refute has_element?(lv, "[data-testid='control-room-verdict'] [data-sync-status]")
    end

    test "each Oban queue error renders as an incomplete check", %{conn: conn} do
      Application.put_env(:scrypath_ops, :oban_inspector, UnreadableQueueInspector)

      for reason <- [
            {:oban_queue_read_failed, %{exception: RuntimeError, code: nil}},
            {:oban_queue_not_observed, :no_running_instance}
          ] do
        Application.put_env(:scrypath_ops, :control_room_queue_error, {:error, reason})

        {:ok, lv, html} = live(conn, ~p"/ops")
        assert html =~ "Search health could not be fully checked"

        lv |> element("#control-room-refresh") |> render_click()
        assert has_element?(lv, "[data-testid='control-room-refresh-issue']", "OpsPostA")
      end
    end
  end

  defmodule HiddenHistoryClient do
    def tasks(filters, _config),
      do: {:error, {:task_history_not_visible, %{index_uid: hd(filters[:index_uids])}}}
  end

  test "a task history the key cannot see reads as an incomplete check", %{conn: conn} do
    ControlRoomStubs.put_healthy_posture!()
    Application.put_env(:scrypath_ops, :meilisearch_client, HiddenHistoryClient)

    {:ok, lv, html} = live(conn, ~p"/ops")
    assert html =~ "Search health could not be fully checked"
    assert html =~ "This key cannot read the index"
    refute html =~ "Could not connect to the search backend."
    refute html =~ "No sync failures found"

    lv |> element("#control-room-refresh") |> render_click()
    assert has_element?(lv, "[data-testid='control-room-refresh-issue']", "OpsPostA")
  end

  test "the /ops root is an orientation point with a quiet guide and shared refresh", %{
    conn: conn
  } do
    Application.put_env(:scrypath_ops, :schema_allowlist, [OpsPostA])
    {:ok, lv, html} = live(conn, ~p"/ops")

    assert html =~ "Control room"
    assert has_element?(lv, "[data-ops-refresh][aria-label='Refresh search health']")
    assert has_element?(lv, "[data-testid='control-room-missing-backend']")
    assert html =~ "Search backend not configured."

    assert html =~
             "Configure the Scrypath runtime in the host application before checking search health."

    refute html =~ "Recover search"
    refute html =~ "Start recovery"
    refute has_element?(lv, "[data-testid='control-room-health-link']")
    assert has_element?(lv, "nav a[href='/ops/help']", "Help")
  end

  test "unconfigured schemas show their exact setup guidance without recovery", %{conn: conn} do
    Application.put_env(:scrypath_ops, :schema_allowlist, [])
    Application.put_env(:scrypath_ops, :backend, Scrypath.Meilisearch)

    {:ok, lv, html} = live(conn, ~p"/ops")

    assert has_element?(lv, "[data-testid='control-room-unconfigured']")
    assert html =~ "No search schemas configured"
    assert html =~ "schema allowlist to inspect search health"
    refute has_element?(lv, "[data-testid='control-room-health-link']")
    refute html =~ "Recover search"
    refute html =~ "0 schemas"
  end

  test "degraded state leads with observed reason and affected scope before its single route", %{
    conn: conn
  } do
    put_degraded_posture_config!()

    {:ok, lv, html} = live(conn, ~p"/ops")

    assert has_element?(
             lv,
             "[data-testid='control-room-verdict']",
             "1 Meilisearch task failed"
           )

    assert has_element?(lv, "[data-testid='control-room-affected-scope']", "OpsPostA")

    assert has_element?(
             lv,
             "[data-testid='control-room-affected-scope']",
             "Search results may be out of date."
           )

    assert has_element?(
             lv,
             "[data-testid='control-room-health-link'][href='/ops/health']",
             "View search health"
           )

    assert length(:binary.matches(html, "View search health")) == 1

    # E-07: with a verdict the page has exactly one Plum button, the route to Search health
    assert has_element?(lv, "a[data-testid='control-room-health-link'].btn-primary")

    assert html
           |> LazyHTML.from_fragment()
           |> LazyHTML.query(".btn-primary")
           |> Enum.count() == 1

    refute html =~ "btn-error"
    assert html =~ "Meilisearch task failed"
    refute html =~ "Recover search"
    assert_before(html, "control-room-affected-scope", "control-room-health-link")
    assert_before(html, "control-room-health-link", "control-room-secondary-intents")

    assert has_element?(
             lv,
             "[data-testid='control-room-secondary-intents'] a[data-testid='control-room-verify-change']"
           )

    assert has_element?(
             lv,
             "[data-testid='control-room-secondary-intents'] a[data-testid='control-room-explore-search']"
           )

    refute has_element?(
             lv,
             "[data-testid='control-room-verdict'] [data-testid='control-room-verify-change']"
           )

    refute has_element?(
             lv,
             "[data-testid='control-room-verdict'] [data-testid='control-room-explore-search']"
           )

    # Phase 187 (E-10): the two intent cards are words only, with no icon and no flag.
    assert has_element?(lv, ".ops-intent-card .ops-intent-card__title", "Try a search")
    refute has_element?(lv, ".ops-intent-card svg")
    refute has_element?(lv, ".ops-intent-card__icon")
    refute has_element?(lv, ".ops-intent-card__flag")
    refute html =~ "Start here"
  end

  test "healthy wording requires complete evidence and keeps freshness explicit", %{conn: conn} do
    put_healthy_posture_config!()

    {:ok, lv, html} = live(conn, ~p"/ops")

    assert has_element?(lv, "[data-testid='control-room-verdict']", "No sync failures found")
    assert html =~ "No failed sync jobs or Meilisearch tasks were found across 2 schemas."
    assert html =~ "Document visibility is checked separately."

    assert has_element?(
             lv,
             "[data-testid='control-room-health-link'][href='/ops/health']",
             "View search health"
           )

    assert has_element?(
             lv,
             "[data-testid='control-room-secondary-intents'] a[data-testid='control-room-verify-change']"
           )

    assert has_element?(
             lv,
             "[data-testid='control-room-secondary-intents'] a[data-testid='control-room-explore-search']"
           )

    refute html =~ "Observed search health"
    assert_before(html, "No failed sync jobs or Meilisearch tasks", "control-room-health-link")
    assert_before(html, "control-room-health-link", "control-room-secondary-intents")
  end

  test "partial refresh retains the prior complete observation and does not announce success", %{
    conn: conn
  } do
    put_healthy_posture_config!()
    {:ok, lv, initial_html} = live(conn, ~p"/ops")

    assert initial_html =~ "No failed sync jobs or Meilisearch tasks were found across 2 schemas."

    Application.put_env(:scrypath_ops, :control_room_client_state, :unavailable)
    lv |> element("#control-room-refresh") |> render_click()

    refreshed_html = render(lv)

    assert has_element?(
             lv,
             "[data-testid='control-room-refresh-issue']",
             "Search health refresh incomplete."
           )

    assert has_element?(
             lv,
             "[data-testid='control-room-refresh-affected-scope']",
             "source evidence incomplete"
           )

    assert has_element?(
             lv,
             "[data-testid='control-room-verdict'] .ops-verdict__label",
             "Partial observation"
           )

    refute refreshed_html =~
             "No failed sync jobs or Meilisearch tasks were found across 2 schemas."

    assert refreshed_html =~ "Current partial observation:"
    refute refreshed_html =~ "Search health refreshed."
    assert has_element?(lv, "[data-testid='control-room-health-link'][href='/ops/health']")
  end

  test "partial refresh without a prior complete observation is labeled accurately", %{conn: conn} do
    put_healthy_posture_config!()
    Application.put_env(:scrypath_ops, :control_room_client_state, :unavailable)
    {:ok, lv, _initial_html} = live(conn, ~p"/ops")

    lv |> element("#control-room-refresh") |> render_click()

    refreshed_html = render(lv)

    assert has_element?(
             lv,
             "[data-testid='control-room-refresh-issue']",
             "No prior complete observation is available"
           )

    assert has_element?(lv, "[data-testid='control-room-verdict']", "Partial observation")
    assert refreshed_html =~ "Incomplete observation checked:"
    refute refreshed_html =~ "Earlier source observations are retained"
    assert refreshed_html =~ "Partial observation"
    refute refreshed_html =~ "Search health refreshed."
  end

  test "a clean refresh reports success and updates the visible observation", %{conn: conn} do
    put_healthy_posture_config!()
    {:ok, lv, _html} = live(conn, ~p"/ops")

    lv |> element("#control-room-refresh") |> render_click()

    assert render(lv) =~ "Search health refreshed."
    refute has_element?(lv, "[data-testid='control-room-refresh-issue']")
  end

  # Phase 187 E-06: the verdict shows the worst row status, takes its kind from the worst row
  # (LD-10), and says Clear only when every row is clear.
  describe "verdict status (E-06)" do
    test "a failed row makes an error verdict that says Failed", %{conn: conn} do
      put_degraded_posture_config!()
      {:ok, lv, html} = live(conn, ~p"/ops")

      verdict = "[data-testid='control-room-verdict'][data-verdict-kind='error']"
      assert has_element?(lv, "#{verdict} [data-sync-status='failed']", "Failed")
      refute has_element?(lv, "[data-testid='control-room-verdict'] [data-sync-status='clear']")
      refute html =~ "ops-verdict-icon"
    end

    test "every row clear makes a neutral verdict that says Clear", %{conn: conn} do
      put_healthy_posture_config!()
      {:ok, lv, _html} = live(conn, ~p"/ops")

      verdict = "[data-testid='control-room-verdict'][data-verdict-kind='neutral']"
      assert has_element?(lv, "#{verdict} [data-sync-status='clear']", "Clear")
    end

    test "rows nobody could check never read Clear", %{conn: conn} do
      put_healthy_posture_config!()
      Application.put_env(:scrypath_ops, :control_room_client_state, :unavailable)
      {:ok, lv, _html} = live(conn, ~p"/ops")

      assert has_element?(lv, "[data-testid='control-room-verdict'][data-verdict-kind='warning']")
      refute has_element?(lv, "[data-testid='control-room-verdict'] [data-sync-status]")
      assert has_element?(lv, "[data-testid='control-room-verdict']", "Partial observation")
    end

    test "unconfigured and missing-backend states render no verdict, status word or Clear", %{
      conn: conn
    } do
      Application.put_env(:scrypath_ops, :schema_allowlist, [])
      Application.put_env(:scrypath_ops, :backend, Scrypath.Meilisearch)
      {:ok, lv, html} = live(conn, ~p"/ops")

      assert has_element?(lv, "[data-testid='control-room-unconfigured']")
      refute has_element?(lv, "[data-testid='control-room-verdict']")
      refute html =~ "data-sync-status"
      refute html =~ "Clear"

      Application.put_env(:scrypath_ops, :schema_allowlist, [OpsPostA])
      Application.delete_env(:scrypath_ops, :backend)
      {:ok, lv, html} = live(conn, ~p"/ops")

      assert has_element?(lv, "[data-testid='control-room-missing-backend']")
      refute has_element?(lv, "[data-testid='control-room-verdict']")
      refute html =~ "data-sync-status"
    end

    test "a retained observation keeps its sentences and its warning notice", %{conn: conn} do
      put_healthy_posture_config!()
      {:ok, lv, _html} = live(conn, ~p"/ops")

      Application.put_env(:scrypath_ops, :control_room_client_state, :unavailable)
      lv |> element("#control-room-refresh") |> render_click()

      assert has_element?(
               lv,
               "[data-testid='control-room-refresh-issue']",
               "Earlier source observations are retained"
             )

      assert has_element?(
               lv,
               "[data-testid='control-room-verdict']",
               "Current partial observation:"
             )
    end

    # Clear needs an observation. A failed refresh leaves the earlier observation on screen, and
    # Clear is not shown beside it (187 review IN-02).
    test "a retained or partial observation shows no status word; a healthy one still does", %{
      conn: conn
    } do
      verdict = "[data-testid='control-room-verdict']"

      put_healthy_posture_config!()
      {:ok, healthy, _html} = live(conn, ~p"/ops")
      assert has_element?(healthy, "#{verdict} [data-sync-status='clear']", "Clear")

      Application.put_env(:scrypath_ops, :control_room_client_state, :unavailable)
      healthy |> element("#control-room-refresh") |> render_click()

      assert has_element?(healthy, "#{verdict} .ops-verdict__label", "Partial observation")
      assert has_element?(healthy, verdict, "Search health could not be fully checked")
      refute has_element?(healthy, "#{verdict} [data-sync-status]")

      {:ok, no_prior, _html} = live(conn, ~p"/ops")
      no_prior |> element("#control-room-refresh") |> render_click()

      assert has_element?(no_prior, "#{verdict} .ops-verdict__label", "Partial observation")
      refute has_element?(no_prior, "#{verdict} [data-sync-status]")
    end

    # Only Clear is dropped beside a retained observation. A retained check that found failed
    # work still says Failed (the word is the non-colour cue for the error rule) and never Clear
    # (190 review WR-01).
    test "a retained degraded observation keeps its Failed word and never reads Clear", %{
      conn: conn
    } do
      verdict = "[data-testid='control-room-verdict']"
      failed = "#{verdict}[data-verdict-kind='error'] [data-sync-status='failed']"

      put_degraded_posture_config!()
      {:ok, lv, _html} = live(conn, ~p"/ops")
      assert has_element?(lv, failed, "Failed")

      Application.put_env(:scrypath_ops, :control_room_client_state, :unavailable)
      lv |> element("#control-room-refresh") |> render_click()

      assert has_element?(
               lv,
               "[data-testid='control-room-refresh-issue']",
               "Earlier source observations are retained"
             )

      refute has_element?(lv, failed, "Failed")
      assert has_element?(lv, verdict, "historical failures: 1")
      assert has_element?(lv, "#{verdict} .ops-verdict__label", "Partial observation")
      assert has_element?(lv, verdict, "Incomplete observation checked:")
      refute has_element?(lv, "#{verdict} [data-sync-status='clear']")
      refute lv |> element(verdict) |> render() =~ "Clear"
    end
  end

  defp put_degraded_posture_config!, do: ControlRoomStubs.put_degraded_posture!()

  defp put_healthy_posture_config!, do: ControlRoomStubs.put_healthy_posture!()

  defp assert_before(html, first, second) do
    assert {first_pos, _} = :binary.match(html, first)
    assert {second_pos, _} = :binary.match(html, second)
    assert first_pos < second_pos
  end
end
