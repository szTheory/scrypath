# 199 discuss D: task history past 1,000 (PATH-05)

Researched 2026-11-30 against Meilisearch 1.15.2 (keyed, production mode) and the code on this branch.

## Recommendation

**Read the newest N tasks of each status instead of the newest N tasks overall, never error on size,
and put the partial flag on the section that was read.** Confidence 0.9 for the read design, 0.8 for
the flag shape. Same option (`task_history_limit`, default 1,000), no new option, no new telemetry
event, no new drift signal. It needs additive fields on two public structs and one new error reason
(see "Needs the maintainer").

What would change it: the maintainer refusing new fields (then only Mix output could say "partial",
and criterion 5 fails for library callers); or a measured slow Search health refresh (then read one
succeeded task and derive the flag from `total`).

## Decisions

- **D-01 Read model.** One internal function in `Scrypath.Meilisearch.Tasks` reads four windows, in
  this order: `enqueued,processing`, then `failed`, then `canceled`, then `succeeded`. Each uses the
  existing paginator with `statuses:` and the newest N (`limit`, follow `next` until N). A window
  with `next` left after N tasks is "cut". A cut window is not an error. Keep only tasks whose
  status belongs to the window (protects against fakes and proxies that ignore `statuses`), dedupe
  by uid with the later window winning, sort by uid descending. Any HTTP or payload error fails the
  whole call as today. `sync_status` and `failed_sync_work` use this same read.
- **D-02 Order is part of the contract.** Pending is read first. Task state only moves forward, so a
  task finishing mid-read is seen twice (deduped) and never zero times. Reading terminal states
  first would lose it. Pin this with a test whose fake completes a task between two requests.
- **D-03 `failed` and `canceled` are separate windows.** `FailedWork` drops cancelled tasks. In one
  combined window, a bulk cancel of 1,000+ tasks hides every older failure and returns `[]` (seen
  live). Status keeps showing cancelled tasks inside `backend.failed`, as today.
- **D-04 Stop requesting `indexSwap`.** Under `indexUids`, v1.15 never returns swaps, but applies
  `limit` before removing them, so `next` becomes nil and older tasks vanish silently. Leave
  `reindex_cutover_state/1` alone (it already always reads `:not_started` on a real server; F3).
- **D-05 `task_history_limit`** now means "newest N per status", default 1,000. Name and parsing
  unchanged. `{:error, {:task_history_truncated, _}}` is no longer returned.
- **D-06 Status flag.** `status.backend` gains two keys:
  - `truncated?` (boolean): at least one of the four windows was cut, so older tasks were not read.
  - `truncated_lists` (subset of `[:pending, :failed]`): which returned lists are cut, so their
    length is a lower bound. `:failed` is listed if the failed or canceled window was cut.
  - Invariants to test: **an empty list that is not named in `truncated_lists` is a complete
    answer**; on a quiet index a named list is non-empty; `last_succeeded` is always the newest
    (head of its window). Keep a cut list named even if D-01 dedupe empties it mid-read (`0+`).
  - 1,200 successes and one old failure gives `truncated?: true`, `truncated_lists: []`.
  - The queue section uses the same two key names (area C owns their queue meaning).
- **D-07 Failed work.** `%FailedSyncWorkInspection{}` (returned with `reason_class_counts: true`)
  gains `backend: %{truncated?: _, truncated_lists: [] | [:failed]}` (cancelled does not count here)
  and a `queue:` map with the keys area C defines. Struct defaults keep existing construction valid.
  `truncated?` is identical to the status value for the same history. **The default plain list is
  unchanged and carries no flag**: document it as "the newest N failed tasks; an empty list means
  none were found in a complete failed window; ask for `reason_class_counts: true` to learn whether
  history was cut". That is how the failed-work call "flags partial".
