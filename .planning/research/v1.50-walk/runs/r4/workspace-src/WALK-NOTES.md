# WALK-NOTES

## T1
Read: scrypath 0.4.2 readme, golden-path, relevance-tuning (sort order section), Scrypath module page (hexdocs.pm/scrypath/0.4.2 redirects to scrypath.hexdocs.pm; WebFetch of the index only returned the title, so I used curl on individual pages).
Done: dep `== 0.4.2`; `use Scrypath` on Post (filterable status, sortable inserted_at, searchable title/body, ranking rule :sort first for strict newest-first); runtime.exs config; Content syncs inline and has search_posts; ran `Scrypath.apply_settings(WalkApp.Blog.Post)` against the server (index scrypath_post, filterable/sortable confirmed in the returned settings). Created dev DB with ecto.create/migrate. Verified status filter and order by hand.
Blockers: none.

## T2
Read: golden-path "Application config" (lists the actions a scoped key needs: search, documents.add, documents.delete, indexes.create, indexes.get, settings.update, settings.get, tasks.get).
Done: runtime.exs reads MEILISEARCH_URL / MEILISEARCH_API_KEY from env; no key in any config file. Saved the key in walk/api_key.txt as asked.
Probed the key: GET /keys, /stats, /version and DELETE index return invalid_api_key, so it is NOT the master key (master would list keys). It can write documents and settings.
Blocker: I cannot inspect its exact action list (no keys.get) nor mint a narrower key (POST /keys refused), and no other credential exists, so I could not verify "no wildcard" or narrow it further. The key is used as given.

## T3
Content (written in T1) syncs create/update (sync_record) and delete (delete_record) inline and has search_posts/2 (status:, order: :newest|:oldest, optional page:). Verified by hand: create, update (status change visible in filter), delete disappears, order both ways. Signatures unchanged. Blockers: none.

## T4
Read: sync-modes-and-visibility ("Configure the Oban path", "What an Oban job carries"), Oban install (oban_jobs migration, supervisor child).
Done: oban ~> 2.21 dep; migration (Oban.Migration.up version 14); Oban child in application.ex; config :walk_app, Oban queues [scrypath_sync: 10]; scrypath defaults sync_mode: :oban, oban_queue: :scrypath_sync in runtime.exs; Content no longer passes sync_mode. Verified by hand that create/update/delete reach search within ~1.5s and search_posts works. Blockers: none.

## T5
Read: scrypath "Testing your app" (Req.Test stub via req_options, Oban testing: :manual, perform_job).
Done: config/test.exs routes Scrypath HTTP to Req.Test stub (test/support/meili_stub.ex, raises on unknown routes); runtime.exs Scrypath block skipped in :test (otherwise it would overwrite the stub URL with nil). 7 tests in content_test.exs (create/update/delete jobs + worker performs through real Scrypath workers, search hydration, missing ids, backend 500). `mix test` passes with MEILISEARCH_* unset: 12 tests, 0 failures. Blockers: none.

## T6
Read: scrypath phoenix-liveview and request-edge-search guides (I used plain param parsing instead of QueryParams/Scrypath.Phoenix; page opts are passed straight to Content.search_posts).
Done: LiveView WalkAppWeb.PostLive.Index at /posts (q, page in URL; status "published" only; 5 per page; prev/next patch links; total from page.total_hits). Two LiveView tests with the Req stub; checked against the real server that page: [number: 2, size: 5] returns total_hits/total_pages. Blockers: none.

## T7
Read: operator-mix-tasks, drift-recovery, sync-modes ("What status and failed work read").
Done: ran walk-incident; mix scrypath.status/failed showed failed Meilisearch task 34 (invalid document id "bad id!"); reconcile recommended backfill; ran `mix scrypath.reconcile ... --action backfill`; post 15 now found by search. Details in RECOVERY.md. The failed task 34 itself remains in history (non-retryable). Blockers: none.
