# Recovery

**Failed task:** `meilisearch:32` (Meilisearch task uid 32, an `upsert` on index `scrypath_post`; scrypath failed-work id 32, source meilisearch).

**Cause:** Meilisearch rejected a document whose identifier was `"bad id!"` (identifiers may only contain a-z, A-Z, 0-9, hyphens and underscores), a validation error that is not retryable.

**Missing post:** post id 16 (`walkincidentb02059910eb2`, published) was in the database but not in search. I did not retry task 32, because it is a non-retryable validation failure. I backfilled the live index from the database instead.

## Commands run (in /work, with MEILISEARCH_URL and MEILISEARCH_API_KEY exported from /home/walker/connection.env)

```
walk-incident
mix scrypath.status WalkApp.Blog.Post --backend meilisearch --sync-mode oban
mix scrypath.failed WalkApp.Blog.Post --backend meilisearch --sync-mode oban
mix scrypath.reconcile WalkApp.Blog.Post --backend meilisearch --sync-mode oban
mix scrypath.reconcile WalkApp.Blog.Post --action backfill --repo WalkApp.Repo --batch-size 500 --backend meilisearch --sync-mode manual
```

Verified afterwards with `WalkApp.Content.search_posts("walkincidentb02059910eb2")`, which returned post 16. The failed task 32 stays in Meilisearch's task history, so `mix scrypath.failed` still lists it.
