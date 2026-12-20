defmodule ScrypathOps.Catalog.Reload do
  @moduledoc false

  # Keeps what a reviewer sees in step with the checkout. On every page request, before the router:
  #
  #   * When settings or libraries changed after the server started (`Freshness`), nothing a running
  #     VM can do would help, so the page is served as it is with a plain banner asking for a
  #     restart. The code reloader is skipped: it would answer every request with its own error page.
  #   * Otherwise the endpoint's `:reloader` (a two-argument function; `Phoenix.CodeReloader.reload/2`
  #     in `config/dev.exs`) compiles whatever changed in the app and its path dependencies, so a
  #     refresh shows the current stories, components and fixtures. A compile error is answered by
  #     the reloader's own error page. With no `:reloader` (the test config) nothing is reloaded.
  #
  # The compile check is not free: a Mix compile of this app costs about a second even when nothing
  # changed, and the boot-time protocol consolidation can make it several. The serve task therefore
  # records the newest source mtime once the server is up (`mark_current/0`), and a request runs the
  # reloader only when a watched source file is newer. A page with no source change is served
  # without compiling; the first request after an edit pays the compile once. The endpoint also
  # passes `--no-consolidate-protocols` to the reloader (config/dev.exs), so that compile does not
  # reconsolidate every protocol; a protocol or implementation change still needs a restart.
  #
  # Static files never reach this plug and the storybook's own assets do not depend on source, so
  # neither triggers a compile.
  @behaviour Plug

  import Plug.Conn

  alias ScrypathOps.Catalog.Freshness

  @asset_prefix "/storybook/assets"
  @iframe_prefix "/storybook/iframe"
  @mtime_key {__MODULE__, :source_mtime}

  # The sources the reloader compiles: this app's `lib`, the catalog's own `lib`, and the fixtures
  # path dependency. Stories are `.exs` and are compiled by the storybook when a page loads, so they
  # do not need the Mix reloader.
  @watched [
    Path.expand("../../../../lib", __DIR__),
    Path.expand("../../..", __DIR__),
    Path.expand("../../../../../fixtures/scrypath_fixtures/lib", __DIR__)
  ]

  @banner """
  <div id="catalog-out-of-date" role="status" style="position:fixed;left:0;right:0;bottom:0;z-index:2147483000;padding:10px 16px;background:#fff3cd;color:#3d2b00;border-top:2px solid #b45309;font:14px/1.4 system-ui,sans-serif;text-align:center"><strong>This storybook is out of date.</strong> Settings or libraries changed after it started. Stop it and start it again, then refresh this page.</div>
  """

  @impl Plug
  def init(opts), do: opts

  @impl Plug
  def call(%Plug.Conn{request_path: @asset_prefix <> _rest} = conn, _opts), do: conn

  def call(conn, _opts) do
    cond do
      Freshness.restart_needed?() -> banner(conn)
      reloader = conn.private.phoenix_endpoint.config(:reloader) -> maybe_reload(conn, reloader)
      true -> conn
    end
  end

  @doc "Records the current source mtime, so the next request compiles only after an edit."
  @spec mark_current() :: :ok
  def mark_current do
    :persistent_term.put(@mtime_key, newest_source_mtime())
    :ok
  end

  @doc "Forgets the recorded mtime, so the next request runs the reloader (used by tests)."
  @spec forget() :: :ok
  def forget do
    :persistent_term.erase(@mtime_key)
    :ok
  end

  defp maybe_reload(conn, reloader) do
    newest = newest_source_mtime()

    case :persistent_term.get(@mtime_key, nil) do
      # No recorded mtime: the caller did not mark the server current, so compile once and remember.
      nil ->
        reload_and_remember(conn, reloader, newest)

      last when newest <= last ->
        conn

      _edited ->
        reload_and_remember(conn, reloader, newest)
    end
  end

  defp reload_and_remember(conn, reloader, newest) do
    conn = Phoenix.CodeReloader.call(conn, reloader: reloader)

    # A compile error is answered by the reloader's own error page; leave the mtime unrecorded so the
    # next request tries again once the source is fixed.
    if conn.halted do
      conn
    else
      :persistent_term.put(@mtime_key, newest)
      conn
    end
  end

  defp newest_source_mtime do
    @watched
    |> Enum.flat_map(&Path.wildcard(Path.join(&1, "**/*.ex")))
    |> Enum.reduce(0, fn path, newest ->
      case File.stat(path, time: :posix) do
        {:ok, %File.Stat{mtime: mtime}} -> max(newest, mtime)
        _other -> newest
      end
    end)
  end

  # Story iframes are the story itself, so the banner goes on the storybook's own pages only.
  defp banner(%Plug.Conn{request_path: @iframe_prefix <> _rest} = conn), do: conn

  defp banner(conn), do: register_before_send(conn, &inject/1)

  defp inject(conn) do
    with 200 <- conn.status,
         [type | _] <- get_resp_header(conn, "content-type"),
         true <- String.contains?(type, "text/html"),
         true <- is_binary(conn.resp_body) or is_list(conn.resp_body),
         body = IO.iodata_to_binary(conn.resp_body),
         [open] <- Regex.run(~r/<body[^>]*>/, body) do
      resp_body = String.replace(body, open, open <> @banner, global: false)
      %{conn | resp_body: resp_body}
    else
      _other -> conn
    end
  end
end
