# 199-A: the documented path and the settings step (PATH-02)

2026-11-30. Researched on `gsd/phase-199-documented-path-works` against a keyed Meilisearch 1.15.2.

## 1. Recommendation

**Add one public call, `Scrypath.apply_settings(schema, opts \\ [])`, that creates the index, applies settings and
waits. The golden path owns the only full copy of the code and calls it from a small app-owned `MyApp.SearchSetup`
module that works in IEx, seeds and a release. Needs the maintainer's yes (FLOW-02). Without it, ship the same
module with the four existing calls (section 2, A-02).** Confidence 0.85 on the guide changes, 0.75 on the new
function. What would change it: a refusal (use A-02); managed reindex becoming safe on a fresh install and on
re-run, with app config, would still not make it a good routine settings step (it rebuilds and swaps).

Today the path is broken in more places than the prep notes list: no API key in the config, `publish_post/2` raises,
no settings step, `sortable:` never sent, fields not projected, page 2 asked of a fresh install, and two sibling
guides that do not compile.

## 2. Decisions

A-01 **Ideal settings step (new API, ask first).** `Scrypath.apply_settings(schema_module, opts \\ [])`:
- Resolves config like sync and search (`Config.resolve!/1`: app `:scrypath, :defaults`, per-call options win).
  Live index only. No new options.
- `GET /indexes/{uid}`; on 404 create it with the schema's `document_id` as primary key and wait. Do not "create and
  ignore `index_already_exists`": that leaves a failed task on every deploy.