- **D-08 Reconcile.** No new field on `Reconcile` or `ReindexVisibility`, and no new drift signal.
  Callers read `report.status.backend.truncated?`. `failed_work_counts` is a lower bound when
  `truncated_lists` names `:failed`. Reindex visibility reads the same four windows with limit 1
  each, ignoring `task_history_limit`: `observed?`, `task_state` and `last_task` depend only on
  presence and the newest uid, so they stay exact at any size.
- **D-09 Hidden history is an error, not empty.** A key scoped to other indexes gets HTTP 200 with
  `results: []` and `total > 0`. When a first page has no results and `total > 0`, return
  `{:error, {:task_history_not_visible, %{index_uid: uid}}}`. Safe because D-04 removes the other
  cause of that mismatch. Skip the check when `total` is absent (fakes).
- **D-10 Mix wording** (always print the history line, so scripts can rely on it):
  - status and reconcile: `Backend history: complete` or
    `Backend history: partial (read the newest N tasks of each status)`.
  - A cut list prints its count as `1000+`; reconcile and failed print `Failed work: 1000+`.
  - When partial but no list is cut, append `; pending and failed lists are complete` (failed task:
    `; every failed task was read`).
  - `scrypath.failed` calls the enriched path for both outputs; `--json` adds
    `"backend": {"truncated": bool, "truncated_lists": [..]}`.
- **D-11 `scrypath.retry`** must forward `--task-history-limit` (it parses and drops it today). When
  the id is missing and the failed list is cut, say
  `no failed work found for id X in the part of the history that was read; raise --task-history-limit`.
- **D-12 Docs and upgrade note** (`operator-mix-tasks.md`, `sync-modes-and-visibility.md`, moduledocs
  for `Status`, `FailedSyncWorkInspection`, `failed_sync_work/2`): per-status window; partial is
  normal on a live index and does not mean something is wrong; "complete" means complete within what
  Meilisearch still retains; an index swap moves task history between the two names; the old error is
  gone; a scoped key must include the index.
- **D-13 Fixtures and ScrypathOps, same PR as the library change.**
  - `FakeMeilisearchClient` honors `statuses` (it claims to answer like the server).
  - Turn the F1 stress scenario into a long-history one (expects `:ok`, `truncated?: true`), and add
    an unreadable-backend scenario (`meilisearch_tasks: {:error, {:transport_error, :econnrefused}}`)
    so the "Not checked" and "load error" stories and tests keep their state. Update the
    two-stress-scenarios test, `copy_surfaces.ex`, stories and round-trip tests.
  - Delete the unreachable truncation clause in `search_health.ex`.
  - No new rendering. Record a `chore(ops-ui)` follow-up: screens show a cut list's count without
    `+` and the load drops the flag. It needs more than 1,000 failed or pending tasks.
  - Run `mix verify.ops_ui`.
- **D-14 Proof.** Failing-first unit tests: 1,200 plus one old failure for all three calls; D-02
  race; 1,001 newer cancelled plus one failure; cut failed window sets `truncated_lists`; swap type
  not requested; hidden-history error. One live test added to
  `live_operator_verification_test.exs` (already in `mix verify.backend`): 1 failure then 1,200
  additions enqueued with concurrency 16, then all three calls. Add the scoped-key case beside it
  (create and delete the key). Rewrite the two `tasks_test.exs` cap tests and the `indexSwap` filter
  assertion.

## Options weighed

| Option | Verdict |
|---|---|
| Per-status windows plus additive flag fields | **Recommended**: finds old failures, bounded, exact empties |
| One newest-N window, flagged | Old failure is missed and failed work is empty from a partial read: fails criterion 5 |
| Page through all history | Unbounded (server keeps about 1M tasks) |
| Raise the default limit | Moves the cliff; ScrypathOps cannot set it |
| Change the default `failed_sync_work/2` shape | Breaks every caller |
| Telemetry or log only, no field | New contract that a calling program cannot read from the result |

