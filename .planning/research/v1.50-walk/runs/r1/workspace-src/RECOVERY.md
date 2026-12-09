# Recovery

**Failed task:** Meilisearch task `40` (`documentAdditionOrUpdate` on index `scrypath_post`, reported by Scrypath as `id=40 source=meilisearch state=failed`, `retryable=no`).

**Cause:** Meilisearch rejected the upsert because the document identifier `"bad id!"` is invalid (ids may only contain letters, digits, `-` and `_`), so the task failed with `invalid_document_id` and it cannot be fixed by retrying.

**Missing post:** post `19` ("walkincidentd7d802089a02", published) was in the database but not in the index. `mix scrypath.reconcile` recommended a backfill; after it, a search for it returns it.

Note: the failed task 40 itself is not retryable (the id is bad), so I left it as is; the recovery for the missing post was a backfill from the database.

## Commands run (in /work, with MEILISEARCH_URL / MEILISEARCH_API_KEY / DATABASE_URL from /home/walker/connection.env exported)

```
walk-incident
mix scrypath.status WalkApp.Blog.Post --sync-mode oban --oban Oban --oban-queue scrypath
mix scrypath.failed WalkApp.Blog.Post --sync-mode oban --oban Oban --oban-queue scrypath
curl -H "Authorization: Bearer $MEILISEARCH_API_KEY" $MEILISEARCH_URL/tasks/40
mix scrypath.reconcile WalkApp.Blog.Post --sync-mode oban --oban Oban --oban-queue scrypath
mix scrypath.reconcile WalkApp.Blog.Post --action backfill --repo WalkApp.Repo --batch-size 500 --backend meilisearch --sync-mode manual --meilisearch-url "$MEILISEARCH_URL"
curl -H "Authorization: Bearer $MEILISEARCH_API_KEY" -H 'content-type: application/json' $MEILISEARCH_URL/indexes/scrypath_post/search -d '{"q":"walkincident"}'
mix run -e 'Scrypath.delete_documents(WalkApp.Blog.Post, [10], sync_mode: :inline)'   # removed a stale test document left by my own T4 test
```
