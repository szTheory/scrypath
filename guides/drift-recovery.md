# Drift recovery for Scrypath and Meilisearch

This guide is for **operators** who already ship Scrypath with Meilisearch and need a **short, repeatable path** from symptom to verification when search and the database disagree, or when indexing work is stuck. It assumes you can run your app (or `iex -S mix`) with the same config your workers use.

## Guide map

- [`guides/relevance-tuning.md`](relevance-tuning.md) — open when ranking, searchable attributes, or verify-applied settings are in question.
- [`guides/faceted-search-with-phoenix-liveview.md`](faceted-search-with-phoenix-liveview.md) — open when filters, facet counts, or `filterableAttributes` explain the mismatch.
- [`guides/multi-index-search.md`](multi-index-search.md) — open when the wrong index or federation-style `search_many/2` behavior is suspected.
- [`guides/meilisearch-operations.md`](meilisearch-operations.md) — open when the symptom looks like service health, task backlog, disk, memory, backup, or upgrade posture.

## Detect drift, then choose backfill or reindex

Detect drift before deciding whether a live-index backfill is enough or whether you need a full rebuild. Common signals are:

- stale search hits whose hydrated records are now missing
- document-count mismatches between the source table and the search index
- failed or discarded sync work
- stale deletes where search still returns records removed from the database
- projection or setting changes that should have rewritten every document

Accepted work is not the same thing as search visibility, and durable enqueue is not the same thing as rebuild completion.

Use backfill when the live index contract is still correct and you need to repair missing or stale documents.

Use managed reindex when the contract changed, settings changed, or you no longer trust the live index contents.

`Scrypath.reconcile_sync/2` does not heal anything by default. It returns drift signals plus explicit recovery actions: retries and a backfill. It never recommends a reindex. Read the report, then choose retry, backfill, or reindex deliberately.

### Managed reindex result

```elixir
alias MyApp.Repo

{:ok, result} =
  Scrypath.reindex(MyApp.Blog.Post,
    backend: Scrypath.Meilisearch,
    repo: Repo,
    batch_size: 500,
    cutover?: false
  )

result.live_index
result.target_index
result.settings_applied
result.batches
result.documents
result.omitted
result.cutover
```

`cutover?: false` leaves the live index untouched while you inspect the rebuilt target.

### Before you promote a prepared index

ScrypathOps and your own code can promote the index a `cutover?: false` run prepared. Read these first. ScrypathOps checks index age, pending and failed work and settings; it cannot tell a complete prepared index from a partial or empty one.

- Promote only an index prepared by a `cutover?: false` run that returned `{:ok, _}`.
- Do not promote while a swap may still be queued: after a reindex that timed out on the swap, after a promotion whose wait expired, or while a second operator may be promoting. Two processed swaps put the older data back.
- After a run that returned an error, delete `<live>__reindex` before the next attempt. It can be partial or empty and is still offered for promotion.
- On a fresh install, `cutover?: false` followed by `Scrypath.apply_settings/2` or a plain `Scrypath.reindex/2` creates a live index newer than the prepared one, and the next run can delete the prepared index. On a fresh install, run the first reindex with cutover on.

`result.omitted` counts records that `search_records/2` left out of the rebuilt index. Because the target index is new, those ids are counted rather than deleted.

## Empty index (documents exist in the DB but search returns nothing)

**Symptom** — Users see empty search or “no hits” for `YOUR_SCHEMA` while Postgres (or your primary store) clearly has rows that should be indexed.

**Diagnosis** — Distinguish “never indexed” from “settings or facet contract hiding hits”: if tasks never succeeded, you have a cold index or a failed backfill path rather than a relevance ranking issue ([relevance-tuning.md](relevance-tuning.md) covers ranking and verify-applied semantics, not whether rows were ever ingested).

**Action** — Run `Scrypath.sync_status/2` on `YOUR_SCHEMA` with your runtime config. If the index is missing or never completed a successful backfill, run `Scrypath.backfill/2` for that schema (or your app’s wrapper) with the same `backend`, `index_prefix`, and credentials you use in production. Use `mix scrypath.status` in CI or a shell with `MIX_ENV` loaded to confirm queue and backend posture when `sync_mode` is `:oban`.

**Verify** — Re-run search against `http://localhost:7700` (or your cluster URL) and confirm hit counts move. `mix scrypath.reconcile` stays report-first: use it to print recommended actions, then apply the retry or the backfill it lists. Run `Scrypath.reindex/2` yourself when the index settings or document shape changed.

## Stale results after sync success

**Symptom** — `Scrypath` sync calls return success, or Meilisearch tasks show `succeeded`, but the UI still shows old titles, stale deletes, or rows that no longer exist in the database.

