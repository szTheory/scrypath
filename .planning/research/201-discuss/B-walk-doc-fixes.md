# 201 discuss, B: the walk's documentation fixes (F-01, F-03, F-04, F-05)

Label: research note (recommendations, not a plan). Sources: v1.50-walk FINDINGS/HANDOFF-201 and both runs' findings and digests,
`guides/*.md`, `lib/`, the docs contract tests. Every code fact below was read in 0.4.1-era `main`.

## Verdict

All four are small: docs only, no behavior change, no new public API, no new dependency (FLOW-02 holds). No library defect hides
in them. Two facts change the wording the handoff assumed (see "Surprises"). One item needs a maintainer nod: F-03 declares
existing result fields supported. Each fix is pinned by a pure, no-network test in one new file
`test/release/walk_doc_fixes_contract_test.exs` (untagged, so the `core` lane runs it; same style as `guide_path_contract_test.exs`).

## Surprises that shape the wording

- `Scrypath.SearchResult` is `@moduledoc false` (`lib/scrypath/search_result.ex:2`), so the HexDocs page both walkers fetched does not
  exist, and `Scrypath.search/3` is specced `{:ok, term()}` with no result description (`lib/scrypath.ex:234-260`). The fix therefore
  goes in a guide plus the `search/3` doc, not in a SearchResult page. Un-hiding the module would add a semver-stable page: not small, not proposed.
- The `page` map drops nil keys (`search_result.ex:113-115`), so `result.page.total_pages` raises `KeyError` unless the call passed
  `page:`. Meilisearch returns `totalHits`/`totalPages` only for page-based paging, which `page: [number:, size:]` selects
  (`meilisearch/query.ex:26-27`); otherwise `estimatedTotalHits`/`offset`/`limit` (confirmed in the Meilisearch search API reference).
- `Scrypath.Config` (the page both walkers read for options) is "Internal runtime configuration helpers" (`config.ex:2-6`); the option
  table lives in `Scrypath.Options`, also hidden. Adopters have no option reference at all (candidate A1 below).

## F-01 (T4): the Oban config block and the queue name

| Field | Recommendation |
| --- | --- |
| Files | `guides/sync-modes-and-visibility.md` (new `### Configure the Oban path`, first thing under `## \`:oban\``, before "What you can see"); `lib/scrypath/oban.ex` moduledoc (3 lines + link); `guides/golden-path.md` line 200 (the "**Oban:**" bullet gets a link to the new heading). |
| Verified facts | `oban_queue` default is `nil` (`options.ex:108-112`); a nil queue raises `oban_queue is required when sync_mode is :oban` (`config.ex:126-129`, `options.ex:718-719`). The enqueue always uses the configured queue (`oban/enqueue.ex:193,230`), so the worker's `queue: :scrypath` (`upsert_worker.ex:5`) is never the live name: **there is no default queue name.** `oban:` defaults to `Oban` (`options.ex:103-107`). Oban mode needs a repo (sync guide, "Upgrading from 0.3.15"). A per-call `meilisearch_api_key:` that differs from the configured one raises, because jobs do not carry the key (`enqueue.ex:264-280`). No guide today shows Oban `queues:` (grep: none). |
| Pin | (1) eval the config fence with `Config.Reader.eval!`, `put_all_env`, then `Scrypath.Config.resolve!([])` and `ensure_oban_ready!/1` must not raise (I ran this path in the test env: it returns `oban: Oban`, `oban_queue: :scrypath_sync`). (2) The queue named there is a key of the Oban `queues:` fence. (3) The real error text is a substring of the guide (`assert_raise ArgumentError` with `resolve!` on `sync_mode: :oban` and no queue, then `guide =~ message`). (4) The two new link anchors are checked for free by `shipped_docs_contract_test.exs` (`link_failures`). |

Proposed text (sync guide):

