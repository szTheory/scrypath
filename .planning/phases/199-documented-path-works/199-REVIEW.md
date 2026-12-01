---
phase: 199-documented-path-works
reviewed: 2026-12-01T19:07:02Z
depth: standard
files_reviewed: 41
files_reviewed_list:
  - dev/mix/tasks/verify.meilisearch_smoke.ex
  - dev/mix/tasks/verify.postgres.ex
  - examples/phoenix_meilisearch/lib/scrypath_demo/blog/post.ex
  - examples/scrypath_ecommerce/lib/scrypath_ecommerce/e2e_recovery.ex
  - fixtures/scrypath_fixtures/lib/scrypath_fixtures/applied_settings.ex
  - fixtures/scrypath_fixtures/lib/scrypath_fixtures/fake_meilisearch_client.ex
  - fixtures/scrypath_fixtures/lib/scrypath_fixtures/logistify.ex
  - fixtures/scrypath_fixtures/lib/scrypath_fixtures/scenarios.ex
  - lib/mix/tasks/scrypath.failed.ex
  - lib/mix/tasks/scrypath.reconcile.ex
  - lib/mix/tasks/scrypath.retry.ex
  - lib/mix/tasks/scrypath.settings.diff.ex
  - lib/mix/tasks/scrypath.status.ex
  - lib/scrypath.ex
  - lib/scrypath/cli/operator_task.ex
  - lib/scrypath/config.ex
  - lib/scrypath/meilisearch.ex
  - lib/scrypath/meilisearch/client.ex
  - lib/scrypath/meilisearch/index_management.ex
  - lib/scrypath/meilisearch/settings.ex
  - lib/scrypath/meilisearch/tasks.ex
  - lib/scrypath/oban/inspect.ex
  - lib/scrypath/operator.ex
  - lib/scrypath/operator/failed_sync_work_inspection.ex
  - lib/scrypath/operator/failed_work.ex
  - lib/scrypath/operator/failed_work/retrieval.ex
  - lib/scrypath/operator/index_contract_drift.ex
  - lib/scrypath/operator/reconcile.ex
  - lib/scrypath/operator/status.ex
  - lib/scrypath/options.ex
  - lib/scrypath/reindex.ex
  - mix.exs
  - scrypath_ops/lib/scrypath_ops/posture.ex
  - scrypath_ops/lib/scrypath_ops/promotion_eligibility.ex
  - scrypath_ops/lib/scrypath_ops_web/components/failed_sync.ex
  - scrypath_ops/lib/scrypath_ops_web/components/search_health.ex
  - scrypath_ops/lib/scrypath_ops_web/live/control_room_live.ex
  - scrypath_ops/lib/scrypath_ops_web/live/failed_sync_live.ex
  - scrypath_ops/lib/scrypath_ops_web/live/help_live.ex
  - scrypath_ops/lib/scrypath_ops_web/live/sync_drift_live.ex
  - website/scripts/build.mjs
findings:
  critical: 3
  warning: 4
  info: 4
  total: 11
  necessity: 0
status: issues_found
---

# Phase 199: Code Review Report

**Reviewed:** 2026-12-01T19:07:02Z
**Depth:** standard
**Files Reviewed:** 41
**Status:** issues_found

## Summary

The review covers the Phase 199 changes (diff from `68df9243` to `58d1eff8`), released as 0.4.0, with most
effort on `lib/`. No defect was found in the claim index logic that would let two reindex runs delete each
other's build, in the per-status task history paging, in the primary key parameter on document writes, or in
how the Oban reader scopes its queries. That is a reading result; none of those four was stress tested here.

Three problems need action:

1. A prepared index can be promoted a second time while the first swap is still queued, which puts the old
   data back.
2. A reindex that failed leaves a partial or empty index that ScrypathOps offers as ready for promotion, and
   the published advice does not rule it out.
3. The `mix scrypath.reconcile --action backfill` command printed in the operator guide always crashes.

How findings were checked: "reproduced" means a short `MIX_ENV=test mix run --no-start` probe on the current
head, using an in-memory stand-in for the Meilisearch client (the stateful one in `test/support/` or a small
one written for the probe). No Meilisearch server, Docker service or Oban database was started, so server
behavior is taken from the repository's recorded observations. LiveView behavior was read, not run. Defects
already listed in `199-FINDINGS.md` are not repeated unless this review found them to be worse.

## Narrative Findings (AI reviewer)