Succeeded window read in full (N) rather than limit 1 plus `total`: one code path, same meaning of
"cut" for every window, no reliance on `total`, and no more data than today's ceiling.

Request count: status 4, failed work 4, reconcile 12 (today 1, 1, 3), plus drift if asked.

Precedents: a success response that carries "incomplete" instead of failing (S3 `IsTruncated`,
GitHub search `incomplete_results`), and lower bounds shown as such (Elasticsearch `relation: gte`).

## Evidence

- RAN (`mix run` script, 1 failed addition then 1,200 additions): enqueue 1,023 ms at concurrency 16
  (5,067 ms sequential, including processing). `sync_status`, `failed_sync_work` and
  `reconcile_sync` each returned `{:error, {:task_history_truncated, %{limit: 1000, observed: 1000,
  next: 736}}}` in 11 to 22 ms. With `task_history_limit: 5000`: ok, 1 failed row, 14 to 18 ms. F1
  reproduces.
- RAN (`GET /tasks`, same index): `limit=1000` 5 ms, 374,502 B, `total=1202`, `next` set;
  `statuses=failed` 785 B, 1 result; `statuses=succeeded&limit=1` 434 B, `total=1201`; `from` is
  inclusive; `limit=0` returns only `total`.
- RAN (four windows at N=1000, 30 times): median 11.1 ms, max 17.1 ms; failed window complete (1),
  succeeded cut (1,000 of 1,201).
- RAN (swap, `indexUids` plus all five types): `limit=1` gave one result, `next=null`, `total=4` with
  older tasks present; `list_index_tasks` with limit 1 returned `{:ok, [one task]}`. Without
  `indexSwap` in `types`, `next` is correct. Swapping moved each index's task history to the other.
- RAN (reconcile after that swap): `task_state: :failed` from the old live index's failure,
  `cutover: :not_started`.
- RAN (key with `indexes: ["p199d-none*"]`): HTTP 200, `results: []`, `total: 1`.
- RAN (1 failure, then 1,100 enqueued and cancelled): `statuses=failed,canceled&limit=1000` returned
  1,000 cancelled and no failure; `statuses=failed` returned it.
- DOC Meilisearch server source, https://github.com/meilisearch/meilisearch/tree/v1.15.2 (read from
  that tag): `crates/index-scheduler/src/queue/tasks.rs:327-342`
  (processing tasks come from memory and are excluded unless asked), `:447-453` then `:474-480`
  (limit, then swap removal), `:470-471` (`total` ignores authorization);
  `crates/meilisearch/src/routes/tasks.rs:560-573` (`next` derived from page length);
  `crates/index-scheduler/src/lib.rs:603-611` and `scheduler/mod.rs:418-422` (commit, then clear
  processing: a finishing task is briefly visible only as processing, which D-02 covers).
- CODE `lib/scrypath/meilisearch/tasks.ex:26,69-86`; `lib/scrypath/operator/failed_work.ex:137`;
  `lib/scrypath/operator/state.ex:78`; `lib/scrypath/operator/reconcile.ex:174-197,219`;
  `lib/mix/tasks/scrypath.retry.ex:26-29` with `lib/scrypath/cli/operator_task.ex:11-35,74-80`.
- CODE `scrypath_ops/lib/scrypath_ops_web/components/search_health.ex:507`;
  `fixtures/scrypath_fixtures/lib/scrypath_fixtures/logistify.ex:79-92`;
  `fixtures/scrypath_fixtures/lib/scrypath_fixtures/fake_meilisearch_client.ex:18-45`.
- DOC https://www.meilisearch.com/docs/reference/api/tasks (fields and `statuses`; silent on swaps)
- DOC https://docs.aws.amazon.com/AmazonS3/latest/API/API_ListObjectsV2.html
- DOC https://docs.github.com/en/rest/search/search#timeouts-and-incomplete-results
- DOC https://www.elastic.co/guide/en/elasticsearch/reference/current/search-search.html