**Diagnosis** — This is often **hydration or visibility drift**, not a failed task: accepted work is not the same thing as what the user’s next search returns. If the wrong physical index or alias is targeted in a multi-index app, confirm you are not mis-attributing a federation issue to sync ([multi-index-search.md](multi-index-search.md)).

**Action** — Call `Scrypath.sync_status/2` and `Scrypath.failed_sync_work/2` on `YOUR_SCHEMA` to rule out retrying or discarded jobs. If the queue is clean, use `mix scrypath.reconcile` for a read-only triage summary, then choose a deliberate `Scrypath.backfill/2` for bounded repair or `Scrypath.reindex/2` when the live index should not be trusted.

**Verify** — Spot-check representative IDs in the DB vs Meilisearch `GET /indexes/{uid}/documents/{id}`. After backfill or cutover-driven reindex, repeat the same queries your users run.

## Backfill or document-count divergence

**Symptom** — Dashboards or scripts show different document totals between the database and Meilisearch, or partial shards after a large import.

**Diagnosis** — Count drift usually means an interrupted backfill, partial batch failure, or a later delete path that never reached the backend; facet or filter configuration can make counts *look* wrong even when documents exist ([faceted-search-with-phoenix-liveview.md](faceted-search-with-phoenix-liveview.md)).

**Action** — Use `Scrypath.sync_status/2` for a high-level picture, then `Scrypath.failed_sync_work/2` for concrete rows. Repair narrow gaps with `Scrypath.retry_sync_work/2` when `retryable?` is true; use `Scrypath.backfill/2` when the index is healthy but incomplete. `mix scrypath.failed` surfaces the same failed-work list without starting `iex`.

**Verify** — Compare counts after backfill completes (Meilisearch stats vs your source of truth). Run `mix scrypath.status` to ensure no retryable backlog remains when using `:oban`.

## Failed-work pileup (Oban or backend tasks)

**Symptom** — `mix scrypath.failed` shows a growing list, or `Scrypath.failed_sync_work/2` returns many rows; alerts on Meilisearch failed tasks fire.

**Diagnosis** — Classify transport vs validation vs exhausted queue work using each row’s `reason`, `reason_class`, and `retryable?` before retrying anything. Validation-shaped failures need data or schema fixes first; transport blips may respond to a single retry. A retried Oban upsert loads the records as they are now, so fix the data and then retry: the retry sends the corrected rows, never the copy that failed.

**Action** — Start with `mix scrypath.status`, then `mix scrypath.failed` for IDs (optional **`--json`** for machine-readable rollups, or read **`failed_work_counts`** on **`mix scrypath.reconcile`** / `%Scrypath.Operator.Reconcile{}`). Retry one id at a time with `mix scrypath.retry` (or `Scrypath.retry_sync_work/2` from application code) only when the row is retryable and the cause is fixed. Use `mix scrypath.reconcile` for a structured report; apply `Scrypath.reconcile_sync/2` only with explicit options after reading the report.

**Verify** — Re-run `Scrypath.failed_sync_work/2` until the list is empty or only contains expected non-retryable rows. Confirm Meilisearch’s task list stops growing failed tasks for the same root cause.

## Meilisearch task backlog keeps growing

**Symptom** — `/tasks` shows old `enqueued` or `processing` work, Scrypath status shows lag, or users report stale search after writes continue to succeed.

**Diagnosis** — Backlog is a freshness problem, not necessarily a data-loss problem. Look for high-churn fields, one-document batches, long-running settings changes, resource pressure, or repeated validation failures blocking useful work.

**Action** — First stop making the queue worse: pause noisy producers or reduce batch/concurrency where your app controls it. Inspect recent failed tasks and Scrypath failed work before replaying. If the backlog came from a broad contract change, prefer a managed reindex target over trying to repair the live index record by record.

**Verify** — Oldest pending task age should shrink, failed task rate should stop rising, and representative searches should catch up after the queue drains.

## Settings drift (ranking or attributes changed)

**Symptom** — Search “works” but ranking, typo tolerance, or displayed fields are wrong after a deploy that changed schema settings.

**Diagnosis** — Settings drift is a **rebuild-class** problem: changing `searchableAttributes`, ranking rules, or synonym maps often requires reindex rather than a row-level backfill; this overlaps with relevance tuning, not facet UI state alone.

**Action** — Read back settings with your existing settings-read path and compare them to the schema module’s declared settings. To apply the declared settings to the live index, call `Scrypath.apply_settings/2` on `YOUR_SCHEMA`; it waits until Meilisearch has finished the settings task and does not sync any document. Run `Scrypath.reindex/2` instead when the documents have to be rebuilt too, or when verify-applied or operator policy says the live index is no longer authoritative. Keep `skip_settings_verification?` off in steady state so post-apply checks can fire.

