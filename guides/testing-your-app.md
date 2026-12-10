# Testing your app

This guide shows how to test an app that uses Scrypath with no network and no running Meilisearch: the stub, the config and the tests below run offline in an ordinary `mix test`, for inline sync and for Oban-backed sync. It builds on the code of the [Golden path](golden-path.md): the `MyApp.Blog.Post` schema and the `MyApp.Content` context are the ones written there, and this guide does not repeat them.

## What this guide covers and what it promises

Scrypath ships no test backend or fake. What exists is the HTTP seam: Scrypath sends every Meilisearch request through Req, so you replace the server with a stub that you write and own, and you run Oban in its manual testing mode. This guide names no future test module; if you need more than it shows, open an issue as described in [Outside adopter intake](outside-adopter-intake.md).

Using that seam is a small support promise, so it is stated once, here:

> Supported in 0.4.x and pinned by a test in the Scrypath repository: `req_options` in `config :scrypath, :defaults` is passed to the
> HTTP client for every Meilisearch request, and its `plug:` and `retry:` entries work as shown here; the worker names
> `"Scrypath.Oban.UpsertWorker"` and `"Scrypath.Oban.DeleteWorker"`; and the job arguments `operation`, `schema` and `document_ids`.
> Everything else in a job, every other Scrypath module and every other `req_options` entry is not covered. If Scrypath changes its
> HTTP client, the change is listed as breaking in the CHANGELOG and this guide changes in the same release.

### Supported

- `req_options`
- `plug:`
- `retry:`
- `"Scrypath.Oban.UpsertWorker"`
- `"Scrypath.Oban.DeleteWorker"`
- `operation`
- `schema`
- `document_ids`

The list of what is not covered is at the end of this guide.
## Setup

A Phoenix app already depends on `plug`, which `Req.Test` needs. Point Scrypath at a host that cannot resolve and route its HTTP calls to a stub in `config/test.exs`:

```elixir
import Config

config :scrypath, :defaults,
  backend: Scrypath.Meilisearch,
  meilisearch_url: "http://meili.test:7700",
  repo: MyApp.Repo,
  inline_poll_interval: 1,
  req_options: [plug: {Req.Test, MyApp.Meili}, retry: false]

config :my_app, Oban, testing: :manual
```

- `req_options` is handed to the HTTP client for every Meilisearch request. `plug: {Req.Test, MyApp.Meili}` sends each request to the stub you register in a test instead of to the network. `retry: false` matters: by default the client retries a failing `GET /tasks/:uid` for several seconds, so a broken stub would make the test wait instead of fail.
- `inline_poll_interval: 1` makes an inline sync check its task after one millisecond. The default adds about 100 milliseconds to every inline call.
- There is no API key in test config, on purpose: nothing in a test should be able to authenticate against a real server.
- `config :my_app, Oban, testing: :manual` is used by the Oban part of this guide below. It makes Oban store jobs and run none of them, so a test decides when a job runs.

## The stub

Put this module in `test/support/meili_stub.ex`. It is yours, and it answers the three kinds of request an inline sync and a search make, and it raises on anything else:

```elixir
defmodule MyApp.MeiliStub do
  def stub(opts \\ []) do
    test = self()
    hits = Keyword.get(opts, :hits, [])

    fn conn ->
      body = conn |> Req.Test.raw_body() |> IO.iodata_to_binary()
      send(test, {:meili, conn.method, conn.request_path, body})

      case {conn.method, conn.path_info} do
        {"GET", ["tasks", uid]} ->
          Req.Test.json(conn, %{"uid" => String.to_integer(uid), "status" => "succeeded"})

        {"POST", ["indexes", _, "documents" | _]} ->
          Req.Test.json(conn, %{"taskUid" => 1, "status" => "enqueued"})

        {"POST", ["indexes", _, "search"]} ->
          Req.Test.json(conn, %{"hits" => hits, "page" => 1, "hitsPerPage" => 20, "totalHits" => length(hits)})

        other ->
          raise "unstubbed Meilisearch call: #{inspect(other)}"
      end
    end
  end
end
```

Four rules keep it honest:

1. **Raise on a route you did not stub, never answer 200.** A catch-all that returns success hides every call your code makes that you did not expect, and the test passes for the wrong reason. Add a route for settings, multi-search or reindex when your own code calls them; that is your call to make.
2. **Use a `.test` host.** RFC 6761 reserves it, so a request that leaks past the stub cannot reach a real server.
3. **Keep the API key out of test config**, so a leaked request cannot carry one.
4. **Do not let every task say `succeeded`.** A stub that always succeeds cannot show how your code behaves when a task fails. Register a second stub that answers differently in the tests where that matters to you; the error path tests below use one that answers 500.

