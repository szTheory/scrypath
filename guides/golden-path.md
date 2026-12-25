# Golden path: first indexed document and first search

If you prefer the conceptual overview first, read [Getting Started](getting-started.md). This guide is a **linear checklist** from dependency install through a working `Scrypath.search/3` using **`sync_mode: :inline`** only. Queueing and manual sync are intentionally deferred to [Sync Modes and Visibility](sync-modes-and-visibility.md) (`guides/sync-modes-and-visibility.md`).

If you want the shared request-edge story for browser params, `Scrypath.QueryParams`, optional `Scrypath.Phoenix`, and context-owned runtime calls, read [Request-edge search](request-edge-search.md). This guide stays focused on the first indexed document and first search.

When you need **`Scrypath.search_many/2`**, federation weights, or **`:all`** expansion across several schemas, read next: [Multi-index search](multi-index-search.md).

## Goal

By the end of this path you will have Meilisearch running locally, minimal application configuration pointing Scrypath at it, a searchable Ecto schema, its index settings applied, and one context-owned function pair: **`Scrypath.sync_record/3`** after a successful repo write and **`Scrypath.search/3`** returning hydrated records. The first hour stays **inline** so success in your function means the backend finished the write—not that database and search are a single atomic transaction.

## Dependencies

Add Scrypath to your app’s `mix.exs`:

```elixir
def deps do
  [
    {:scrypath, "~> 0.4"}
  ]
end
```

Run `mix deps.get`. The minor-flexible range matches published **0.4.x** releases; bump the constraint when you intentionally adopt a new minor.

## Bring up Meilisearch

Scrypath publicly targets Meilisearch first. For a stack aligned with this repository’s CI and example app, use Docker Compose from **`examples/phoenix_meilisearch/`** (image **`getmeili/meilisearch:v1.15`**, default URL **`http://127.0.0.1:7700`**):

```bash
cd path/to/examples/phoenix_meilisearch
docker compose up -d
```

Set **`SCRYPATH_MEILISEARCH_URL`** to your Meilisearch base URL if it is not the default (for example `export SCRYPATH_MEILISEARCH_URL=http://127.0.0.1:7700`).