**Verify** — After the apply or reindex completes, run representative searches and, if you use it, your verify-applied step from the relevance guide. `mix scrypath.status` should show no stuck settings tasks.

## Index contract drift (fields, filterable, sortable, faceting, settings families)

**Symptom** — Search or the index “looks wrong” in ways that may be **contract** mismatches beyond ranking-only settings: missing filterable attributes, wrong sortables, facet shape drift, or structural field mismatches.

**Diagnosis** — **`mix scrypath.settings.diff`** stays focused on **declared vs applied** Meilisearch `settings:` keys and rebuild-class posture for those keys. **Index contract drift** compares the broader **declared schema vs live index** contract (searchable fields, filterable attributes, sortable attributes, faceting shape, and the declared settings families) using one read-only `get_settings` pass.

**Action** — Run **`mix scrypath.index.contract_drift YOUR_SCHEMA`** (add **`--json`** for machine output) or call **`Scrypath.index_contract_drift/2`** from application code to get the structured **index contract drift** report. This path is **report-first** and does not mutate the index. When you only need settings-key parity, keep using **`mix scrypath.settings.diff`**. When you decide to repair, follow your existing **`Scrypath.reconcile_sync/2`** and **`Scrypath.reindex/2`** runbooks explicitly.

**Verify** — Re-run after deploys that touch schema contracts. For maintainer ordering on when to reach for queue triage vs contract reads vs reconcile, see [`docs/operator-support.md`](../docs/operator-support.md).

## Stuck reindex mid-cutover

**Symptom** — A long `Scrypath.reindex/2` run paused, dual-write confusion, or operators are unsure which index UID is live.

**Diagnosis** — Reindex is intentionally multi-step (create target, apply settings, backfill, optional cutover). A stall is often visible in Meilisearch tasks or in Oban backlog for enqueue modes; multi-index apps should confirm which schema/index pair the cutover targets ([multi-index-search.md](multi-index-search.md)). If the call returned `task_not_found` after the backfill and your API key is limited to specific indexes, the swap may well have run: Meilisearch 1.15 does not show a swap task to such a key. Check which index holds the new data before you act, and run reindex with cutover with a key whose index list is `*`.

**Action** — Inspect `Scrypath.sync_status/2` for `YOUR_SCHEMA`, then `Scrypath.failed_sync_work/2` for blocking failures. Clear retryable work with `Scrypath.retry_sync_work/2` or `mix scrypath.retry` where appropriate. Before you restart a reindex, make sure that no other run is still building: wait for the call to return, or stop the process that runs it.

**When a rerun works.** The next `Scrypath.reindex/2` call removes the leftover `<live>__reindex` index itself and then builds again, when all of these hold:

- the live index exists;
- the leftover is no newer than the live index, which is how it reads after a cutover (it holds the previous data);
- the target has the default name, `<live>__reindex`; an index with any other name that you pass as `target_index:` is never removed;
- the API key can create, read and delete indexes whose names start with the live index name (`indexes.create`, `indexes.get` and `indexes.delete` on a pattern such as `<live>*`).

While it removes the leftover, a short-lived empty index named `<live>__reindex__claim_<number>` appears. Only one run can create it, so two runs cannot delete each other's build.

**When to delete the leftover by hand.** Delete it yourself, after checking that no run is still building, when:

- the leftover is newer than the live index: a build that failed or is still running, or one prepared with `cutover?: false` and never promoted. The call refuses with `index_already_exists` and deletes nothing;
- the API key is limited to exact index names. It cannot create the claim index, so the call refuses the same way;
- a `<live>__reindex__claim_<number>` index is left over, from a run that crashed or whose delete had an unknown outcome (a timeout or a lost connection), or from a key without `indexes.delete`. Such a leftover is not removed automatically again.

Delete `<live>__reindex` and any `<live>__reindex__claim_*` index, then call the reindex with the same explicit options your runbook uses.

After a first build that failed on Scrypath 0.3.21 or earlier, when there was no live index yet, the leftover goes on the second rerun: the first rerun creates the live index and still refuses, because it deletes nothing when the live index was missing before it started.