Recorded decisions: v1.37 SAFE-05 ("bounded pagination with explicit partial/truncated
observation") is **kept**: still bounded, still explicit; only the error becomes a flag. v1.49 handed
F1 to the maintainer unfixed; v1.50 adopted the fix. No ADR is overridden.

## Footguns for the planner

- Testing `next != nil` alone flags a cut window on pages that merely have more to follow; cut means
  `next` set **and** N reached.
- Do not set `truncated?` from the head-only reindex read (limit 1 is always "cut").
- Fakes that ignore `statuses` but honor `limit` (the fixtures fake) silently hide old failures.
- `ScrypathOps` copy stubs count task calls; counts rise fourfold (current asserts are `== 0` or `> 0`).
- Seed the live test's failure **first** and wait for the last uid, or it is not "older".
- A bad document id fails only its own task here; do not use a delete on a missing index as the seed.
- `scrypath_ops` compiles against root `lib/`; splitting D-13 from D-01 leaves a red lane.

## Adversarial pass

- "The flag is true on every busy index, so it is noise." True for `truncated?`, and honest. Anything
  that judges health uses the lists and `truncated_lists`; that is why there is no drift signal.
- "Plain-list callers silently get the newest N." Only past N failed tasks, where they got an error
  before. The alternative is a breaking change. This is the weakest part; say it in the upgrade note.
- "Reading 1,000 successes just to set a flag is waste." About 375 KB and 10 ms locally, no worse than
  today. Over a slow link, four to twelve sequential requests matter more; ScrypathOps allows 15 s per
  schema. Revisit with a measurement.
- "The hidden-history check guesses." It rests on one server read computing both numbers; if a later
  version filters `total` too, it simply never fires. Droppable without affecting the rest.
- "Counts across windows are one snapshot." They are not; a report can mix instants a few ms apart,
  as reconcile already does.
- **Hazard widened by this fix (area E).** Today a large post-cutover history makes reconcile error,
  which incidentally blocks a second promotion. After D-01, reconcile succeeds with
  `cutover: :not_started` and, absent failures, `PromotionEligibility` looks able to allow it again
  (code reading, `promotion_eligibility.ex`; small histories are exposed today). Check E's
  second-promotion lead before or with this change, and do not release the one without the answer.
- Old failures in the moved history also make `task_state: :failed` after a swap. Existing behavior
  for small histories, now reachable for large ones. Also for E.

## Needs the maintainer

One yes (FLOW-02) covering: the additive keys `truncated?` and `truncated_lists` on `status.backend`
(and area C's queue section), the `backend`/`queue` fields on `FailedSyncWorkInspection`, the added
`--json` key, the new `{:task_history_not_visible, _}` error, and the retirement of
`{:task_history_truncated, _}` with `task_history_limit` becoming per status. Recommended: yes.
There is no way to meet criterion 5 for library callers without at least the fields.

## Canonical refs

- `lib/scrypath/meilisearch/tasks.ex`
- `lib/scrypath/operator.ex`, `lib/scrypath/operator/status.ex`, `reconcile.ex`,
  `failed_sync_work_inspection.ex`, `failed_work/retrieval.ex`
- `lib/scrypath/cli/operator_task.ex`, `lib/mix/tasks/scrypath.{status,failed,retry,reconcile}.ex`
- `test/scrypath/meilisearch/tasks_test.exs`, `test/scrypath/live_operator_verification_test.exs`
- `fixtures/scrypath_fixtures/lib/scrypath_fixtures/{logistify,fake_meilisearch_client,scenarios}.ex`
- `scrypath_ops/lib/scrypath_ops/promotion_eligibility.ex`
- `guides/operator-mix-tasks.md`, `guides/sync-modes-and-visibility.md`
- `.planning/research/v1.50-prep/B-correctness.md`, `.planning/milestones/v1.37-REQUIREMENTS.md`