For a full Phoenix + Postgres smoke (fixtures, scripted test), follow [examples/phoenix_meilisearch/README.md](https://github.com/szTheory/scrypath/blob/main/examples/phoenix_meilisearch/README.md) (repository path `examples/phoenix_meilisearch/README.md`).

For where Meilisearch fits in production (networking, keys, backups vs rebuilding from Postgres), read [Meilisearch operations for Scrypath adopters](meilisearch-operations.md).

## Application config

Point Scrypath at Meilisearch in **`config/runtime.exs`** or **`config/dev.exs`** (pick the file your team uses for local secrets):

```elixir
import Config

if config_env() != :test do
  config :scrypath, :defaults,
    backend: Scrypath.Meilisearch,
    meilisearch_url: System.get_env("SCRYPATH_MEILISEARCH_URL") || "http://127.0.0.1:7700",
    meilisearch_api_key: System.get_env("SCRYPATH_MEILISEARCH_API_KEY"),
    repo: MyApp.Repo
end
```

Keep the guard in `config/runtime.exs`. Mix loads runtime settings after `config/test.exs`, so an unconditional block would replace the [offline test stub](testing-your-app.md#setup) with the live endpoint and credentials.

Scrypath reads these defaults from its own **`:scrypath`** application key, and any option you pass to a call overrides them (see [Getting Started](getting-started.md) for the shape: **backend module** + explicit **`sync_mode`** at call sites).

A Meilisearch server with a master key rejects requests that carry no key. Set `SCRYPATH_MEILISEARCH_API_KEY` to a scoped API key, not the master key, with these actions: `search`, `documents.add`, `documents.delete`, `indexes.create`, `indexes.get`, `settings.update`, `settings.get`, `tasks.get`. Without the variable the value is `nil`, which a server without a master key accepts. Use placeholders for URLs in docs you commit; never embed real API keys.

## Schema

Declare search metadata on the Ecto schema with **`use Scrypath`**. This path assumes a `posts` table with `title`, `body` and `status` string columns and the two `timestamps()` columns:

```elixir
defmodule MyApp.Blog.Post do
  use Ecto.Schema

  use Scrypath,
    fields: [:title, :body, :status, :inserted_at],
    filterable: [:status],
    sortable: [:inserted_at],
    settings: %{searchable_attributes: ["title", "body"]}

  schema "posts" do
    field :title, :string
    field :body, :string
    field :status, :string
    timestamps()
  end
end
```

`use Scrypath` is metadata-only; persistence and sync stay in your context.

**`fields:`** is what Scrypath sends to Meilisearch, so every filterable or sortable attribute must be listed there too. **`searchable_attributes`** limits what the search text matches, in ranking order; without it a search for `published` or a year also matches the status and the timestamps. If you define **`search_document/1`**, `fields:` does not build the document: return the filterable and sortable keys from that function.

In production you may still enforce allowed values with **`validate_inclusion/3`** or **`Ecto.Enum`** on changesets; this guide keeps **`field :status, :string`** in the schema so Meilisearch filters stay string-shaped (for example **`status = "published"`**) and match the example app.

## Context: inline sync and search

Own both repo writes and Scrypath calls from one context module:

```elixir
defmodule MyApp.Content do
  alias MyApp.Blog.Post
  alias MyApp.Repo

  def search_posts(query, opts \\ []) do
    Scrypath.search(Post, query,
      Keyword.merge([backend: Scrypath.Meilisearch, repo: Repo], opts)
    )
  end

  def publish_post(post, attrs) do
    with {:ok, post} <- update_post(post, attrs),
         {:ok, _sync} <-
           Scrypath.sync_record(Post, post,
             backend: Scrypath.Meilisearch,
             sync_mode: :inline
           ) do
      {:ok, post}
    end
  end

  defp update_post(post, attrs) do
    post
    |> Ecto.Changeset.cast(attrs, [:title, :body, :status])
    |> Repo.update()
  end
end
```

`sync_mode: :inline` means the call waits for terminal backend success before returning. It still does not make the database write and the search write atomic—operational honesty matters when you reason about failures.

## Apply index settings

Meilisearch rejects a filter or sort on an attribute until the index settings list it. Syncing a record sends the document only; it does not change settings. Run this step before your first search, and again after you change `filterable:`, `sortable:`, `faceting:` or `settings:`.

```elixir
{:ok, _} = Scrypath.apply_settings(MyApp.Blog.Post)
```

Run it in **`iex -S mix`**, or call it from `priv/repo/seeds.exs`. It creates the index when it does not exist, waits until Meilisearch has finished the settings task, and is safe to run again. `Scrypath.apply_settings/2` needs Scrypath 0.4.0 or later.

In a release, run it after migrations and before the new code takes traffic:

```bash
bin/my_app eval 'Application.ensure_all_started(:scrypath); {:ok, _} = Scrypath.apply_settings(MyApp.Blog.Post)'
```

`eval` starts no applications, so the command starts `:scrypath` itself. Do not start your whole application there: that would start your queue consumers a second time. Keep the Scrypath config in `config/runtime.exs` so the release can read it.

If you add a name to `fields:`, documents already in the index do not have it. Apply the settings, then sync those records again, for example with `Scrypath.backfill/2`. Backfill does not read the `config :scrypath, :defaults` above, so pass `backend:`, `repo:`, `batch_size:`, `meilisearch_url:` and `meilisearch_api_key:` to it.

## Publish a post and search

From **`iex -S mix`**, insert a draft and publish it through your context. `publish_post/2` saves the row and waits until Meilisearch has indexed it:

```elixir
alias MyApp.{Content, Repo}
alias MyApp.Blog.Post

post = Repo.insert!(%Post{title: "Hello search", body: "First post", status: "draft"})
{:ok, _post} = Content.publish_post(post, %{status: "published"})
```

Then search the published posts, newest first:

```elixir
{:ok, result} =
  MyApp.Content.search_posts("hello",
    filter: [status: "published"],
    sort: [desc: :inserted_at],
    page: [number: 1, size: 20]
  )

result.records
result.hits
result.missing_ids
result.page
```

`sort:` orders hits only after relevance. With the default ranking rules a better match can outrank a newer post; for a strict newest-first order, see [Sort order and relevance](relevance-tuning.md#sort-order-and-relevance).

### What a search returns

A successful `Scrypath.search/3` returns `{:ok, %Scrypath.SearchResult{}}`. Use these fields:

| Field | Holds |
| --- | --- |
| `records` | your Ecto structs, in hit order |
| `hits` | the raw documents Meilisearch returned |
| `missing_ids` | ids that matched but whose rows could not be loaded (stale or deleted) |
| `page` | paging numbers, see below |

With `page: [number: 1, size: 20]` the `page` map holds `number`, `size`, `total_hits` and `total_pages`. Without `page:` Meilisearch returns `estimated_total_hits`, `offset` and `limit` instead, and the exact totals are absent from the map, so `result.page.total_pages` raises a `KeyError`. Read the totals with `Map.get(result.page, :total_pages)`, or always pass `page:`. A key Meilisearch did not return is not in the map. Facet results are in `facets`; see [Faceted search with Phoenix LiveView](faceted-search-with-phoenix-liveview.md).

If the search fails or comes back empty:

| You see | Cause and fix |
| --- | --- |
| `invalid_search_filter` or `invalid_search_sort` | Settings are not applied to this index. Run the settings step with the same URL and `index_prefix` as the search. |
| A filter returns no hits | The attribute is missing from `fields:`, or the record was synced before you added it. Add it and sync the record again. |
| Sorting has no effect and no error | The sorted attribute is missing from the documents. Same fix. |
| `401` or `403` | The API key is missing, wrong, or lacks one of the actions listed above. |

Index-time relevance tuning lives in [Relevance tuning](relevance-tuning.md); request-time search options are specified in the [Per-query tuning pipeline](per-query-tuning-pipeline.md) guide.

For controllers, JSON APIs, and LiveView that call the same context boundary, continue with [Phoenix Walkthrough](phoenix-walkthrough.md).

## Integration smoke (Postgres + Meilisearch + Oban)

The golden path stays **inline** on purpose. To **run** the multi-container example (inline + **`:oban`** integration tests, same Meilisearch image pin as CI), use the runnable example—do not duplicate env tables here:

- **Runbook (from **`examples/phoenix_meilisearch/`** — commands, env vars, **`./scripts/smoke.sh`**):** [`examples/phoenix_meilisearch/README.md`](https://github.com/szTheory/scrypath/blob/main/examples/phoenix_meilisearch/README.md)
- **CI:** On **pull requests** and pushes to **`main`**, **GitHub Actions** runs advisory job **`phoenix-example`**, which starts **Postgres 16** (`postgres:16-alpine`) and **Meilisearch** (`getmeili/meilisearch:v1.15`) as workflow services, sets **`SCRYPATH_EXAMPLE_INTEGRATION=1`**, **`PGPORT=5433`**, and **`SCRYPATH_MEILISEARCH_URL=http://127.0.0.1:7700`**, then runs **`mix verify.phoenix_example`**. That root command is a maintainer task that runs from a source checkout and is not in the Hex package; it executes the same consumer-shaped **`mix deps.get && mix test`** path under `examples/phoenix_meilisearch`. For the complete capability matrix, see root [`CONTRIBUTING.md`](../CONTRIBUTING.md).

## Ecto without Phoenix (API-only)

You do not need `MyAppWeb` modules. The same context-owned pattern applies in an API-only app: call **`Scrypath.sync_record/3`** after **`Repo.insert` / `Repo.update`** succeeds, and expose **`Scrypath.search/3`** through functions you call from plugs or bounded contexts. Use `examples/phoenix_meilisearch/README.md` as the entry to the minimal consumer-shaped reference (the example is Phoenix, but the search boundary is still “context owns Scrypath”).

## What is next

- **Sync modes:** When you outgrow inline sync for throughput or durability, read [Sync Modes and Visibility](sync-modes-and-visibility.md) (`guides/sync-modes-and-visibility.md`) for **`:oban`** and **`:manual`**, operator lifecycle states, and recovery language. Production often uses **`:oban`**; the first hour above stays **inline** on purpose.
- **Oban:** If you choose **`:oban`**, add Oban as a dependency and follow its installation guides; Scrypath stays explicit about enqueue vs visibility—see the sync guide for the contract, and [Configure the Oban path](sync-modes-and-visibility.md#configure-the-oban-path) for the config you need.
- **Tests:** To test the code you wrote here with no network, inline and with Oban, read [Testing your app](testing-your-app.md).