The same applies on a fresh install after a `cutover?: false` run: `Scrypath.apply_settings/2` or a plain `Scrypath.reindex/2` creates a live index newer than the prepared one, and the next run can delete the prepared index. See [Before you promote a prepared index](#before-you-promote-a-prepared-index).

**Verify** — Confirm the active index UID in config matches the index your app queries. Run `mix scrypath.reconcile` before and after to keep decisions explicit.

## Upgrading from 0.3.21 or earlier

The behavior below needs Scrypath 0.4.0 or later.

- **Every document write names the primary key.** Upserts, backfill included, send the schema's `document_id` as the index primary key. An index that is keyed on another field now rejects writes with `index_primary_key_already_exists` and has to be rebuilt.
- **A first managed reindex works.** With cutover on and no live index, `Scrypath.reindex/2` creates an empty live index keyed on `document_id` before it builds. Searches return nothing until the swap.
- **Reindex removes an older leftover.** At the start of a run it deletes a `<live>__reindex` index that is no newer than the live index. After a cutover that index holds the previous data, so copy it first if you keep it as a rollback copy. A deleted index cannot be recovered.
- **A short-lived empty claim index appears** during that cleanup.
- **A key limited to exact index names** cannot create the claim index, so the rerun refuses as before and you delete the leftover by hand.
- **A crash or an unknown delete outcome** between the claim and the delete leaves the leftover for manual deletion. See [Stuck reindex mid-cutover](#stuck-reindex-mid-cutover).
- **Reconcile reads index ages.** A prepared index that is not newer than the live one reports `cutover: :completed`. Reconcile never recommends a reindex.
- **ScrypathOps blocks more promotions.** It blocks a prepared index that is not newer than the live one, and, with `sync_mode: :oban`, blocks promotion while the Oban queue was not read. On an Oban engine other than `Oban.Engines.Basic` or `Oban.Engines.Lite`, promotion stays available and the screen says the queue was not checked: pending and failed sync jobs are unknown, so check your Oban jobs before you promote.
- **Promotion during a running reindex is still not blocked.** Promoting then can leave older data live. A returned call is not enough either: see [Before you promote a prepared index](#before-you-promote-a-prepared-index).
- **API keys need more actions.** Reconcile needs `indexes.get`. Reindex needs `indexes.get` and, to remove a leftover, `indexes.delete`; reindex with cutover and promotion need `indexes.swap`. Meilisearch 1.15 does not show a swap task to a key that is limited to specific indexes: the swap runs, but waiting for it fails with `task_not_found`. Run reindex with cutover and promotion with a key whose index list is `*`.
- **Test doubles.** A module you pass as `meilisearch_client:` needs `get_index/2` for reconcile and reindex, and `delete_index/2` for reindex.

## Upgrading from 0.4.0

The 0.4.0 upgrade notes said the screen no longer promotes old data back. That is true only for the index age rule: a prepared index that is not newer than the live one is blocked. It is not a check that the prepared index is complete or that no swap is queued.

- **Four points before you promote a prepared index.** Promote only an index prepared by a `cutover?: false` run that returned `{:ok, _}`; do not promote while a swap may still be queued; delete `<live>__reindex` after a run that returned an error; on a fresh install, run the first reindex with cutover on. See [Before you promote a prepared index](#before-you-promote-a-prepared-index).
- **The Help screen and the Sync and index screen say the same.** The Help screen no longer says promotion is blocked while a reindex is running; it is not.
- **`mix scrypath.reconcile --action backfill` runs.** In 0.4.0 the guide's command stopped with an `unknown options` error. It now needs `--repo` and the new `--batch-size`: `mix scrypath.reconcile MyApp.Blog.Post --action backfill --repo MyApp.Repo --batch-size 500 --backend meilisearch --sync-mode manual --index-prefix tenant`. A missing one stops with a message naming it.
- **`Scrypath.reindex/2` is documented.** What it deletes, the claim index and the API key actions are in its HexDocs page.

## Version or restore mismatch

**Symptom** — Meilisearch starts failing after an upgrade, import, restore, or image tag change; tasks fail with backend-shaped errors even though Scrypath code did not change.

**Diagnosis** — Treat this as backend-version or backup/restore posture until proven otherwise. Meilisearch version changes can affect database compatibility, task behavior, settings responses, or search API details.

**Action** — Compare the running Meilisearch version against [Support and compatibility](support-and-compatibility.md). If production moved ahead of the verified target, reproduce in staging with the same dump/import path before changing Scrypath code. Use settings diff and known search/filter/facet smoke queries to separate backend migration issues from app projection bugs.

**Verify** — Health, stats, settings diff, known queries, filters, facets, and Scrypath status should all pass on the restored or upgraded instance before workers resume normal traffic.

## Related guides

- [`guides/sync-modes-and-visibility.md`](sync-modes-and-visibility.md) — `:inline`, `:oban`, and `:manual` semantics.
- [`guides/operator-mix-tasks.md`](operator-mix-tasks.md) — thin Mix wrappers over `Scrypath.*`.
- [`guides/relevance-tuning.md`](relevance-tuning.md) — settings, verify-applied, and ranking workflows.
- [`guides/faceted-search-with-phoenix-liveview.md`](faceted-search-with-phoenix-liveview.md) — facet drift and LiveView-oriented checks.
- [`guides/multi-index-search.md`](multi-index-search.md) — `search_many/2` and multi-schema operations.
- [`guides/meilisearch-operations.md`](meilisearch-operations.md) — service operations, backups, upgrades, and capacity posture.