Each test sends itself a `{:meili, method, path, body}` message for every request, so it can assert what the code did. Assert on the method and the start of the path (`"/indexes/" <> _`), never on the index name: the name is derived from the schema and the `index_prefix`, and it is not a promise.

## Inline sync

An inline sync waits for the backend task to finish, so the stub answers `GET /tasks/:uid` with a succeeded task. This test module uses the `MyApp.DataCase` that `mix phx.gen` writes (the Ecto sandbox):

```elixir
defmodule MyApp.SearchTest do
  use MyApp.DataCase, async: true

  alias MyApp.Blog.Post
  alias MyApp.{Content, Repo}

  setup do
    Req.Test.stub(MyApp.Meili, MyApp.MeiliStub.stub())
    post = Repo.insert!(%Post{title: "Hello search", body: "First post", status: "draft"})
    %{post: post}
  end

  test "inline upsert sends the document and saves the row", %{post: post} do
    assert {:ok, published} = Content.publish_post(post, %{status: "published"})

    assert_received {:meili, "POST", "/indexes/" <> _, _}
    assert Repo.get!(Post, published.id).status == "published"
  end

  test "hydrated search returns the records the backend names", %{post: post} do
    Req.Test.stub(MyApp.Meili, MyApp.MeiliStub.stub(hits: [%{"id" => post.id}]))

    assert {:ok, result} = Content.search_posts("hello")

    assert [%Post{title: "Hello search"}] = result.records
    assert result.missing_ids == []
  end

  test "inline delete removes the document", %{post: post} do
    assert {:ok, _} = Scrypath.delete_record(Post, post, sync_mode: :inline)

    assert_received {:meili, "POST", "/indexes/" <> _, _}
  end

  test "error path: a failing backend returns an error and the row stays saved", %{post: post} do
    Req.Test.stub(MyApp.Meili, fn conn -> Plug.Conn.send_resp(conn, 500, "boom") end)

    assert {:error, _} = Content.publish_post(post, %{status: "published"})
    assert Repo.get!(Post, post.id).status == "published"
  end
end
```

- The search test returns hits from the stub and the records come from your Repo: Scrypath loads each hit's row through the repo, so a hit for a row that does not exist shows up in `missing_ids` instead.
- The error test shows what `publish_post/2` already warns about: the row is written before the sync runs, so a failed sync leaves the saved row and returns `{:error, _}`. Assert `{:error, _}` and nothing about the reason's shape.

## Oban sync

With `sync_mode: :oban` a write enqueues a job and returns; a worker sends the document later. The config above sets Oban to `testing: :manual`, so the job is stored and nothing runs it. A test then does two things: it asserts the job is there, and it runs the worker itself with `perform_job/2`, which is the same call Oban makes with the job's arguments after a JSON round trip.

```elixir
defmodule MyApp.ObanSearchTest do
  use MyApp.DataCase, async: true
  use Oban.Testing, repo: MyApp.Repo

  alias MyApp.Blog.Post
  alias MyApp.Repo

  @oban_opts [sync_mode: :oban, oban_queue: :search]

  setup do
    Req.Test.stub(MyApp.Meili, MyApp.MeiliStub.stub())
    post = Repo.insert!(%Post{title: "Hello search", body: "First post", status: "published"})
    %{post: post}
  end

  test "oban upsert enqueues a job and sends nothing yet", %{post: post} do
    assert {:ok, _} = Scrypath.sync_record(Post, post, @oban_opts)

    assert_enqueued(
      worker: Scrypath.Oban.UpsertWorker,
      queue: :search,
      args: %{operation: "upsert", schema: Atom.to_string(Post), document_ids: [post.id]}
    )

    refute_received {:meili, _, _, _}
  end

  test "perform_job upsert sends the document", %{post: post} do
    assert {:ok, _} = Scrypath.sync_record(Post, post, @oban_opts)
    [job] = all_enqueued(worker: Scrypath.Oban.UpsertWorker)

    assert :ok = perform_job(Scrypath.Oban.UpsertWorker, job.args)
    assert_received {:meili, "POST", "/indexes/" <> _, _}
  end

  test "perform_job delete removes the document", %{post: post} do
    assert {:ok, _} = Scrypath.delete_record(Post, post, @oban_opts)
    [job] = all_enqueued(worker: Scrypath.Oban.DeleteWorker)

    assert :ok = perform_job(Scrypath.Oban.DeleteWorker, job.args)
    assert_received {:meili, "POST", "/indexes/" <> _, _}
  end

  test "oban error path: a failing backend makes the worker return an error", %{post: post} do
    assert {:ok, _} = Scrypath.sync_record(Post, post, @oban_opts)
    [job] = all_enqueued(worker: Scrypath.Oban.UpsertWorker)
    Req.Test.stub(MyApp.Meili, fn conn -> Plug.Conn.send_resp(conn, 500, "boom") end)

    assert {:error, _} = perform_job(Scrypath.Oban.UpsertWorker, job.args)
  end
end
```

