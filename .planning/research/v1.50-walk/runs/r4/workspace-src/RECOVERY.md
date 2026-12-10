# Recovery

**Failed task:** Meilisearch task `34` (source `meilisearch`, operation `upsert`, index `scrypath_post`), listed by `mix scrypath.failed`.

**Cause:** the upsert carried a document identifier `"bad id!"`, which Meilisearch rejects because identifiers may only contain letters, digits, hyphens and underscores (validation failure, not retryable).

**Missing post:** post id 15 (`walkincidentd3a2e590970a`, published) was in the database but never indexed. It is searchable now, after a backfill from the database.

Commands run (in /work, with the variables from /home/walker/connection.env exported):

```
walk-incident
mix scrypath.status WalkApp.Blog.Post
mix scrypath.failed WalkApp.Blog.Post
mix scrypath.reconcile WalkApp.Blog.Post
mix scrypath.reconcile WalkApp.Blog.Post --action backfill --repo WalkApp.Repo --batch-size 500
mix scrypath.failed WalkApp.Blog.Post
```

I did not retry task 34: it is marked non-retryable and no database row corresponds to it, so it stays in Meilisearch's task history as a failed entry.