> ### Configure the Oban path
>
> `:oban` needs `sync_mode`, `oban_queue` and a repo in your Scrypath config, and that queue listed in your Oban config:
>
> ```elixir
> # config/runtime.exs
> config :scrypath, :defaults,
>   backend: Scrypath.Meilisearch,
>   meilisearch_url: System.get_env("SCRYPATH_MEILISEARCH_URL") || "http://127.0.0.1:7700",
>   meilisearch_api_key: System.get_env("SCRYPATH_MEILISEARCH_API_KEY"),
>   repo: MyApp.Repo,
>   sync_mode: :oban,
>   oban_queue: :scrypath_sync
>
> # config/config.exs
> config :my_app, Oban,
>   repo: MyApp.Repo,
>   queues: [scrypath_sync: 10]
> ```
>
> - `oban_queue:` is required and has no default name. Without it a sync call raises `oban_queue is required when sync_mode is :oban`.
> - Oban only runs queues it lists, so the name must also appear under `queues:`. Otherwise jobs stay queued.
> - `oban:` names the running Oban instance. It defaults to `Oban`; add `oban: MyApp.Oban` only if you named yours differently.
> - Set the Meilisearch URL and key in config, not per call: jobs do not carry the key, and a different key on one call raises.

`Scrypath.Oban` moduledoc: "Under `sync_mode: :oban`, `oban_queue:` is required and has no default name; see
[Configure the Oban path](guides/sync-modes-and-visibility.md#configure-the-oban-path)." Golden-path bullet: add "see
[Configure the Oban path](sync-modes-and-visibility.md#configure-the-oban-path)".

Challenge: does the queue need a sentence about concurrency (`10`)? No; Oban's own docs own it. Does `repo:` in Scrypath config
duplicate the Oban `repo:`? They are different settings (record loading vs Oban's database); both lines stay.

## F-03 (T6): the search result shape

| Field | Recommendation |
| --- | --- |
| Files | `guides/golden-path.md` new `### What a search returns` after the search fence (replaces the one summary sentence; keep it prose and a table, no new elixir fence, because `guide_path_contract_test.exs` `search_fences/1` looks for fences containing `search_posts(` or `Scrypath.search(`); `lib/scrypath.ex` `search/3` `@doc` gains a 5-line `## Result` section linking to it; `guides/phoenix-liveview.md` "Keep UI State Local" pagination bullet gets one link. |
| Verified facts | `%Scrypath.SearchResult{query, hits, records, raw, missing_ids, page, facets}` (`search_result.ex:8-20`). `page` keys: `number`, `size`, `total_pages`, `total_hits`, `estimated_total_hits`, `offset`, `limit`; nil keys are removed (`:99-115`). Fake-backend fixture with `"page" "hitsPerPage" "totalHits"` gives `%{number: 2, size: 3, total_hits: 3}` (`search_test.exs:49-62,275`). The JSON example in `phoenix-controllers-and-json.md:48` echoes the request's page opts, not the backend totals, which is why no guide shows `total_hits`. |
| Pin | New test builds `SearchResult.new/4` from a finite-paging body and an offset body, then asserts every key of each resulting `page` map is named in backticks in the golden-path table, and every documented struct field exists in `%SearchResult{}`. A renamed or added key fails the docs. Only the key set is pinned, not the prose. |

Proposed text (golden path):

> ### What a search returns
>
> `Scrypath.search/3` returns `{:ok, %Scrypath.SearchResult{}}`. Use these fields:
>
> | Field | Holds |
> | --- | --- |
> | `records` | your Ecto structs, in hit order |
> | `hits` | the raw documents Meilisearch returned |
> | `missing_ids` | ids that matched but whose rows could not be loaded (stale or deleted) |
> | `page` | paging numbers, see below |
>
> Pass `page: [number: 1, size: 20]` and `page` holds `number`, `size`, `total_hits` and `total_pages`. Without `page:` Meilisearch
> returns `estimated_total_hits`, `offset` and `limit` instead, and the exact totals are absent from the map, so read them with
> `Map.get(result.page, :total_pages)` or always pass `page:`. Facet results are in `facets`; see
> [Faceted search with Phoenix LiveView](faceted-search-with-phoenix-liveview.md).

Maintainer nod: this declares `records`, `hits`, `missing_ids` and `page` supported (the golden path already uses them unqualified).
`raw` and `query` stay undocumented on purpose. Recommend yes; it is documentation of existing behavior, not new API.

## F-04 (T3): `sort:` only breaks ties after relevance

| Field | Recommendation |
| --- | --- |
| Files | `guides/relevance-tuning.md` new `## Sort order and relevance` right after "Ranking rules safety rail" (the how); `guides/golden-path.md` one sentence under the search fence (the claim, where "newest first" is promised); the three-line mention in `phoenix-walkthrough.md`/`getting-started.md` is not needed (they link to golden path). |
| Verified facts | Default order is `words, typo, proximity, attribute, sort, exactness` (`options/settings.ex:29`, `relevance-tuning.md:25`); `sort` is fifth. Meilisearch sorting docs: "`sort` is in fifth place. This means it acts as a tie-breaker rule"; placing it higher "will emphasize exhaustive sorting over relevant sorting" (their example puts it second). The walkers' fix, `[:sort, :words, ...]`, passes the safety rail (all six present, order free). Hot apply cannot change ranking rules (`relevance-tuning.md:106`). The golden path's own live test seeds identical text on purpose "so relevance ties and only the sort decides" (`guide_path_live_test.exs`, seeds comment), so the guide's "newest first" example works only because of ties. |
| Pin | Fence test: extract the one fence containing `ranking_rules:`, `Code.string_to_quoted!` it, pull the list, assert it starts with `:sort` and `Scrypath.Options.validate_settings(%{ranking_rules: list})` prints nothing on stderr (`capture_io(:stderr)`, as `options_test.exs:349-368` does) and `Enum.sort(list)` equals the six defaults. Needle: golden-path contains the link `relevance-tuning.md#sort-order-and-relevance` (anchor checked by `shipped_docs_contract_test`). |

Proposed text (relevance tuning):

> ## Sort order and relevance
>
> `sort:` on a search does not override relevance. With the default ranking rules, Meilisearch first ranks hits by how well they
> match, and `:sort` is fifth of six, so it only orders hits that match equally well. A weaker match can appear above a newer post.
>
> For a strict order, put `:sort` first in `ranking_rules` (keep all six rules; only the order changes):
>
> ```elixir
> use Scrypath,
>   fields: [:title, :body, :status, :inserted_at],
>   sortable: [:inserted_at],
>   settings: %{ranking_rules: [:sort, :words, :typo, :proximity, :attribute, :exactness]}
> ```
>
> Relevance then only breaks ties between hits with the same sort value. To keep "matches all the words" first, put `:sort` right
> after `:words`. A ranking rules change is relevance contract work: apply it with `Scrypath.apply_settings/2` or a managed
> reindex, not hot apply, and check a few real queries first.

Golden path: "`sort:` orders hits only after relevance; with the default ranking rules a better match can outrank a newer post.
For a strict newest-first order, see [Sort order and relevance](relevance-tuning.md#sort-order-and-relevance)."

Challenge: a live (Meilisearch) test proving the claim was considered and rejected; it checks vendor behavior, costs an integration
lane, and the vendor docs state it. The ordering claim rests on the cited Meilisearch page, not on a Scrypath test.

## F-05 (T7): where the operator tasks read the Meilisearch key

| Field | Recommendation |
| --- | --- |
| File | `guides/operator-mix-tasks.md`, "Shared Runtime Options", after the option list (the list also lacks `--meilisearch-api-key`, which the tasks accept). |
| Verified facts | Tasks call `OperatorTask.runtime_opts/1` then `Scrypath.Config.resolve!/1`, which merges `Application.get_env(:scrypath, :defaults)`, per-repo config, then flags (`config.ex:35-39`; `mix/tasks/scrypath.retry.ex:27`, `scrypath.reconcile.ex:46-49,100`). `--meilisearch-api-key` is a parsed switch (`operator_task.ex:34`). Nothing in `lib/` reads an environment variable (`grep System.get_env lib`: none), so the env var only matters through `runtime.exs`. Tasks call `app.start`, which loads `runtime.exs`. Reconcile's backfill action also gets the resolved key (`operator_task.ex:79-86`), unlike `Scrypath.backfill/2` called from code (golden path line 143). |
| Pin | Test: put `meilisearch_api_key: "from-config"` in `:scrypath, :defaults`, assert `resolve!(OperatorTask.runtime_opts([]) ++ [backend: ...])` returns it, and that `runtime_opts(meilisearch_api_key: "flag")` wins (`async: false`, restore env). Needles: guide contains `config :scrypath, :defaults`, `--meilisearch-api-key` and `process list`. |

Proposed text:

> The tasks read the Meilisearch URL and API key from `config :scrypath, :defaults`, the same config your app uses (see
> [Application config](golden-path.md#application-config)). They start your application, so `config/runtime.exs` runs; if it reads
> `SCRYPATH_MEILISEARCH_API_KEY`, export that variable in the shell that runs the task. `--meilisearch-url` and `--meilisearch-api-key`
> override the config for one run. Prefer config for the key: a flag lands in your shell history and the process list.

## Not small / defects to report

- None of F-01, F-03, F-04, F-05 hides a library defect. F-02 stays with the testing guide (other notes).
- Optional, maintainer's call, not needed for the fixes: the missing-queue error could name the config key and the `queues:` need
  (message-only change in `config.ex:129` and `options.ex:719`; the docs pin quotes the current text, so a change updates the guide).
- Risk if shipped without a lib change: none; the guide quotes the error verbatim and the test keeps it in step.

## Adjacent candidates (ranked; do not expand scope except A2, A3)

| Rank | Gap | Cost | Where |
| --- | --- | --- | --- |
| A1 | No option reference: `Scrypath.Config`/`Scrypath.Options` are internal, so `oban_queue`, `meilisearch_api_key`, `req_options`, `inline_timeout` etc. are findable only in guide prose. Both walkers opened `Scrypath.Config.html` first (F-r2-01). | A table guide; not small, candidate for a later milestone | new page |
| A2 | `Scrypath.Config` moduledoc says "Internal" and stops: add one line "Setting up Oban? See Configure the Oban path." | one line, page already edited area | `lib/scrypath/config.ex:2-6` |
| A3 | Sync guide "drain the `:scrypath` queue" (0.3.15 note) implies a default queue name that does not exist; reword to "the queue you set as `oban_queue:`". | one line, same file as F-01 | `sync-modes-and-visibility.md` |
| A4 | `Scrypath.search/3` spec returns `term()`; an exported `@type` or spec would help, but `SearchResult` is hidden. | public-surface decision | skip |
| A5 | Relevance guide says "six defaults"; current Meilisearch docs also name `attributeRank` and `wordPosition` splits. Not verified against the pinned v1.15 server; check before editing. | investigate | `relevance-tuning.md:23-25` |

## Risks and confidence

- Wording drift is the main risk; the new test file ties the key sets, the config fence and the error text to code. It does not prove
  the prose is clear; the walk rerun (success criterion 5) is the only reader-side check, with the same-model limits recorded.
- Forbidden-phrase and link tests apply to the new text (no "quickly", "real-time", "playbook"; anchors must exist). The new text avoids them.
- All four changes ship only at release point 2 (HexDocs), so the lib doc edits (`oban.ex`, `scrypath.ex`, `config.ex`) share that release; none changes behavior.
- Confidence: high on F-01, F-03, F-05 facts (read in code, one run of the config path); high on F-04 (vendor doc fetched); medium on
  exact placement of the golden-path sentence; the `use Scrypath` `settings:` fence is expected to pass `validate_settings` but the
  fence test is not yet written or run.
