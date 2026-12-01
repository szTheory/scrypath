defmodule Mix.Tasks.Verify.ReleasePublishTest do
  use ExUnit.Case, async: false

  alias Mix.Tasks.Verify.ReleasePublish

  # hexdocs.pm answers a versioned page with a redirect, and a version that was never published
  # redirects to a page that is missing. The step has to follow the redirect and fail there.
  describe "HexDocs step" do
    setup do
      {:ok, listener} =
        :gen_tcp.listen(0, [:binary, active: false, reuseaddr: true, ip: {127, 0, 0, 1}])

      {:ok, port} = :inet.port(listener)
      server = spawn_link(fn -> serve(listener) end)

      on_exit(fn ->
        Process.unlink(server)
        Process.exit(server, :kill)
        :gen_tcp.close(listener)
      end)

      %{base: "http://127.0.0.1:#{port}"}
    end

    test "a missing version fails", %{base: base} do
      assert {:error, message} = check("#{base}/scrypath/9.9.9")
      assert message =~ "#{base}/scrypath/9.9.9"
    end

    test "a published version passes", %{base: base} do
      assert :ok = check("#{base}/scrypath/0.4.0")
    end
  end

  # Until the check is public the file still compiles, and the tests fail by assertion.
  defp check(url) do
    if Code.ensure_loaded?(ReleasePublish) and
         function_exported?(ReleasePublish, :hexdocs_available?, 1) do
      apply(ReleasePublish, :hexdocs_available?, [url])
    else
      {:no_public_check, url}
    end
  end

  @routes %{
    "/scrypath/9.9.9" => {301, "/missing/9.9.9"},
    "/missing/9.9.9" => {404, nil},
    "/scrypath/0.4.0" => {301, "/found/0.4.0"},
    "/found/0.4.0" => {200, nil}
  }

  defp serve(listener) do
    case :gen_tcp.accept(listener) do
      {:ok, socket} ->
        handle(socket)
        serve(listener)

      {:error, _closed} ->
        :ok
    end
  end

  defp handle(socket) do
    with {:ok, request} <- :gen_tcp.recv(socket, 0, 2_000),
         [_, path] <- Regex.run(~r/^[A-Z]+ (\S+) HTTP/, request) do
      {status, location} = Map.get(@routes, path, {404, nil})
      location_header = if location, do: "Location: #{location}\r\n", else: ""

      :gen_tcp.send(
        socket,
        "HTTP/1.1 #{status} X\r\n#{location_header}Content-Length: 0\r\nConnection: close\r\n\r\n"
      )
    end

    :gen_tcp.close(socket)
  end
end