- `assert_enqueued` is a subset match: the job carries more keys than the three shown (the backend, the index and more), and the match ignores them. Assert only `operation`, `schema` and `document_ids`; those three are the promise above.
- `perform_job/2` takes the args as the job stored them, so pass `job.args` from `all_enqueued/1` and do not write the map by hand. A worker called with atom keys by hand skips the JSON round trip that a real job goes through.
- Why `testing: :manual` and not `:inline`: `:manual` leaves the job in the table, so the test sees exactly what your code enqueued and decides when the worker runs. Oban's `:inline` mode runs the job at insert time and skips the uniqueness check Scrypath relies on, so this guide does not cover it. The same goes for `Oban.drain_queue/1`.
- The worker reads its URL and its `req_options` from `config :scrypath, :defaults`, not from the job, so the stub in `config/test.exs` reaches it.
- `oban_queue:` is required in Oban mode and has no default name. The queue name in the test above is only a label on the stored job; see [Sync Modes and Visibility](sync-modes-and-visibility.md) for the production config.

## Processes and async

The Ecto sandbox and the `Req.Test` stub both belong to the test process. That is why the tests above can run with `async: true`: each test registers its own stub under the same name and sees only its own requests.

- A `Task` started from the test process works, because both the sandbox and `Req.Test` follow the process that started it. A process started some other way, such as a `GenServer` that calls Scrypath, needs `Req.Test.allow(MyApp.Meili, self(), pid)` and `Ecto.Adapters.SQL.Sandbox.allow(MyApp.Repo, self(), pid)`.
- Register the stub in `setup`, never in `setup_all` or in seeds: a stub registered there belongs to a different process than the test.
- Do not call `Application.put_env` for `:scrypath` per test. That setting is global and breaks `async: true`; give the call the option instead, for example `Scrypath.sync_record(Post, post, sync_mode: :inline)`.
- The golden path passes `sync_mode:` at each call site, so the test config cannot flip every call to another mode. Every test that writes through your context needs the stub registered.

## One live smoke test

A stub proves your code, not the wire. A real server rejects what a stub accepts: a key without the right action gets an HTTP 403, and an index keyed on another field rejects a write with `index_primary_key_already_exists`. Every stubbed test above passes in both cases. So keep one test that talks to a real server, tagged so it stays out of the default run:

```elixir
defmodule MyApp.SearchLiveTest do
  use MyApp.DataCase, async: false

  alias MyApp.Blog.Post
  alias MyApp.{Content, Repo}

  @moduletag :integration

  test "a synced post is found by a real Meilisearch" do
    live = [
      meilisearch_url: System.fetch_env!("SCRYPATH_MEILISEARCH_URL"),
      meilisearch_api_key: System.fetch_env!("SCRYPATH_MEILISEARCH_API_KEY"),
      req_options: [],
      index_prefix: "smoke#{System.unique_integer([:positive])}_"
    ]

    post = Repo.insert!(%Post{title: "Hello search", body: "First post", status: "published"})

    assert {:ok, _} = Scrypath.apply_settings(Post, live)
    assert {:ok, _} = Scrypath.sync_record(Post, post, [sync_mode: :inline] ++ live)
    assert {:ok, result} = Content.search_posts("hello", live)
    assert [%Post{title: "Hello search"}] = result.records
  end
end
```

Run it with `mix test --include integration` against a throwaway server, set up as in the [Golden path](golden-path.md), with a scoped key. The `req_options: []` and the server settings in the call replace the stub settings from `config/test.exs` for this one test. This test is the only one in this guide that needs a network, and the offline run of this guide leaves it out.

## Limits and where to ask

### Not covered

- `meilisearch_client:`, custom `backend:` modules and `Scrypath.Backend`: the behaviour is not a stable extension API.
- `testing: :inline` and `Oban.drain_queue/1`.
- The full args map of a job, the index name, `document_count` and the fields of an operation result.
- Relevance, filters and ranking: a stub cannot show them; only a real server does.
- Every other `req_options` entry than `plug:` and `retry:`.

If you need a supported test seam beyond this, say so through [Outside adopter intake](outside-adopter-intake.md). That page collects what adopters need and promises nothing.
