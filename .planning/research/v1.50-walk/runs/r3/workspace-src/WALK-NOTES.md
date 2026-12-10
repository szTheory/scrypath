# WALK-NOTES

## T1
Read: scrypath 0.4.2 readme + golden-path guide. Added dep, `use Scrypath` on Post (filterable status, sortable inserted_at, searchable title/body), config in runtime.exs from env, ran `Scrypath.apply_settings(WalkApp.Blog.Post)` (server index scrypath_post now has filterableAttributes/sortableAttributes). Verified insert+sync+filtered/sorted search+delete by hand. Local dev DB had to be created with `mix ecto.setup`. Blocked: nothing.

## T2
Read: Meilisearch API-key docs, scrypath golden path (lists needed actions: search, documents.add, documents.delete, indexes.create, indexes.get, settings.update, settings.get, tasks.get). Config already reads MEILISEARCH_URL / MEILISEARCH_API_KEY in config/runtime.exs (no key in config). Probed the given key: GET /keys, /stats, /version, POST /dumps are all rejected (invalid_api_key) while index, settings and tasks calls work, so it is not the master key and not a wildcard key. I cannot list its exact actions (GET /keys needs the master key) and cannot create a narrower key without the master key, so I used the given key as is. Saved in walk/api_key.txt.

## T3
Read: scrypath README/golden path (sync_record, delete_record, search sort/filter/page). Content now syncs inline after each successful write (sync failures are logged, repo result returned unchanged). search_posts/2 filters by status, sorts by inserted_at, and re-sorts the returned page in Elixir because the docs say Meilisearch sort applies only after relevance. Checked by hand: create/update/delete/search. Did not look up delete_record's exact docs page; it worked.

## T4
Read: scrypath "Sync modes and visibility" guide (Oban section: sync_mode, oban_queue, repo, queue must be listed in Oban config; Pruner note), Oban install knowledge (Oban.Migration, supervision). Added oban dep, oban_jobs migration, `config :walk_app, Oban` queues `scrypath_sync: 10` (+ Pruner 7 days), Oban in supervision tree, scrypath defaults sync_mode: :oban / oban_queue: :scrypath_sync. Content no longer passes sync_mode. Verified by hand: create -> not visible immediately, visible ~3s later; delete removes it. test.exs sets Oban testing: :manual.

## T5
Read: scrypath "Testing your app" guide (Req.Test stub via `req_options: [plug: ...]`, Oban testing: :manual, perform_job). Scrypath test defaults in config/test.exs (meili.test host, no key); production scrypath config in runtime.exs is now skipped in :test because runtime.exs would override test.exs. Added test/support/meili_stub.ex and test/walk_app/content_search_test.exs (7 tests: create/update/delete/search/error path); real Scrypath + Oban code runs, only HTTP is stubbed. `mix test`: 13 tests, 0 failures, no Meilisearch needed.

## T6
Read: Phoenix LiveView docs (handle_params, push_patch, ~p query params) from knowledge; scrypath golden path for page: [number, size] and result.page.total_hits/total_pages. Added WalkAppWeb.PostSearchLive at /posts (q, page in URL, published only, 5/page, prev/next patch links, total shown) and a LiveView test with stubbed Meilisearch. Verified against the real server with 7 posts (page 1: 5, page 2: 2, total 7). Added Oban Lifeline plugin after I killed the dev server mid-job and left jobs stuck in "executing". Removed my dev test posts afterwards.

## T7
Read: scrypath "Operator Mix tasks" and "Sync modes and visibility" guides. Ran walk-incident once, then mix scrypath.status / failed / reconcile, found failed task 32 (invalid document id "bad id!") and post 16 missing; fixed with `mix scrypath.reconcile --action backfill`. Details in RECOVERY.md. Did not read the "Drift recovery" guide page itself. Blocked: nothing.
