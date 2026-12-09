# Recovery

**Failed task:** id 41 (source `meilisearch`, operation upsert, not retryable, reason_class `validation`).

**Cause:** the sync sent a document with the identifier `"bad id!"`, and Meilisearch rejects ids that contain anything other than letters, digits, `-` and `_`.

The failed task is a bad-id document that does not belong to a database row, so retrying it cannot help. The missing post was post 19 (title `walkincidentb3f1a582d71d`), which was in the database but had never been indexed. A backfill from the database fixed that.

## Commands run (in /work, with the variables from /home/walker/connection.env exported)

```
walk-incident
mix scrypath.failed WalkApp.Blog.Post --backend meilisearch --sync-mode oban
mix scrypath.reconcile WalkApp.Blog.Post --backend meilisearch --sync-mode oban
mix scrypath.reconcile WalkApp.Blog.Post --action backfill --repo WalkApp.Repo --batch-size 500 --backend meilisearch --sync-mode oban
```

Checked afterwards with `WalkApp.Content.search_posts("walkincident")`, which returns post 19.
Task 41 still shows in the failed list, because Meilisearch keeps task history.
