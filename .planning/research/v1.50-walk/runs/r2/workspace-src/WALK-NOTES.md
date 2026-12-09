# WALK-NOTES

## T1
Read: hexdocs.pm/scrypath/0.4.1 index, Scrypath, Scrypath.Schema, golden-path guide (fetched with curl; scrypath.hexdocs.pm redirect URL returned empty, hexdocs.pm/scrypath/0.4.1/<page>.html works).
Did: added scrypath 0.4.1 dep, `use Scrypath` on Post (fields title/body/status/inserted_at, filterable status, sortable inserted_at, searchable title/body), config :scrypath defaults in runtime.exs, ran Scrypath.apply_settings(WalkApp.Post) - server index scrypath_post now has filterable/sortable/searchable settings. Compiles with --warnings-as-errors.
Blocked: nothing.

## T2
Read: golden-path guide (key action list), Meilisearch key docs.
Did: config/runtime.exs already reads MEILISEARCH_URL / MEILISEARCH_API_KEY (no key in config files). Probed the key over HTTP: GET /keys and /stats and /version are 403/invalid, so it is neither master nor wildcard; tasks and indexes work, and apply_settings succeeded. I cannot read the key's action list directly (needs keys.get / master key), so "only permissions the app needs" is inferred, not verified. Key saved to walk/api_key.txt as asked.
Blocked: cannot create a narrower key without the master key, which I don't have.

## T3
Read: Scrypath moduledoc (sync_record, delete_record, search), sync-modes guide, relevance-tuning guide.
Did: Content create/update/delete sync inline via Scrypath.sync_record/delete_record (sync mode from app env :search_sync_mode, default :inline); search_posts/2 with status: and order:. Found that Meilisearch ranks relevance before sort, so "newest" was wrong when title matched vs body only; fixed by ranking_rules: [:sort, ...] in the schema settings and re-running apply_settings (needed on any new server: `Scrypath.apply_settings(WalkApp.Blog.Post)`). Verified create/update/delete/filter/order by script. Dev DB did not exist; ran mix ecto.create/migrate.
Blocked: nothing. Note: sync errors are logged, not returned, so a Meilisearch outage doesn't fail a DB write.

## T4
Read: sync-modes-and-visibility guide (Oban section), Scrypath.Oban, Scrypath.Config, operator-mix-tasks (oban:/oban_queue options), Oban installation guide.
Did: added oban ~> 2.23, migration (Oban.Migration.up version 14), config :walk_app, Oban with queue search_sync: 5 and 7-day Pruner (so failed jobs stay inspectable), Oban in the supervision tree, Scrypath defaults sync_mode: :oban, oban: Oban, oban_queue: :search_sync. Content now defaults to :oban. Verified create/update/delete become visible within ~2.5s by script.
Blocked: nothing. Docs don't state the default queue name, so I set oban_queue explicitly.

## T5
Read: Oban testing (Oban.Testing / drain_queue), Scrypath docs already read. 
Did: test config Oban testing: :manual, queues/plugins off. test/support/meili_stub.ex is a small local HTTP server (Bandit) that speaks enough Meilisearch REST (task ack, task status, search hits) and records requests; Scrypath's real Meilisearch backend and Oban worker run against it. 6 tests in content_test.exs: CRUD, enqueue+document sent, update, delete, search filter/sort/hydration order, oldest. `mix test` passes with no Meilisearch env/server (11 tests, 0 failures). Nothing skipped.
Blocked: nothing. Hit order in the search test comes from the stub's canned hits; ordering by Meilisearch itself is only verified manually against the real server (T3).
Fixed flaky assertions (ids printed as charlists) after the first commit; 8 consecutive green runs.

## T6
Read: Scrypath request-edge-search and phoenix-liveview guides, Phoenix LiveView docs. Docs don't describe the shape of result.page; I printed it from a real call: %{size, number, total_hits, total_pages}.
Did: PostSearchLive at /posts (handle_params reads q/page, published only, 5 per page, total shown, prev/next patch links, search form). Checked by curl against real Meilisearch with 7 posts (page 1 = 5, page 2 = 2, links right) and a LiveView test with the stub (12 tests green). I did not use Scrypath.QueryParams (it would not know "page" semantic here without more reading); parsing is hand-written.
Blocked: nothing. Removed my test posts from the dev DB afterwards.

## T7
Read: operator-mix-tasks guide, sync-modes guide (backend task history, recovery posture), drift-recovery guide listing.
Did: ran walk-incident, mix scrypath.failed (task 41, invalid document id "bad id!"), scrypath.reconcile (recommended backfill), ran backfill action; post 19 now returned by search. Details in RECOVERY.md.
Blocked: nothing. The failed task was not the same thing as the missing post; I did not verify how the incident created either, only their symptoms.
