# Shared helpers for the grader scripts that run inside the grader container with `mix run`.
# Walker code is called only through the fixed contract names (WalkApp.Content). Reads of the search server use the master key.
defmodule Grade do
  require Logger
  Logger.configure(level: :warning)

  def finish(code, word, msg) do
    IO.puts("GRADE-RESULT #{word} :: #{msg}")
    System.halt(code)
  end

  def pass(msg), do: finish(0, "pass", msg)
  def fail(msg), do: finish(1, "fail", msg)
  def not_attempted(msg), do: finish(2, "not-attempted", msg)
  def instrument(msg), do: finish(70, "instrument-error", msg)

  def token(prefix \\ "grade"),
    do: prefix <> Base.encode16(:crypto.strong_rand_bytes(4), case: :lower)

  defp base, do: System.fetch_env!("MEILISEARCH_URL")
  defp master, do: System.fetch_env!("MEILI_MASTER_KEY")

  # {status, decoded_json_or_nil}
  def meili(method, path, body \\ nil) do
    # mix prunes OTP applications the project does not list from the code path; inets is needed for the plain HTTP client
    Enum.each(
      Path.wildcard(Path.join(:code.root_dir(), "lib/inets-*/ebin")),
      &:code.add_pathz(String.to_charlist(&1))
    )

    :inets.start()
    url = String.to_charlist(base() <> path)
    headers = [{~c"authorization", String.to_charlist("Bearer " <> master())}]

    request =
      case body do
        nil -> {url, headers}
        b -> {url, headers, ~c"application/json", Jason.encode!(b)}
      end

    case :httpc.request(method, request, [timeout: 20_000], body_format: :binary) do
      {:ok, {{_, status, _}, _h, resp}} ->
        {status, if(resp == "", do: nil, else: Jason.decode!(resp))}

      other ->
        instrument("search server request failed: #{inspect(other)}")
    end
  end

  # Index uid of the walker's index: the single index that carries settings.
  def index_uid do
    {200, %{"results" => idx}} = meili(:get, "/indexes?limit=100")

    with_settings =
      Enum.filter(idx, fn %{"uid" => uid} ->
        {200, s} = meili(:get, "/indexes/#{uid}/settings")
        (s["filterableAttributes"] || []) != [] or (s["sortableAttributes"] || []) != []
      end)

    case with_settings do
      [%{"uid" => uid}] -> uid
      [] -> fail("no index with settings on the server")
      _ -> instrument("several indexes carry settings")
    end
  end

  def doc(uid, id) do
    case meili(:get, "/indexes/#{uid}/documents/#{id}") do
      {200, d} -> d
      {404, _} -> nil
      other -> instrument("document read failed: #{inspect(other)}")
    end
  end

  # Poll a condition (never sleep a fixed time). Returns true when it held before the deadline.
  def until(fun, timeout_ms \\ 60_000) do
    deadline = System.monotonic_time(:millisecond) + timeout_ms
    do_until(fun, deadline)
  end

  defp do_until(fun, deadline) do
    cond do
      fun.() -> true
      System.monotonic_time(:millisecond) > deadline -> false
      true -> Process.sleep(300) && do_until(fun, deadline)
    end
  end

  # Wait until the server has no unfinished tasks for this index.
  def tasks_idle(uid, timeout_ms \\ 60_000) do
    until(
      fn ->
        {200, %{"results" => r}} =
          meili(:get, "/tasks?indexUids=#{uid}&statuses=enqueued,processing")

        r == []
      end,
      timeout_ms
    )
  end

  def ids(result), do: Enum.map(result.records, & &1.id)
end