## Critical Issues

### CR-01: A queued index swap is invisible, so a second promotion can put the old data back

**Files:** `lib/scrypath/meilisearch/tasks.ex:15-17`, `lib/scrypath/operator/reconcile.ex:250-259`,
`scrypath_ops/lib/scrypath_ops/promotion_eligibility.ex:55-60`,
`scrypath_ops/lib/scrypath_ops_web/live/sync_drift_live.ex:466-467`, `:1134-1176`, `:2206`

**Checked:** reproduced for the library report and the eligibility decision; the button re-enabling is
reasoned from the LiveView code.

**Issue:** The age rule compares `createdAt` of the two indexes, which changes only after Meilisearch has
processed the swap. Until then the prepared index still reads as newer. `indexSwap` is excluded from every
task read, so nothing else reports the queued swap. The probe ran `reindex/2` against a client whose swap
stays queued: the call returned `{:error, {:timeout, task}}`, and eligibility was `:eligible`. After a second
swap was queued it was still `:eligible`. By the swap's definition (not run here), two processed swaps restore
the original order, so the older data is live again, and writes processed between the two swaps move out of
the live index.

Realistic paths on a busy server (the Meilisearch task queue is shared by all indexes, so work on an
unrelated index delays the swap without tripping any pending-work block):

- `reindex/2` times out on the swap (default `inline_timeout` 5,000 ms), and the operator then promotes from
  Sync and index.
- A promotion from the screen exceeds its 15,000 ms wait. The status becomes `:timed_out`,
  `promotion_loading` becomes false, and eligibility is recomputed from the pre-swap report, so
  "Promote target index" is enabled again.
- A second operator or a second tab promotes while the first swap is queued.

