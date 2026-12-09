All seven tasks are committed and tagged `walk-t1` to `walk-t7`. Five are done, T5 is partly done, and T7 is done with one question I couldn't answer. Search was checked against the live Meilisearch server for T1 to T4 and T6, and `mix test` passes (12 tests).

| Task | Status | Notes |
|---|---|---|
| T1 | Done | `scrypath` is pinned to `== 0.4.1` and the posts schema is set up for search on title and body, status filtering and newest-first sorting. I applied the settings to the server and read them back: status is filterable and `inserted_at` is sortable. The dev database didn't exist, so I created and migrated it. |
| T2 | Done | The app reads `MEILISEARCH_URL` and `MEILISEARCH_API_KEY` in `config/runtime.exs`. The given key is not the master key: it gets 403 on `/keys`, `/stats` and `/version`, so it has no wildcard. I couldn't create a narrower key, so I used it as is. It is saved in `walk/api_key.txt`, which is committed to git as you asked. |
| T3 | Done | `create_post`, `update_post` and `delete_post` now sync to search, and `search_posts(text, status:, order:)` works. Meilisearch's default ranking only uses `sort` as a tie-breaker, so newest/oldest wasn't strict at first. I declared `:sort` first in the ranking rules and re-applied the settings. |
| T4 | Done | Oban is added, with the `oban_jobs` migration, the `scrypath` queue and the supervisor entry. Create returns in about 60 ms, and create, update and delete show up in search within a second. The docs don't name the config options for the Oban instance and queue. I used `oban:` and `oban_queue: :scrypath`; the option name came from a runtime error message and the queue name from a docs upgrade note. |
| T5 | Partly done | Five tests pass with no Meilisearch running, none skipped. Create, update and delete go through the library's real Oban path, and search is only tested for the error case. DOCS INSUFFICIENT is recorded in `WALK-NOTES.md`: the docs don't show how to run search or sync against a fake server, so I can't test search results offline. |
| T6 | Done | `/posts` is a LiveView with `q` and `page` in the URL, published posts only, 5 per page, previous and next links, and a total count. I checked it against the live server with 7 published posts and 1 draft, and wrote 2 tests. |
| T7 | Done | The failed work is Meilisearch task 40: the document id `"bad id!"` is invalid. It can't be retried. The missing post was post 19, which I fixed with a backfill from `mix scrypath.reconcile`, and a search now returns it. The evidence doesn't show how task 40 relates to post 19, so `RECOVERY.md` states both facts separately. |

I also deleted a stale test document (id 10) that my own T4 test left in the index.

`WALK-NOTES.md` has the per-task notes, including that `result.page.total_hits` isn't documented for 0.4.1 and that I found it by inspecting a result at runtime.
