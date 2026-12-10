# Testing your app

This guide shows how to test an app that uses Scrypath with no network and no running Meilisearch: the stub, the config and the tests below run offline in an ordinary `mix test`. It builds on the code of the [Golden path](golden-path.md): the `MyApp.Blog.Post` schema and the `MyApp.Content` context are the ones written there, and this guide does not repeat them.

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

Put this module in `test/support/meili_stub.ex`. It is yours: Scrypath ships no test backend or fake. It answers the three kinds of request an inline sync and a search make, and it raises on anything else:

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

Three rules keep it honest:

1. **Raise on a route you did not stub, never answer 200.** A catch-all that returns success hides every call your code makes that you did not expect, and the test passes for the wrong reason. Add a route for settings, multi-search or reindex when your own code calls them; that is your call to make.
2. **Use a `.test` host.** RFC 6761 reserves it, so a request that leaks past the stub cannot reach a real server.
3. **Keep the API key out of test config**, so a leaked request cannot carry one.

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
