defmodule ScrypathOpsWeb.CatalogReloadTest do
  # What a reviewer sees after the source changed: the catalog endpoint runs its reloader before the
  # page, so a refresh shows the edit, and says so on the page when only a restart can help.
  #
  # `mix scrypath_ops.catalog.serve` configures `Phoenix.CodeReloader.reload/2` as the endpoint's
  # `:reloader` (config/dev.exs). Running a real Mix compile inside the test VM is not an option, so
  # the reloader here is a function that does what a compile does to the running VM: it loads the
  # edited source of a story (a copy of the real Start here story with one sentence added, written
  # to a temp directory, so no tracked file is touched) over the old module. Everything else is the
  # real thing: the real endpoint, plug order, router, storybook and page render. The same edit with
  # no reloader configured is the planted failure: the page must keep showing the old text, so the
  # test can fail. The real server was checked end to end with a browser; see the pull request.
  #
  # Synchronous: the endpoint is a named process, its config and the freshness snapshot are
  # VM-wide, and the story module is redefined (and restored) for the whole VM.
  use ExUnit.Case, async: false

  import Phoenix.ConnTest

  alias ScrypathOps.Catalog.Freshness
  alias ScrypathOps.Catalog.Reload

  @endpoint ScrypathOps.Catalog.Endpoint

  @story_path Path.expand("../../storybook/welcome.story.exs", __DIR__)
  @marker "PLANTED-EDIT-VISIBLE"
  @anchor "Nothing here is an approved design."
  @banner_id "catalog-out-of-date"

  setup %{tmp_dir: tmp_dir} do
    previous_config = Application.get_env(:scrypath_ops, @endpoint)
    previous_snapshot = Freshness.get()

    on_exit(fn ->
      Application.put_env(:scrypath_ops, @endpoint, previous_config)
      Reload.forget()

      case previous_snapshot do
        nil -> :persistent_term.erase({ScrypathOps.Catalog, :freshness})
        snapshot -> Freshness.put(snapshot)
      end

      # Put the real story back into the VM for every later test.
      load_story(File.read!(@story_path))
    end)

    :persistent_term.erase({ScrypathOps.Catalog, :freshness})
    # No recorded mtime: the first request of each test runs the reloader, as the serve task does
    # not run here to mark the server current.
    Reload.forget()

    edited = Path.join(tmp_dir, "welcome.story.exs")
    File.write!(edited, String.replace(File.read!(@story_path), @anchor, "#{@anchor} #{@marker}"))

    {:ok, edited: edited}
  end

  # What a compile does to the VM: the edited source replaces the loaded module. The source is
  # compiled under the real file name, so the story still reports where it lives.
  defp load_story(source) do
    previous = Code.get_compiler_option(:ignore_module_conflict)
    Code.put_compiler_option(:ignore_module_conflict, true)

    try do
      Code.compile_string(source, @story_path)
    after
      Code.put_compiler_option(:ignore_module_conflict, previous)
    end
  end

  defp start_endpoint(reloader) do
    config = Application.get_env(:scrypath_ops, @endpoint, [])
    Application.put_env(:scrypath_ops, @endpoint, Keyword.put(config, :reloader, reloader))
    start_supervised!(@endpoint)
  end

  defp page(path \\ "/storybook/welcome"), do: build_conn() |> get(path) |> html_response(200)

  @moduletag :tmp_dir

  describe "a refresh shows the current source" do
    test "an edited story shows on the next request, with no restart", %{edited: edited} do
      start_endpoint(fn _endpoint, _opts ->
        load_story(File.read!(edited))
        :ok
      end)

      # The control: the page before the edit reaches the VM is the old page, and the edit is on disk.
      assert File.read!(edited) =~ @marker
      refute File.read!(@story_path) =~ @marker

      html = page()

      assert html =~ @marker
      assert html =~ "Where this storybook comes from"
    end

    test "the same edit is not shown when no reloader runs (the planted failure)", %{
      edited: edited
    } do
      start_endpoint(nil)

      # The edit is on disk, exactly as in the test above; nothing loads it.
      assert File.read!(edited) =~ @marker

      html = page()

      refute html =~ @marker
      assert html =~ @anchor
    end

    test "the reloader runs once per source change, not once per page or for the storybook's own assets" do
      test_pid = self()
      start_endpoint(fn _endpoint, _opts -> send(test_pid, :reloaded) && :ok end)

      # The first request compiles (no mtime is recorded yet); a second page with no source change
      # is served without compiling, and so is a story frame or the storybook's own assets.
      page()
      assert_received :reloaded
      refute_received :reloaded

      page()
      refute_received :reloaded

      page("/storybook/iframe/primitives/ops_button?variation_id=default&theme=light")
      refute_received :reloaded

      build_conn() |> get("/storybook/assets/css/phoenix_storybook.css")
      refute_received :reloaded

      build_conn() |> get("/assets/css/app.css")
      refute_received :reloaded

      # A source edit is what asks for another compile.
      Reload.forget()
      page()
      assert_received :reloaded
      refute_received :reloaded
    end

    test "a marked server serves the first page without compiling", %{edited: edited} do
      test_pid = self()
      start_endpoint(fn _endpoint, _opts -> send(test_pid, :reloaded) && :ok end)

      # What the serve task does once the app is compiled: record the source as current.
      Reload.mark_current()

      assert File.read!(edited) =~ @marker
      page()
      refute_received :reloaded
    end

    test "a compile error is answered with the reloader's error page, not a stale story" do
      start_endpoint(fn _endpoint, _opts -> {:error, "boom: planted compile error"} end)

      conn = get(build_conn(), "/storybook/welcome")

      assert conn.status == 500
      assert conn.resp_body =~ "boom: planted compile error"
    end
  end

  describe "the page says when it is out of date" do
    setup %{tmp_dir: tmp_dir} do
      config_file = Path.join(tmp_dir, "dev.exs")
      File.write!(config_file, "config :planted, value: 1\n")
      Freshness.put(Freshness.capture([config_file], Freshness.head()))
      {:ok, config_file: config_file}
    end

    test "no banner while the settings are the ones the server started with", %{
      config_file: config_file
    } do
      start_endpoint(nil)

      refute page() =~ @banner_id

      # Touching a file without changing it is not a change.
      File.write!(config_file, File.read!(config_file))
      refute page() =~ @banner_id
    end

    test "a plain banner on the storybook's pages once a settings file changed, gone when it is back",
         %{config_file: config_file} do
      test_pid = self()
      start_endpoint(fn _endpoint, _opts -> send(test_pid, :reloaded) && :ok end)
      original = File.read!(config_file)

      File.write!(config_file, "config :planted, value: 2\n")

      for path <- ["/storybook/welcome", "/storybook/primitives/ops_button"] do
        doc = path |> page() |> LazyHTML.from_document()
        banner = LazyHTML.query(doc, "##{@banner_id}")

        assert Enum.count(banner) == 1, "#{path}: expected one banner"
        text = LazyHTML.text(banner)
        assert text =~ "This storybook is out of date."
        assert text =~ "Stop it and start it again"
        assert ScrypathOps.Test.CatalogChecks.code_name_problems(text) == []
      end

      # A restart is the only fix, so the reloader is not asked (it would fail every page).
      refute_received :reloaded

      # A story's own frame is the story, not a place for a notice.
      refute page("/storybook/iframe/primitives/ops_button?variation_id=default&theme=light") =~
               @banner_id

      # Start here says the same, in words.
      welcome = page() |> LazyHTML.from_document()
      status = LazyHTML.query(welcome, "#catalog-freshness")
      assert LazyHTML.attribute(status, "data-catalog-freshness") == ["restart"]
      assert LazyHTML.text(status) =~ "Out of date."

      File.write!(config_file, original)
      refute page() =~ @banner_id
      assert_received :reloaded
    end
  end

  describe "the freshness check" do
    test "knows nothing without a snapshot and claims nothing" do
      assert Freshness.check(nil) == %{state: :unknown, changed: []}
      refute Freshness.restart_needed?(nil)

      start_endpoint(nil)
      status = page() |> LazyHTML.from_document() |> LazyHTML.query("#catalog-freshness")
      assert LazyHTML.attribute(status, "data-catalog-freshness") == ["unknown"]
      assert LazyHTML.text(status) =~ "Not checked."
    end

    test "a moved HEAD alone is not a restart: the pages already follow the files", %{
      tmp_dir: tmp_dir
    } do
      file = Path.join(tmp_dir, "mix.lock")
      File.write!(file, "%{}\n")
      snapshot = Freshness.capture([file], "aaaaaaaaaaaa")

      assert Freshness.check(snapshot, fn -> "aaaaaaaaaaaa" end).state == :current
      assert Freshness.check(snapshot, fn -> "bbbbbbbbbbbb" end).state == :moved
      assert Freshness.check(snapshot, fn -> "unknown" end).state == :current
      refute Freshness.restart_needed?(snapshot)

      File.write!(file, "%{changed: true}\n")

      assert %{state: :restart, changed: [^file]} =
               Freshness.check(snapshot, fn -> "bbbbbbbbbbbb" end)
    end

    test "a deleted file counts as a change", %{tmp_dir: tmp_dir} do
      file = Path.join(tmp_dir, "config.exs")
      File.write!(file, "x")
      snapshot = Freshness.capture([file], "unknown")

      File.rm!(file)

      assert Freshness.changed_files(snapshot) == [file]
    end

    test "the files a restart is needed for are the project's own settings and lock file" do
      names = Enum.map(Freshness.restart_files(), &Path.basename/1)

      for expected <- ["mix.exs", "mix.lock", "config.exs", "runtime.exs"] do
        assert expected in names
      end

      refute Enum.any?(Freshness.restart_files(), &String.contains?(&1, "/_build/"))
    end
  end
end