- Send the same resolved settings reindex sends (including B's `sortable:`), then wait for that task.
- If neither caller nor app set `inline_timeout`, wait up to 60_000 ms (the 5_000 ms default is sized for one write).
- `{:ok, %{index: name, settings: map, task: %{uid: id, status: :succeeded}}}`; errors pass through:
  `{:task_failed, task}`, `{:timeout, task}`, `{:http_error, status, body}`, `{:transport_error, e}`.
- Safe to re-run. Needs no repo, so it runs in a release. Does not re-sync documents. No Mix task in this phase.
- `Scrypath.Meilisearch.apply_settings/3` stays unchanged (low level, returns an enqueued task).

A-02 **No-new-API fallback** (works today; ran). Same guide text; module body:

```elixir
defmodule MyApp.SearchSetup do
  def apply! do
    Application.load(:my_app)
    {:ok, _} = Application.ensure_all_started(:scrypath)

    config = Scrypath.Config.resolve!(inline_timeout: 60_000)
    index = Scrypath.Meilisearch.index_name(MyApp.Blog.Post, config)
    {:ok, %{task: task}} = Scrypath.Meilisearch.apply_settings(MyApp.Blog.Post, index, config)
    {:ok, _} = Scrypath.Meilisearch.Tasks.wait_for_task(task, config)
    :ok
  end
end
```

Say plainly what this costs: no code changes, but `index_name/2` is hidden, `Tasks` is `@moduledoc false`,
`apply_settings/3` has no doc and `Config` calls itself internal. Publishing it makes those four supported in
practice, so pin them in the guide test and tell the maintainer. It also creates a missing index without a primary
key (fine for the guide's schema, not for one with a second `*_id` field).

With A-01 the last four lines become `{:ok, _} = Scrypath.apply_settings(MyApp.Blog.Post)`.

A-03 **Config fence** (golden path and README, byte-identical): add one line,
`meilisearch_api_key: System.get_env("SCRYPATH_MEILISEARCH_API_KEY"),`. `nil` is accepted for a keyless server.
Prose after it: "A server with a master key rejects requests without a key. Use a scoped API key, not the master
key, with these actions: `search`, `documents.add`, `documents.delete`, `indexes.create`, `settings.update`,
`settings.get`, `tasks.get`." (Add `indexes.get` with A-01.) Optionally add a keyed `docker run` line beside the
compose instructions, since `examples/` is not in the Hex package (not run here).

A-04 **Schema fence** (identical in golden path, README, getting-started, walkthrough):

```elixir
  use Scrypath,
    fields: [:title, :body, :status, :inserted_at],
    filterable: [:status],
    sortable: [:inserted_at],
    settings: %{searchable_attributes: ["title", "body"]}
```

Keep `field :status, :string` everywhere (drop `Ecto.Enum` in the two siblings). No `sortable_attributes` in
`settings:` (B sends `sortable:`). Prose: "`fields:` is what Scrypath sends to Meilisearch, so every filterable or
sortable attribute must be listed there too. `searchable_attributes` limits what the search text matches; without it
a search for `published` or a year matches status and timestamps. Order sets ranking priority. If you define
`search_document/1`, `fields:` is not used: return those keys from it."

A-05 **Context fence** (identical in golden path, getting-started, walkthrough, and `phoenix-contexts.md`): keep
`publish_post(post, attrs)`; define the helper inside the context so no `Post.changeset/2` is needed:

```elixir
  defp update_post(post, attrs) do
    post
    |> Ecto.Changeset.cast(attrs, [:title, :body, :status])
    |> Repo.update()
  end
```

A-06 **Golden path order**: Dependencies, Meilisearch, config, schema (state the assumed `posts` table: title, body,
status, timestamps), context, **Apply index settings**, **Publish a post and search**, what is next. Merge today's
two search blocks into one, so there is one `Scrypath.search` path to test.

Microcopy, heading `## Apply index settings`:
> Meilisearch rejects a filter or sort on an attribute until the index settings list it. Syncing a record sends the
> document only; it does not change settings. Run this step before your first search, and again after you change
> `filterable:`, `sortable:`, `faceting:` or `settings:`.
> (module fence)
> In development, run `MyApp.SearchSetup.apply!()` in `iex -S mix`, or call it from `priv/repo/seeds.exs`. It
> returns `:ok` after Meilisearch finishes the settings task, and running it again is safe. In a release, run it
> after migrations and before the new code takes traffic: `bin/my_app eval "MyApp.SearchSetup.apply!()"`. Keep the
> Scrypath config in `config/runtime.exs` so the release can read it.
> If you add a name to `fields:`, documents already in the index do not have it. Sync those records again, for
> example with `Scrypath.backfill/2` (pass `backend:`, `repo:`, `batch_size:`, the URL and the key: backfill does
> not read the app config).

Heading `## Publish a post and search`:

```elixir
alias MyApp.{Content, Repo}
alias MyApp.Blog.Post

:ok = MyApp.SearchSetup.apply!()

post = Repo.insert!(%Post{title: "Hello search", body: "First post", status: "draft"})
{:ok, _post} = Content.publish_post(post, %{status: "published"})

{:ok, result} =
  Content.search_posts("hello",
    filter: [status: "published"],
    sort: [desc: :inserted_at],
    page: [number: 1, size: 20]
  )

result.records
result.hits
result.missing_ids
result.page
```

> `result.records` holds the post you published. If the search fails or is empty:

| You see | Cause and fix |
|---|---|
| `invalid_search_filter` or `invalid_search_sort` | Settings are not applied to this index. Run the settings step with the same URL and `index_prefix` as the search. |
| A filter returns no hits | The attribute is missing from `fields:`, or the record was synced before you added it. Add it and sync again. |
| Sorting has no effect, no error | The sorted attribute is missing from the documents. Same fix. |
| `401` or `403` | The API key is missing, wrong or lacks an action listed above. |

A-07 **Sibling web examples.** Walkthrough and getting-started controller: add `sort: [desc: :inserted_at]`.
LiveView: `handle_params(params, _uri, socket)` with `query = Map.get(params, "q", "")`, and replace
`preload: [:author]` (no such association; it raises) with the same filter and sort.

A-08 **Single source.** The golden path owns config, settings step and search. The siblings repeat only the schema
and context fences, byte-identical, and link to `golden-path.md#apply-index-settings` with: "Filtering and sorting
need index settings. [Apply index settings](golden-path.md#apply-index-settings) before the first search." In the
walkthrough make it a `###` subsection of section 2 (headings 1 to 4 are pinned). README: same schema and config,
plus that one sentence with the HexDocs link; no settings code (595 of 800 words, 32 of 60 fence lines today).

A-09 **Test contract (coherent with F-07).** Run the golden path live from its fences; for siblings assert fence
equality, the link, zero compile diagnostics and filterable/sortable within `fields`. That is cheaper than running
three copies and satisfies criterion 2; F-07's "run all three" should be trimmed to match. Plants: settings fence
removed (400 `invalid_search_filter`); `:status` removed from `fields` (zero hits, no error); `:inserted_at` removed
(**no error**, only order: insert the older row first so expected order differs from id order).

A-10 **No compile warning or runtime error** for filterable/sortable outside `fields` in 199. Eight declarations in
six files of this repo would trip it, including a false positive on hierarchy `lvlN` names, and a patch release
would break `--warnings-as-errors` builds. Guide sentence (A-04) and tests cover the documented path. Fix the one
real instance on that path: add `:inserted_at` to `fields` in the Phoenix example's `Post`. Revisit if the Phase 200
walk or an adopter hits it; then warn only without `search_document/1`, exempt `document_id`, `tenant_field` and
dotted names, and ship it with a changelog note.

## 3. Options weighed

| Settings step | New API | Fresh install | Re-run | Reads app config | Verdict |
|---|---|---|---|---|---|
| `Scrypath.apply_settings/2` | yes | by design (not built) | by design | yes | **recommend** |
| `apply_settings/3` plus task wait | no code | ran, works | ran, works | via `resolve!` | fallback |
| `Scrypath.reindex/2` | no | **fails** | **fails** | **no** | reject |
| `apply_settings/3` plus polling `index_contract_drift/2` | no, still needs hidden `index_name/2` | ran | ran | yes | reject: a failed task looks like a timeout |
| Apply settings automatically on sync | no | n/a | n/a | n/a | reject: hidden write, wider runtime key, task cost |
| Rely on the next inline sync to wait | no | n/a | n/a | n/a | reject: does not report a failed settings task |

Reindex also needs a repo and full rebuild, and writes made during it can be lost at the swap. Comparables: Laravel
Scout makes it an explicit command to run in deploys (closest to A-01); meilisearch-rails updates changed settings
when it first initializes an index (less to remember, but a hidden write); Searchkick applies mappings by reindex.

## 4. Evidence

Scripts are in the session scratchpad under `A/`, run with `MIX_ENV=test mix run --no-start`, SQLite repo, fences
read from the guides. Only an `index_prefix` was added unless said.

- RAN `asis.exs` (golden path as written): compile warning and `UndefinedFunctionError` on `Post.changeset/2`; sync
  and search 401 `missing_authorization_header`. With a key: sync completes, document is `{id, title, body}`; the
  filtered search gives 400 `invalid_search_filter`. `apply_settings(Post, index)` raises `KeyError :meilisearch_url`.
  With URL and key it succeeds, `sortableAttributes` is `[]`, the search gives 400 `invalid_search_sort`, and the
  filter alone returns 0 hits. `wait_for_task` with only URL and key raises `KeyError :inline_poll_interval`.
- RAN `fixed.exs` (fields added, sortable supplied through `settings:` to stand in for B): newest-first order
  correct, draft excluded, atom `status: :published` works, `page: [number: 2, size: 20]` returns `[]` with
  `total_hits: 2`. `inserted_at` is stored as `"2026-11-30T10:00:00"`. With `searchableAttributes ["*"]`, `published`
  matches published rows and `2026` matches all; restricted to title and body both give 0. `Config.resolve!/1`
  rejects `settings:`.
- RAN `reindex_fresh.exs`: `reindex/2` ignores app defaults; passing resolved config raises unknown options; with no
  live index the swap fails `index_not_found`, `__reindex` stays, and the retry fails `index_already_exists`. With a
  live index the first run works and the second fails `index_already_exists`.
- RAN `fixed.exs`: `id` plus `tenant_id` fields fail the first sync with
  `index_primary_key_multiple_candidates_found`, with or without a settings step; creating the index with a primary
  key first avoids it. `create_index/3` targets `__reindex` unless `target_index:` is passed.
- RAN `proposed.exs`: A-02 module and the polling variant both work on a missing and a populated index; A-04 schema
  and A-05 context compile and return `["hello new", "hello old"]`; drift dimensions all match. Without the step:
  400 and three drift mismatches. Sortable was again supplied through `settings:`.
- RAN `keys.exs`: only `ensure_all_started(:scrypath)` (starts req and finch, no repo) is enough to apply settings.
  Without `indexes.create`, a missing index fails the task `index_not_found`; the A-03 actions work.
- RAN `siblings.exs`: both sibling context fences fail to compile (`undefined function update_post/2`); `preload:
  [:author]` raises `ArgumentError`.
- RAN `planted.exs`: sort on an attribute absent from documents returns the same order for asc and desc, no error.
- RAN `meilisearch-concepts.md` declaration: `displayed:` is an unknown option, so it does not compile.
- CODE `lib/scrypath/meilisearch/settings.ex:15-35` (no sortable), `lib/scrypath/projection.ex:73-86`,
  `lib/scrypath/reindex.ex:25-76`, `lib/scrypath/backfill.ex:22` (no app defaults), `lib/scrypath.ex:472-475`
  (`reindex/2` has no doc), `lib/scrypath/meilisearch.ex:110-120`, `lib/scrypath/meilisearch/tasks.ex:2`.
- DOC https://laravel.com/docs/12.x/scout (`scout:sync-index-settings`, add to deployment)
- DOC https://github.com/meilisearch/meilisearch-rails/blob/main/lib/meilisearch-rails.rb (`update_settings_if_changed`)
- DOC https://github.com/ankane/searchkick (when to reindex)
- DOC https://www.meilisearch.com/docs/learn/relevancy/attribute_ranking_order (default `["*"]`, order matters)
- Not run: A-01 (does not exist), a real `mix release` eval, Postgres, `docker run`, backfill after a field change,
  the exact A-06 search fence as one block (its calls ran separately). The key was nil only by code reading.

## 5. Footguns for the planner

- `fields:` and `searchable_attributes` are two lists: a new text field must go in both. The guide says order matters.
- README schema and config fences must stay equal to the golden path's.
- Fence needles for the test must be unique; name the module `MyApp.SearchSetup` and keep one search fence.
- Docs contract pins: `field :status, :string`, `result.records/hits/missing_ids/page`, `publish_post(post, attrs)`,
  walkthrough headings, the golden path's CI paragraph.
- `eval` must not call `ensure_all_started(:my_app)`: it can start a second set of queue workers.
- Applying settings to a large populated index can pass 60 s; a timeout does not cancel the task.
- Order: apply settings before backfill for a new field that is also filtered.
- A stale `<prefix>_post__reindex` from a failed reindex blocks every later one.

## 6. Adversarial pass

- "Four existing calls work, so a new function is not earned." They work only through hidden and undocumented names,
  and an adopter must know the index name, the config resolver and a task waiter. That is the awkwardness to remove.
- "A root function widens a Meilisearch-first API." `reindex/2` already applies settings from the root.
- "`searchable_attributes` is first-hour noise." Without it the guide's own `status` projection changes what text
  matches (ran). One line.
- "Identical fences are rigid." The README parity marker is the existing escape; today's drift shipped broken code.
- "SQLite is not the adopter's database." The path's database work is one id query and `cast`; low risk, still stated.
- "No warning leaves silent zero hits for others." True; deferred with a trigger, not dismissed.

## 7. Needs the maintainer

One decision: **add `Scrypath.apply_settings/2` (recommended, small, additive, would ship in 0.3.22), or keep no new
API and let the guide teach the four calls in A-02.** Everything else here is documentation.

For area E (outside this area, all reproduced or read here): managed reindex fails on a fresh install and stays
stuck (E-08a matches); second reindex fails (E-02); `reindex`/`backfill` ignore app config, so
`drift-recovery.md`'s reindex example lacks a URL; multiple `*_id` fields break the first sync (E-07 removes A-02's
primary-key caveat); `meilisearch-concepts.md` does not compile; `multitenancy.md` filters `status` without
projecting it.

Coherence: if A-01 is approved, E-05's drift-table sentence and B-10's upgrade note should name
`Scrypath.apply_settings/2`. If not, they should point to the golden path section "Apply index settings", because
`apply_settings/3` alone needs hidden calls to name the index and wait.

## 8. Canonical refs

- `guides/golden-path.md`, `guides/getting-started.md`, `guides/phoenix-walkthrough.md`, `guides/phoenix-contexts.md`
- `README.md`, `test/support/release/snippet_parity.ex`, `test/scrypath/readme_contract_test.exs`
- `test/scrypath/docs_contract_test.exs`, `examples/phoenix_meilisearch/lib/scrypath_demo/blog/post.ex`
- `lib/scrypath.ex`, `lib/scrypath/config.ex`, `lib/scrypath/meilisearch.ex`, `lib/scrypath/meilisearch/settings.ex`,
  `lib/scrypath/meilisearch/tasks.ex`, `lib/scrypath/meilisearch/index_management.ex`, `lib/scrypath/reindex.ex`
- `.planning/research/199-discuss/F-proof-slicing-release.md`, `.planning/research/v1.50-prep/B-correctness.md`
