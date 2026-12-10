All seven tasks are finished, except that T2 is only partly done because I couldn't verify the key's permissions. Each one is committed and tagged `walk-t1` to `walk-t7`, and I never needed to read dependency source. `mix test` passes with the Meilisearch variables unset (14 tests, 0 failures). The other tasks were checked by hand against the real server.

- **T1: done.** Posts are searchable by title and body, with a status filter and newest-first ordering. I applied the index settings to the server, and the response confirmed `status` is filterable and `inserted_at` is sortable. I put the sort rule first in the ranking rules so newest-first is strict, as the docs describe.
- **T2: partly done.**
  - **Done:** the app reads `MEILISEARCH_URL` and `MEILISEARCH_API_KEY` in `config/runtime.exs`, no config file holds the key, and `walk/api_key.txt` is saved. The key is committed to git in that file, as the task asked.
  - **Not verified:** the key is not the master key. Requests to list keys, read stats or delete an index are all refused. But I can't read its list of permissions, and I can't create a narrower key with it. So I can't confirm there is no wildcard.
- **T3: done.** `search_posts/2` takes `status:` and `order:`. Create, update and delete show up in search, and I checked that a status change and a deletion both show.
- **T4: done.** Writes now go through Oban jobs on the queue `scrypath_sync`, and the app starts Oban. Create, update and delete reached search within about 1.5 seconds.
- **T5: done.** Tests run offline with Scrypath's own HTTP seam pointed at a stub that fails on unexpected requests. They run the library's real job workers and search code, and nothing is skipped.
- **T6: done.** `/posts` is a LiveView with `q` and `page` in the URL, published posts only, 5 per page, previous/next links and a total count. It has two LiveView tests, and I checked paging against the real server.
- **T7: done.**
  - **What failed:** Meilisearch task 34 failed because the document id `"bad id!"` is invalid.
  - **The missing post:** post 15 was never indexed. I ran the backfill action from `mix scrypath.reconcile`, and the post is searchable now.
  - **Left as is:** task 34 stays in the failed history because it can't be retried and has no matching row.
  - **Write-up:** the commands I ran are in `RECOVERY.md`.

A note on the docs: the docs index at `hexdocs.pm/scrypath/0.4.2/` redirects, and WebFetch only returned the title. I read individual pages with curl instead, and `WALK-NOTES.md` lists what I read for each task. I never needed to write "DOCS INSUFFICIENT".
