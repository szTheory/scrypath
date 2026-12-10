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
  # Static files never reach this plug and the storybook's own assets do not depend on source, so
  # neither triggers a compile.
  @behaviour Plug

  import Plug.Conn

  alias ScrypathOps.Catalog.Freshness

  @asset_prefix "/storybook/assets"
  @iframe_prefix "/storybook/iframe"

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
      reloader = conn.private.phoenix_endpoint.config(:reloader) -> reload(conn, reloader)
      true -> conn
    end
  end

  defp reload(conn, reloader), do: Phoenix.CodeReloader.call(conn, reloader: reloader)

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