This relates to F3 (swap tasks invisible), which is recorded as out of scope. The consequence for promotion
is not in `199-FINDINGS.md`, and it contradicts `CHANGELOG.md:46` ("that index age rule no longer lets it
promote old data back").

**Fix:** Read unfinished swaps without an index filter and report them as a pending cutover. The existing
`:cutover_pending` block then works.

```elixir
# Tasks: swaps carry no indexUid, so this read must not filter by index.
def unfinished_swap?(live, target, config) do
  filters = [types: ["indexSwap"], statuses: "enqueued,processing", limit: 100]

  with {:ok, response} <- client(config).tasks(filters, config) do
    {:ok,
     Enum.any?(response["results"] || [], fn task ->
       Enum.any?(get_in(task, ["details", "swaps"]) || [], fn %{"indexes" => pair} ->
         live in pair or target in pair
       end)
     end)}
  end
end
```

Handle a cut page (`next`) and a hidden result (`total > 0` with no rows) by failing closed. In the
LiveView, also keep the button disabled while `promotion_task_id` has no terminal result. Until then,
correct the release-note sentence and tell operators not to promote while any swap may still be queued.

### CR-02: A failed reindex leaves a partial or empty index that is offered as ready for promotion

**Files:** `lib/scrypath/reindex.ex:63-81`, `lib/scrypath/operator/reconcile.ex:186-200`,
`scrypath_ops/lib/scrypath_ops/promotion_eligibility.ex:5-77`,
`scrypath_ops/lib/scrypath_ops_web/live/help_live.ex:165`, `CHANGELOG.md:22`, `guides/drift-recovery.md:167`

**Checked:** reproduced, twice.

**Issue:** A run that stops after creating the target leaves an index newer than the live one, with no
pending and no failed Meilisearch task. Reconcile reads `task_state: :completed`, `cutover: :not_started`,
and eligibility is `:eligible`.

- Backfill returned an error: `:eligible`.
- Settings verification returned `{:settings_drift, ...}` before any document was written: `:eligible` for an
  empty index. The recorded settings defects that fail verification (B-07, for example a partial typo
  tolerance map) would lead to this state (reasoned).

Promoting it makes searches return partial results or nothing. This is worse than the recorded open hazard
and N14, which describe a reindex that is still running: this state is permanent. The only advice given,
"Promote only after your reindex call has returned", is satisfied by a call that returned an error. This
behavior predates the phase; the phase's wording does not guard against it. Discussion note E-08b inferred
it and did not run it.

**Fix:** Now, change the three texts to say: promote only an index prepared by a `cutover?: false` run that
returned `{:ok, _}`; after a run that returned an error, delete `<live>__reindex`. (A successful run with
cutover leaves nothing that should be promoted.) The code fix is the build-complete marker already named in
`199-FINDINGS.md`; its revisit trigger should include this case. Deleting the run's own target on failure
would also close it, but adds a delete path and needs the maintainer's yes.

### CR-03: The documented `--action backfill` command always raises

**Files:** `guides/operator-mix-tasks.md:122`, `lib/mix/tasks/scrypath.reconcile.ex:51-63`,
`lib/scrypath/operator/recovery_action.ex:34-37`, `lib/scrypath/options.ex:235-308`

**Checked:** reproduced with the guide's command shape against a report holding one failed task.

**Issue:** `run_action/4` passes fully resolved runtime options to the backfill action, which hands them to
`Backfill.backfill/2`. The backfill option schema rejects them:

```
ArgumentError: unknown options [:max_schemas, :hydration_timeout, ..., :oban_queue, :oban, :otp_app, :fan_out]
```

It could not succeed after filtering either: `batch_size` is required and the task has no `--batch-size`
switch, and `repo` is required while the example does not pass it. The report prints `backfill` under "Recommended actions", so the tool recommends an
action it cannot perform. The defect in the code predates this phase, but Phase 199 replaced a guide example
that could not work (`--action reindex`) with this one (D-36), and the completed-cutover branch now falls
through to backfill.

**Fix:** Either add `--batch-size` (appended after `Config.resolve!/1`, which does not know it), show `--repo`
in the example, and pass only backfill options:

```elixir
@backfill_keys [:backend, :repo, :batch_size, :index_prefix, :meilisearch_url,
                :meilisearch_api_key, :meilisearch_client, :req_options,
                :inline_poll_interval, :inline_timeout]

def retry(%__MODULE__{kind: :backfill} = action, opts) do
  opts =
    opts
    |> Keyword.take(@backfill_keys)
    |> Enum.reject(fn {_key, value} -> is_nil(value) end)
    |> Keyword.put_new(:backend, action.backend)

  Backfill.backfill(action.schema, opts)
end
```

or remove the example and have the task say to call `Scrypath.backfill/2` from the application. Add a test
that runs the guide's command.

## Warnings

### WR-01: On a fresh install, Scrypath's own calls make a prepared index read as old data, and the next reindex deletes it

**Files:** `lib/scrypath/reindex.ex:197-205`, `:228-245`, `lib/scrypath.ex:531-548`,
`scrypath_ops/lib/scrypath_ops_web/live/sync_drift_live.ex:1863-1864`

**Checked:** reproduced, both paths.

**Issue:** Start with no live index and run `reindex(cutover?: false)`. Then either:

- `apply_settings/2` (the documented step before the first search) creates a live index newer than the
  prepared one. The screen blocks it as `:prepared_index_not_newer`, and the next `reindex/2` deletes it.
- A plain `reindex/2` creates an empty live index, then fails with `index_already_exists` on the target. The
  failed call has changed server state: searches now hit the empty index, the prepared index (the only built
  copy) is reported as cut over, and one more run deletes it.

In both, the screen says "This index holds the previous data. Promoting it would put that data back", which
is false. N9 records only the case where an application write creates the live index. The data can be rebuilt
from the database, so this is not unrecoverable. `guides/drift-recovery.md:151` documents the second path
only for leftovers from 0.3.21 or earlier.

**Fix:** Before creating a missing live index (in both `create_missing_live` and `apply_live_settings`), read
`<live>__reindex`. If it exists, either refuse with a clear error and create nothing, or document that the
prepared index must be swapped in first. The first option changes an error shape and may need a yes. At
minimum, extend N9, the drift guide and the screen sentence to cover these two calls.

### WR-02: Retry drops the job's own Meilisearch URL, so the replacement job can write to another server

**Files:** `lib/scrypath/oban/inspect.ex:39-41`, `:243-249`,
`lib/scrypath/operator/recovery_action.ex:119-135`

**Checked:** reproduced with an inspector returning rows shaped like the table reader's output: a delete job
stored with `meilisearch_url` for cluster B was re-enqueued with the configured URL of cluster A. The table
read itself was not run.

**Issue:** Job args persist a per-call `meilisearch_url`, and the workers honor it. The reader filters by
schema and index only and strips the URL, and retry builds the new job from current configuration. Where an
application selects the server per call, jobs from another server appear as this configuration's failed work,
and retrying a delete removes ids from the wrong server. Retry already ignored the URL before this phase; the
new table reader makes these rows reachable by default.

**Fix:** Keep the URL internal to the module and compare it with the resolved URL: mark a row whose stored
URL differs as `retryable?: false` (or return `{:error, :endpoint_mismatch}` from retry, like
`:index_mismatch`). The URL does not need to appear in any returned value.

### WR-03: Reindex discards the real reason when the leftover cannot be read or claimed

**File:** `lib/scrypath/reindex.ex:185-191`, `:243`, `:277-290`

**Checked:** reasoned from the code.

**Issue:** `read_index/3` turns every non-404 error into `:unreadable`, and `create_claim/5` turns every error
(403, transport failure, timeout, invalid task payload) into `:not_claimed`. Neither logs. The run then
continues and fails on the target create with `index_already_exists`. An operator with a missing key action or
a network fault is told the index exists, and a claim create that timed out leaves the claim behind (N10) with
nothing in the output naming it.

**Fix:** Log the error tag and the claim name, treating only `index_already_exists` as the expected quiet case:

```elixir
else
  {:error, {:task_failed, %{raw: %{"error" => %{"code" => "index_already_exists"}}}}} ->
    :not_claimed

  {:error, reason} ->
    Logger.warning(
      "[scrypath] could not claim #{claim} (#{error_kind(reason)}); the leftover is kept"
    )

    :not_claimed
end
```

Do the same when the leftover read returns `:unreadable`.

### WR-04: `Scrypath.reindex/2` has no documentation although it now deletes indexes

**File:** `lib/scrypath.ex:471-475`

**Checked:** reasoned from the code and a search of the guides.

**Issue:** The public function has only a `@spec`. Since 0.4.0 it permanently deletes an older
`<live>__reindex` index at the start of a run (also with `cutover?: false`), creates a missing live index and
creates claim indexes. `guides/related-data-and-reindexing.md`, the reindex guide, does not mention the
deletion; only the changelog, the drift guide and code comments do. `apply_settings/2` links readers to this
undocumented function.

**Fix:** Add a `@doc` stating what is created and deleted, the conditions, the required key actions, that the
leftover is the previous data after a cutover, and what to do after a failed run. Link it from the reindex
guide.

## Info

### IN-01: The pending-cutover branches cannot be reached against a real server

**File:** `lib/scrypath/operator/reconcile.ex:250-259`

**Issue:** `list_index_tasks/2` never requests `indexSwap`, so `unfinished_swap?/1` cannot match unless a
server ignores the `types` filter. The `:reindex_cutover_pending` signal, the `:cutover_pending` block and the
"A swap of these indexes is in progress." line are therefore dead, while reading as protection that exists.

**Fix:** Feed them from the unfiltered swap read in CR-01.

### IN-02: Reindex action handling is left over in the Mix helpers

**File:** `lib/scrypath/cli/operator_task.ex:102-110`, `:143-149`, `:284`

**Issue:** Reconcile never recommends a reindex now, so the `"reindex"` clause can only end in "no reindex
action is available", and the `reindex` entry in the rendered recommendations never appears.

**Fix:** Replace the clause with an error that points to `Scrypath.reindex/2`, and drop the rendered entry.

### IN-03: During a first build, filtered searches are likely to fail instead of returning nothing

**Files:** `lib/scrypath/reindex.ex:193-205`, `CHANGELOG.md:23`, `guides/drift-recovery.md:160`

**Issue:** Reasoned, not run against a server. The live index created for a first reindex gets no settings. The
guides say Meilisearch rejects a filter or sort on an attribute the settings do not list, so the documented
filtered, sorted search would return an HTTP 400 until the swap, not an empty result.

**Fix:** Apply the resolved settings to the live index when this step creates it, or correct the two sentences.

### IN-04: A drift line says an apply would remove values that an apply leaves alone

**File:** `scrypath_ops/lib/scrypath_ops_web/live/sync_drift_live.ex:1737-1749`

**Issue:** Reasoned. For a schema without `sortable:` (or without filterable fields), the apply sends no key and
the server value survives, but the row reads "Works now, but applying the schema's settings would remove it."
The mismatch also blocks promotion, and applying settings will not clear it. A reindex does drop the value.

**Fix:** Say "a rebuild would remove it", or choose the sentence from whether the resolved settings carry that
key.

---

_Reviewed: 2026-12-01T19:07:02Z_
_Reviewer: Claude (gsd-code-reviewer)_
_Depth: standard_
