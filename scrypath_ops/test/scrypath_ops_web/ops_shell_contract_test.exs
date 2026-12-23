defmodule ScrypathOpsWeb.OpsShellContractTest do
  @moduledoc false
  # Phase 49 OPSUX-05: structural contracts for `/ops` shell (D-19) — no Phase 48 IA duplication.
  use ScrypathOpsWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  alias ScrypathOpsWeb.CoreComponents
  alias ScrypathOps.Test.OpsPostA
  alias ScrypathOps.Test.OpsPostB
  alias ScrypathOps.Test.SearchPlaygroundStubAdapter

  @root_template Path.join(
                   __DIR__,
                   "../../lib/scrypath_ops_web/components/layouts/root.html.heex"
                 )
                 |> Path.expand()

  @app_js Path.join(__DIR__, "../../assets/js/app.js") |> Path.expand()
  @ops_hooks Path.join(__DIR__, "../../assets/js/ops_hooks.js") |> Path.expand()
  @storybook_js Path.join(__DIR__, "../../assets/js/storybook.js") |> Path.expand()
  @storybook_bundle Path.join(__DIR__, "../../priv/static/assets/js/storybook.js")
                    |> Path.expand()
  @host_js Path.join(__DIR__, "../../../examples/scrypath_ecommerce/assets/js/app.js")
           |> Path.expand()

  defmodule OpsShellContractMeili do
    @moduledoc false

    # Every index exists, and a prepared one is newer than its live index.
    def get_index(index, _config) do
      day = if String.ends_with?(index, "__reindex"), do: "02", else: "01"
      {:ok, %{"uid" => index, "createdAt" => "2026-01-#{day}T00:00:00Z"}}
    end

    def tasks(filters, config) do
      uids = filters[:index_uids] || []

      if "octst_ops_post_a" in uids do
        {:error, :boom}
      else
        {:ok, %{results: Keyword.get(config, :meilisearch_tasks, [])}}
      end
    end

    def get_settings(_index, _config), do: {:error, :settings}
  end

  defmodule OpsShellContractObanInspector do
    @moduledoc false
    def list_jobs(_schema_module, config) do
      {:ok, Keyword.get(config, :oban_jobs, [])}
    end
  end

  defmodule RecordingOban do
    @moduledoc false
    def insert(changeset) do
      job = Ecto.Changeset.apply_changes(changeset)
      {:ok, %{job | id: 991, state: "available"}}
    end
  end

  setup do
    keys = ~w(
      schema_allowlist backend sync_mode index_prefix meilisearch_url meilisearch_client
      meilisearch_tasks oban oban_queue oban_inspector oban_jobs search_playground_adapter
      search_stub_variant
    )a

    previous = Map.new(keys, &{&1, Application.get_env(:scrypath_ops, &1)})

    Application.put_env(:scrypath_ops, :schema_allowlist, [OpsPostA, OpsPostB])
    Application.put_env(:scrypath_ops, :backend, Scrypath.Meilisearch)
    Application.put_env(:scrypath_ops, :sync_mode, :manual)
    Application.put_env(:scrypath_ops, :index_prefix, "octst")
    Application.put_env(:scrypath_ops, :meilisearch_url, "http://localhost:7700")
    Application.put_env(:scrypath_ops, :meilisearch_client, OpsShellContractMeili)

    Application.put_env(:scrypath_ops, :meilisearch_tasks, [
      %{
        "uid" => 1,
        "status" => "succeeded",
        "type" => "documentAdditionOrUpdate",
        "indexUid" => "octst_ops_post_b",
        "finishedAt" => "2026-04-16T18:00:00Z"
      }
    ])

    Application.put_env(:scrypath_ops, :oban, RecordingOban)
    Application.put_env(:scrypath_ops, :oban_queue, :search_sync)
    Application.put_env(:scrypath_ops, :oban_inspector, OpsShellContractObanInspector)

    Application.put_env(:scrypath_ops, :oban_jobs, [
      %{
        id: 501,
        state: "retryable",
        worker: "Scrypath.Oban.UpsertWorker",
        queue: "search_sync",
        args: %{
          "operation" => "upsert",
          "schema" => "Elixir.ScrypathOps.Test.OpsPostA",
          "backend" => "Elixir.Scrypath.Meilisearch",
          "index" => "octst_ops_post_a",
          "document_count" => 1,
          "document_ids" => [1],
          "documents" => [
            %{"id" => 1, "data" => %{"title" => "One"}, "source" => "fields"}
          ]
        }
      }
    ])

    Application.put_env(:scrypath_ops, :search_playground_adapter, SearchPlaygroundStubAdapter)
    Application.put_env(:scrypath_ops, :search_stub_variant, :ok)

    on_exit(fn ->
      Enum.each(previous, fn
        {k, nil} -> Application.delete_env(:scrypath_ops, k)
        {k, v} -> Application.put_env(:scrypath_ops, k, v)
      end)
    end)

    :ok
  end

  defp assert_ops_shell!(html, title_fragment) do
    assert html =~ "data-phx-session"
    assert html =~ title_fragment
    assert html =~ ~r/href="\/assets\/css\/app(?:-[^"]+)?\.css(?:\?[^"]*)?"/
    assert html =~ ~r/src="\/assets\/js\/app(?:-[^"]+)?\.js(?:\?[^"]*)?"/
    assert html =~ ~s(id="flash-group")
    assert Regex.scan(~r/id=\"flash-group\"/, html) |> length() == 1
    assert html =~ ~s(id="ops-main")
    assert html =~ "Skip to operator content"
    assert html =~ ~s(href="#ops-main")
    assert html =~ ~s(id="ops-page-title")
    assert html =~ ~s(aria-current="page")

    assert Regex.scan(
             ~r/<a[^>]*class=\"[^\"]*ops-nav-item-active[^\"]*\"[^>]*aria-current=\"page\"/,
             html
           )
           |> length() == 2

    assert html =~ ~s(href="/ops/health")
    assert html =~ ~s(id="ops-shell-frame")
    assert html =~ ~s(phx-hook="OpsNavDrawer")
    assert html =~ ~s(class="ops-sidebar")
    assert html =~ ~s(id="ops-mobile-nav")
    assert html =~ ~s(data-ops-nav-drawer)
    assert html =~ ~s(data-ops-nav-panel)
    assert html =~ ~s(data-ops-nav-open)
    assert html =~ ~s(aria-label="Open navigation")
    assert html =~ ~s(aria-controls="ops-mobile-nav")
    assert html =~ ~s(aria-expanded="false")
    assert html =~ ~s(aria-label="Close navigation")
    assert html =~ ~s(data-ops-nav-link)
    # The shell renders the canonical horizontal wordmark in both themes; the
    # enclosing logo-only home link retains its accessible name.
    assert html =~ ~s(ops-wordmark)
    assert html =~ ~s(src="/ops/images/scrypath-wordmark.svg")
    assert html =~ ~s(src="/ops/images/scrypath-wordmark-inverse.svg")
    assert html =~ ~s(aria-label="Scrypath home")
    # The shell has no separate top bar on a wide screen: the sidebar carries the command hint and
    # the two preferences, and the phone bar carries the hint beside the navigation trigger.
    assert html =~ ~s(class="ops-sidebar__command")
    assert html =~ ~s(class="ops-sidebar__preferences")
    assert html =~ ~s(class="ops-mobile-nav__preferences")
    assert html =~ ~s(class="ops-preferences")
    assert html =~ ~s(id="ops-preferences-time-label")
    assert html =~ ~s(id="ops-mobile-preferences-time-label")
    assert html =~ ~s(id="theme-toggle")
    assert html =~ ~s(id="theme-toggle-drawer")

    # Each preference control is unique on the page, so a screen reader never meets two controls
    # with one id and the theme script keeps one selected button per toggle.
    for id <- [
          "theme-toggle",
          "theme-toggle-drawer",
          "ops-preferences-time-label",
          "ops-mobile-preferences-time-label"
        ] do
      assert Regex.scan(~r/id="#{id}"/, html) |> length() == 1, "#{id} must appear once"
    end

    assert html =~ ~s(class="ops-theme-toggle)
    assert Regex.scan(~r/class=\"[^\"]*ops-theme-toggle__button/, html) |> length() == 6
    assert Regex.scan(~r/data-phx-theme=\"(?:system|light|dark)\"/, html) |> length() == 6
    assert html =~ ~s(aria-label="Theme preference")
    assert html =~ ~s(aria-label="Use system theme")
    assert html =~ ~s(aria-label="Use light theme")
    assert html =~ ~s(aria-label="Use dark theme")

    assert Regex.scan(
             ~r/class=\"[^\"]*ops-theme-toggle__button[^\"]*\"[^>]*aria-pressed=\"false\"/,
             html
           )
           |> length() == 6

    assert Regex.scan(~r/data-theme-selected=\"false\"/, html) |> length() == 6
    assert html =~ ~s(id="ops-command-palette")
    assert html =~ ~s(phx-hook="CommandPalette")
    assert html =~ ~s(data-cheatsheet="ops-cheatsheet")
    assert Regex.scan(~r/data-ops-command-open/, html) |> length() == 2
    # The hint's accessible name comes from its visible text; an aria-label that omits the
    # shortcut text fails WCAG 2.5.3 (axe label-content-name-mismatch).
    hints = Regex.scan(~r/<button[^>]*data-ops-command-open[^>]*>.*?<\/button>/s, html)

    for [hint] <- hints do
      refute hint =~ "aria-label"
      assert hint =~ "Go to…"
    end

    assert html =~ ~s(aria-keyshortcuts="Meta+K Control+K")
    assert html =~ ~s(id="ops-cmdk")
    assert html =~ ~s(id="ops-cheatsheet")
    assert html =~ ~s(data-cmdk-close)
    assert html =~ ~s(data-cmdk-input)
    assert html =~ ~s(data-cmdk-empty)
    assert Regex.scan(~r/data-cmdk-item/, html) |> length() == 7
    assert Regex.scan(~r/aria-selected=\"false\"/, html) |> length() == 7
    assert Regex.scan(~r/id=\"ops-cmdk-item-\d+\"/, html) |> length() == 7
    assert html =~ ~s(aria-controls="ops-cmdk-list")
  end

  describe "ops shell markers" do
    test "/ops/health", %{conn: conn} do
      {:ok, _lv, html} = live(conn, ~p"/ops/health")
      assert_ops_shell!(html, "Search health")
    end

    test "/ops/failed-sync", %{conn: conn} do
      {:ok, _lv, html} = live(conn, ~p"/ops/failed-sync")
      assert_ops_shell!(html, "Failed sync work")
    end

    test "/ops/sync-and-index", %{conn: conn} do
      {:ok, _lv, html} = live(conn, ~p"/ops/sync-and-index")
      assert_ops_shell!(html, "Sync and index")
    end

    test "/ops/search", %{conn: conn} do
      {:ok, _lv, html} = live(conn, ~p"/ops/search")
      assert_ops_shell!(html, "Search")
    end

    # The Control room label lives in three literals that must agree: the nav item title in
    # `Layouts` (compared with the page title to set `aria-current`), the page title in
    # `ControlRoomLive`, and the command palette item in `OpsUi`. A mismatch silently drops
    # `aria-current="page"`, so each is asserted here.
    test "/ops", %{conn: conn} do
      {:ok, lv, html} = live(conn, ~p"/ops")
      assert_ops_shell!(html, "Control room")

      assert has_element?(lv, "a[href='/ops'][aria-current='page']", "Control room")

      # The document title, read from the connected view and from the dead render's <title>.
      assert page_title(lv) =~ ~r/^Control room/

      assert html
             |> LazyHTML.from_document()
             |> LazyHTML.query("title")
             |> LazyHTML.text()
             |> String.trim() =~ ~r/^Control room/

      # The command palette's first item is the Control room.
      assert has_element?(lv, "#ops-cmdk-item-0 .ops-cmdk__item-label", "Control room")

      # On another route the Control room link is not current, so loosening the match fails.
      {:ok, health, _html} = live(conn, ~p"/ops/health")
      assert has_element?(health, "a[href='/ops/health'][aria-current='page']")
      refute has_element?(health, "a[href='/ops'][aria-current]")
    end
  end

  test "root theme provider synchronizes selected theme button state" do
    source = File.read!(@root_template)

    assert source =~ "syncThemeButtons"
    assert source =~ "normalizeTheme"
    assert source =~ "readStoredTheme"
    assert source =~ "currentPreference = normalizeTheme(theme)"
    assert source =~ "Keep the current page usable when browser storage is denied."
    assert source =~ "querySelectorAll(\"[data-phx-theme]\")"
    assert source =~ "setAttribute(\"aria-pressed\""
    assert source =~ "setAttribute(\"data-theme-selected\""
    assert source =~ "syncThemeButtons();"
    assert source =~ "DOMContentLoaded"
    assert source =~ "closest(\"[data-phx-theme]\")"
    assert source =~ "phx:page-loading-stop"
  end

  test "theme preference buttons show their choices beside the icons", %{conn: conn} do
    {:ok, _lv, html} = live(conn, ~p"/ops/health")

    assert html =~ ~s(<span>System</span>)
    assert html =~ ~s(<span>Light</span>)
    assert html =~ ~s(<span>Dark</span>)
  end

  test "shortcut sheet advertises command palette shortcut across platforms", %{conn: conn} do
    {:ok, _lv, html} = live(conn, ~p"/ops/health")

    assert html =~ "Command or Control K"
    assert html =~ "<kbd"
    assert html =~ "Ctrl"
  end

  test "command palette hook opens from visible shortcut affordances" do
    source = File.read!(@ops_hooks)

    assert source =~ ~S|closest("[data-ops-command-open]")|
    assert source =~ ~S|document.addEventListener("click", this.onCommandOpenClick)|
    assert source =~ ~S|document.removeEventListener("click", this.onCommandOpenClick)|
    assert source =~ "this.open()"
  end

  test "standalone and mounted LiveSockets share all operator hooks" do
    assert Regex.match?(
             ~r/import\s+\{\s*CommandPalette,\s*OpsNavDrawer,\s*OpsModal,\s*OpsRefreshButton,\s*OpsToast,\s*OpsTimestampCopy\s*\}\s+from\s+"\.\/ops_hooks"/,
             File.read!(@app_js)
           )

    assert Regex.match?(
             ~r/import\s+\{\s*CommandPalette,\s*OpsNavDrawer,\s*OpsModal,\s*OpsRefreshButton,\s*OpsToast,\s*OpsTimestampCopy\s*\}\s+from\s+"\.\.\/\.\.\/\.\.\/\.\.\/scrypath_ops\/assets\/js\/ops_hooks"/,
             File.read!(@host_js)
           )

    assert File.read!(@host_js) =~
             "hooks: { CommandPalette, OpsNavDrawer, OpsModal, OpsRefreshButton, OpsToast, OpsTimestampCopy, OpsSearchDraft, OpsHelpAnchor, OpsFieldValidation }"

    refute File.read!(@host_js) =~ "const CommandPalette ="

    # The catalog iframe registers the same hooks as app.js (minus the colocated hooks, none of which exist).
    storybook_js = File.read!(@storybook_js)

    assert Regex.match?(
             ~r/import\s+\{\s*CommandPalette,\s*OpsNavDrawer,\s*OpsModal,\s*OpsRefreshButton,\s*OpsToast,\s*OpsTimestampCopy\s*\}\s+from\s+"\.\/ops_hooks"/,
             storybook_js
           )

    assert Regex.match?(
             ~r/import\s+\{\s*OpsSearchDraft,\s*OpsHelpAnchor,\s*OpsFieldValidation\s*\}\s+from\s+"\.\/ops_search"/,
             storybook_js
           )

    app_hooks = hook_names(File.read!(@app_js), "hooks") -- ["...colocatedHooks"]
    storybook_hooks = hook_names(storybook_js, "Hooks")

    assert length(storybook_hooks) == 9
    assert Enum.sort(storybook_hooks) == Enum.sort(app_hooks)
  end

  test "the tracked storybook bundle carries the hooks and the theme hook" do
    # esbuild is dev-only, so the test env cannot rebuild the bundle; this is the cheap freshness
    # check, and the render-all ?hash= assertion proves the bundle is served.
    bundle = File.read!(@storybook_bundle)

    assert bundle =~ "window.storybook"
    assert bundle =~ "data-theme"

    for hook <- hook_names(File.read!(@storybook_js), "Hooks") do
      assert bundle =~ hook, "bundle is missing hook #{hook}"
    end
  end

  defp hook_names(source, key) do
    [_, body] = Regex.run(~r/#{key}:\s*\{([^}]*)\}/, source)
    body |> String.split(",") |> Enum.map(&String.trim/1) |> Enum.reject(&(&1 == ""))
  end

  test "timestamp copy waits for browser outcome and uses shared info timeout" do
    source = File.read!(@ops_hooks)

    assert source =~ "const OPS_INFO_DISMISS_MS = 4000"
    assert source =~ "await clipboard.writeText(exact)"
    assert source =~ "Could not copy timestamp. Select and copy the exact value below."

    assert source =~ ~s|notify("Timestamp copied")|

    assert File.read!(Path.expand("../../assets/js/ops_notifications.js", __DIR__)) =~
             "data-ops-notification-source"

    assert source =~ "data-ops-timestamp-copy"
  end

  test "flash component exposes persistent, correctly announced feedback" do
    info =
      render_component(&CoreComponents.flash/1,
        kind: :info,
        flash: %{"info" => "Saved search."}
      )

    error =
      render_component(&CoreComponents.flash/1,
        kind: :error,
        flash: %{"error" => "Search sync failed."}
      )

    assert info =~ ~s(role="status")
    assert info =~ "ops-flash"
    assert info =~ "ops-flash--info"
    assert info =~ "Saved search."
    assert info =~ ~s(aria-label="Close notification")
    assert info =~ "lv:clear-flash"

    # Phase 187 (LD-6): the toast says what happened in words. The only svg is the close glyph.
    assert Regex.scan(~r/<svg\b/, info) |> length() == 1
    assert info |> LazyHTML.from_fragment() |> LazyHTML.query(".alert > svg") |> Enum.count() == 0

    assert info
           |> LazyHTML.from_fragment()
           |> LazyHTML.query("button[aria-label='Close notification'] svg")
           |> Enum.count() == 1

    assert error =~ ~s(role="alert")
    assert error =~ "ops-flash"
    assert error =~ "ops-flash--error"
    assert error =~ "Search sync failed."
    assert error =~ ~s(aria-label="Close notification")
    assert error =~ "lv:clear-flash"
    assert Regex.scan(~r/<svg\b/, error) |> length() == 1

    assert error |> LazyHTML.from_fragment() |> LazyHTML.query(".alert > svg") |> Enum.count() ==
             0

    assert error
           |> LazyHTML.from_fragment()
           |> LazyHTML.query("button[aria-label='Close notification'] svg")
           |> Enum.count() == 1

    # The close glyph is a full-opacity control glyph, not a faded one.
    refute info =~ "opacity-40"
    refute error =~ "opacity-40"
  end
end
