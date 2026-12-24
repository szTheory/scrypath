---
phase: 199-documented-path-works
plan: 02
subsystem: library
tags: [elixir, oban, operator, mix-tasks, liveview, copy-rules, exunit]

requires:
  - phase: 199-documented-path-works
    provides: 199-01's branch head, the reproduction record and findings files, and the curated integration-list guard
provides:
  - "A default Oban queue reader: running instance, Basic and Lite engines, bounded per-state reads, safe job fields"
  - "Not-observed reasons on the status queue section and a queue map on %FailedSyncWorkInspection{}"
  - "Errors {:oban_queue_not_observed, reason} (plain failed list) and {:oban_queue_read_failed, info}"
  - "Retry by id picks the single retryable row among rows that share the id (lead 3)"
  - "Mix output, guides and upgrade note that say when the queue was not read"
  - "ScrypathOps screens that no longer call an unread queue clear or unused"
affects: [199-03, 199-04, 199-05, milestone-end-review]

actuals:
  tokens: 39458
  tasks: 4
  commits: 8

commits: 8
plan_head_before: f50cf9b59dab3219469ab970e4fff43f88c69c75
plan_head_after: 62f026df3110a2b8448d1c6db9ebc1ff59641b2a

tech-stack:
  added: []
  patterns:
    - "A read that can be skipped returns an observation (observed?, reason, truncation) that every consumer carries, so an empty list is never taken as clear"
    - "Queue reader proofs run against a real Oban instance with no inspector; a Postgres file proves prefix, repo guard and error codes"

key-files:
  created:
    - test/scrypath/oban/inspect_test.exs
    - test/scrypath/oban/inspect_postgres_test.exs
    - scrypath_ops/test/support/copy_stubs/unread_queue.ex
  modified:
    - lib/scrypath/oban/inspect.ex
    - lib/scrypath/operator.ex
    - lib/scrypath/operator/status.ex
    - lib/scrypath/operator/failed_work.ex
    - lib/scrypath/operator/failed_work/retrieval.ex
    - lib/scrypath/operator/failed_sync_work_inspection.ex
    - lib/scrypath/cli/operator_task.ex
    - lib/mix/tasks/scrypath.failed.ex
    - lib/mix/tasks/scrypath.retry.ex
    - guides/sync-modes-and-visibility.md
    - guides/operator-mix-tasks.md
    - scrypath_ops/lib/scrypath_ops/posture.ex
    - scrypath_ops/lib/scrypath_ops_web/components/search_health.ex
    - scrypath_ops/lib/scrypath_ops_web/components/failed_sync.ex
    - scrypath_ops/lib/scrypath_ops_web/live/control_room_live.ex
    - scrypath_ops/lib/scrypath_ops_web/live/failed_sync_live.ex
    - scrypath_ops/lib/scrypath_ops_web/live/sync_drift_live.ex
    - scrypath_ops/test/support/copy_surfaces.ex
    - scrypath_ops/test/support/copy_rules.json

key-decisions:
  - "A cut queue list prints its length followed by +: 500+ when one state is cut, higher when several states feed one list"
  - "Queue last succeeded prints unknown, not none, when the history is partial and no success was read"
  - "mix scrypath.failed and reconcile print the Queue observed line in :oban mode (note C-11) and add nothing in :inline and :manual"
  - "An exit while reading maps to %{exception: nil, code: :exit}; a query that used its whole timeout or was cancelled by the database maps to code :timeout"
  - "Failed sync turns an unread queue with no rows into a per-schema partial result; a schema with Meilisearch rows lists them without a queue note (finding N3)"

patterns-established:
  - "One CopyStubs.UnreadQueue helper sets up the unread-queue state for LiveView tests and copy-rule renders"

requirements-completed: [PATH-01, PATH-04, PATH-06, FLOW-03]

coverage:
  - id: D1
    description: "In :oban mode with no inspector, status and failed work read the running instance's oban_jobs (Basic and Lite), or say why not; an inspector or job list still wins; :inline and :manual never read"
    requirement: PATH-04
    verification:
      - kind: integration
        ref: "test/scrypath/oban/inspect_test.exs (real Lite instance)"
        status: pass
      - kind: integration
        ref: "test/scrypath/oban/inspect_postgres_test.exs (prefix jobs, repo that rejects unmarked queries)"
        status: pass
    human_judgment: false
  - id: D2
    description: "Bounded read (500 per state, 100,000-id completed window, 5 s budget), approved error shapes, safe args and one error line, queue map on the detailed result, plain list errors when the queue was not read"
    requirement: PATH-04
    verification:
      - kind: integration
        ref: "test/scrypath/oban/inspect_test.exs, inspect_postgres_test.exs"
        status: pass
      - kind: unit
        ref: "test/scrypath/operator/status_test.exs, failed_work_test.exs"
        status: pass
    human_judgment: false
  - id: D3
    description: "scrypath.retry --id retries the Oban job when a Meilisearch task shares its id, and raises naming the sources when two rows are retryable"
    requirement: PATH-06
    verification:
      - kind: unit
        ref: "test/scrypath/mix_tasks/operator_tasks_test.exs#retry by id when rows share an id"
        status: pass
    human_judgment: false
  - id: D4
    description: "Mix status, failed, reconcile and retry say when the queue was not observed; failed --json carries a queue object; both queue errors print readable messages"
    requirement: PATH-04
    verification:
      - kind: unit
        ref: "test/scrypath/mix_tasks/operator_tasks_test.exs#queue observation in Mix output"
        status: pass
    human_judgment: false
  - id: D5
    description: "Guides state what a queue read claims and carry the 0.3.21 upgrade note"
    requirement: PATH-04
    verification:
      - kind: unit
        ref: "test/scrypath/docs_contract_test.exs#the sync modes guide bounds what a queue read claims and owns its upgrade note"
        status: pass
    human_judgment: false
  - id: D6
    description: "No ScrypathOps screen calls an unread queue clear or unused, both new errors render, and each new state is scanned by the copy rules (rendered HTML only; not looked at in a browser)"
    requirement: PATH-04
    verification:
      - kind: automated_ui
        ref: "scrypath_ops LiveView tests, describe 'an Oban queue that was not read' (posture, control room, failed sync, sync drift)"
        status: pass
      - kind: automated_ui
        ref: "scrypath_ops/test/scrypath_ops_web/copy_rules_contract_test.exs"
        status: pass
    human_judgment: false
  - id: D7
    description: "Red-to-green record for 199-02: 47 base rows and 8 follow-on screen rows, each with a red and a fix commit"
    requirement: PATH-01
    verification:
      - kind: other
        ref: "git merge-base --is-ancestor 9fcb5b0354 01268160a4, 4e86f1ab5a, 65ea637b76; 4abfc00428 9544c48250 (all exit 0)"
        status: pass
    human_judgment: false
  - id: D8
    description: "No dependency or lock file changed and the library still compiles without Oban"
    requirement: FLOW-03
    verification:
      - kind: other
        ref: "git diff --exit-code origin/main...HEAD -- mix.exs mix.lock scrypath_ops/mix.exs scrypath_ops/mix.lock; mix verify.no_optional_deps"
        status: pass
    human_judgment: false

duration: 55min
completed: 2026-11-30
status: complete
---

# Phase 199 Plan 02: Oban queue observation Summary

**`:oban` status and failed work now read the running instance's `oban_jobs`, or say the queue was not read, and retry by id picks the retryable job**

## Performance

- **Duration:** about 55 min
- **Started:** 2026-12-01T02:55:18Z
- **Completed:** 2026-12-01T03:50Z
- **Tasks:** 4
- **Files changed:** 35 (records included; this summary and tracking files excluded)

## Accomplishments

- Without a custom inspector, a discarded upsert job is now returned by `Scrypath.failed_sync_work/2`.
  Before, `:oban` mode reported an observed, empty queue without reading anything.
- With no running instance or an unverified engine, status says the queue was not observed, and the plain
  failed list returns `{:error, {:oban_queue_not_observed, reason}}`. A read that fails is an error.
- `mix scrypath.retry --id N` retries the Oban job when a Meilisearch task shares the id.
- Mix output, both guides and four ScrypathOps screens say when the queue was not read.

## Task Commits

1. **Task 1 red commit** - `9fcb5b03` (test)
2. **Task 1 tracer: default reader wired through status and failed work** - `01268160` (feat)
3. **Task 2: bounds, errors, safe fields, plain-list rule, retry by id** - `4e86f1ab` (fix)
4. **Task 3: Mix output, Mix callers, guides** - `65ea637b` (fix)
5. **Task 4 screen red commit** - `4abfc004` (test)
6. **Task 4: ScrypathOps screens** - `9544c482` (fix)
7. **Repair of my own red-commit mistake** - `b8b7f47a` (fix)
8. **Task 4 records** - `62f026df` (docs)

Nothing was pushed. The single PR opens in 199-05.

## Red evidence and TDD

[199-REPRO.md](199-REPRO.md) holds the rows. The plan's red check R2 swapped `lib/` back to `9fcb5b03` on
the committed tracer head: exit 2, 87 tests, 47 assertion failures, no compile error, `lib/` restored. Of
the 47 rows, 29 are reproduced defects and 18 are absent features. The 8 screen rows are follow-on states
(the base library never reported an unread queue), shown failing on `4abfc004` and not counted as base
defects.

The tests were checked against a working-tree prototype before the red commit; two test mistakes were fixed
there. The recorded red results come from unfixed trees. Task 2 (`tdd="true"`) has its tests in `9fcb5b03`
and turned green in `4e86f1ab`. `workflow.tdd_mode` is off, so the machine RED classifier was not run (it has
no ExUnit adapter).

Tracer gate after Task 1 (interactive, end-of-phase, automated verify only): passed on the committed tree.

## Plain `failed_sync_work/2` caller audit (D-02)

Moved to the detailed call: `mix scrypath.failed`, `mix scrypath.retry` and `sync_drift_live.ex`.

Checked and not edited:

- `fixtures/scrypath_fixtures/lib/scrypath_fixtures/check.ex` (near line 945) and
  `scrypath_ops/test/scrypath_ops/fixtures_round_trip_test.exs` (near 159, 313, 378, 387): the Shopadelic
  and Logistify scenarios supply `oban_jobs` and Wikily runs `:inline`. The focused runs and
  `verify.ops_ui` showed none of them returning the not-observed error.
- `test/scrypath/operator/failed_work_test.exs`: every plain call passes an inspector or `:inline`.
- `examples/scrypath_ecommerce` `e2e_controller.ex` (near 497 and 530) and its test (near 283): both pass
  an inspector. The ecommerce tests were not run in this plan.

## For the milestone-end review

Wording and state changes on existing screens. They appear only in Oban mode when the queue was not read.
Checked in rendered HTML by tests; nobody looked at them in a browser.

| Screen | State | What it says now |
|---|---|---|
| Control room | no failures found, queue unread | Headline "No failed Meilisearch tasks found"; "Oban jobs were not read, so failed jobs are unknown." |
| Search health | verdict | The same headline and sentence |
| Search health | row, queue "Last succeeded" | "Queue" with `Not observed` (before: "Queue not used") |
| Search health | row after a failed refresh | Retained queue evidence reads "Queue" with `Not observed` |
| Search health | row errors | "Could not read the Oban queue." / "The Oban queue was not read." |
| Failed sync | schema with no rows | A load-error panel: "The Oban queue was not read, so failed jobs are unknown. Check the Oban configuration, then refresh." (before: empty success) |
| Sync and index | sync check | "The Oban queue was not read, so waiting and failed jobs are unknown." (before: "This sync mode has no queue to check.") |

Open on these screens: findings N2 and N3.

## Lanes run

| Lane | Head | Result |
|---|---|---|
| `mix format --check-formatted` (root and `scrypath_ops`) | `b8b7f47a` | pass |
| `mix test test/scrypath/oban test/scrypath/operator test/scrypath/mix_tasks` | `9544c482` | 255 tests, 0 failures (5 excluded) |
| `mix verify.no_optional_deps` | `9544c482`, and inside `verify.core` | pass |
| Postgres `mix test --include postgres test/scrypath/oban/inspect_postgres_test.exs` | `9544c482`, and inside `verify.backend` | 5 tests, 0 failures |
| four changed screen test files | `9544c482` | 179 tests, 0 failures |
| fixtures round-trip, fixtures check, copy rules | `9544c482` | 86 tests, 0 failures |
| keyed `mix verify.backend` with Postgres | `b8b7f47a` | pass: live files 6, 4, 1, 1 and 10 tests; Postgres 1 property and 15 tests, plus 5 |
| `PGPORT=5434 mix verify.ops_ui` | `b8b7f47a` | pass: boundary 3 tests; ScrypathOps 2 doctests and 831 tests |
| `mix verify.core --exclude integration --exclude docs_contract` | `b8b7f47a` | pass: 6 properties, 1448 tests, 0 failures (126 excluded) |
| docs contract, `test/release`, workflow wiring | content of `b8b7f47a` | 385 tests, 0 failures (3 excluded) |
| `MIX_ENV=test mix dialyzer` | `b8b7f47a` | 0 errors |
| `mix verify.package` | `b8b7f47a` | pass, 145 tests |
| dependency, protected-file and home-path guards | `62f026df` | pass; no `mix.exs` or lock file changed |

Not run in this plan, so not claimed:

- `scripts/ci/pre_push.sh`, `mix verify.repository_contracts` and `mix verify.ecommerce_mounted`: 199-05.
- `mix verify.phoenix_example`: not in this plan's list; a search found no operator queue call in that
  example.
- Hosted CI: nothing was pushed.

## Known limits

- With `oban_inspector` or `oban_jobs` set, the result is "observed" without reading `oban_jobs` (D-18).
- Failed rows keep the first line of the stored error, as D-24 requires. That line is an exception message
  and can repeat backend text. The returned error tuples carry no message.
- The 2 second per-query client timeout, the `:oban_not_available` reason, MySQL and Pro engines, the Oban
  2.21 floor and large tables were not run. See "Ruled out or not run" in
  [199-FINDINGS.md](199-FINDINGS.md).
- On Sync and index, the detailed failed-work call cannot be told apart from the plain one by any rendered
  state. The existing prepared-target tests cover the read; a source search covers the call form.

## Docker cleanup

`p199-meili`, the `p199` compose Postgres, its volume and network were removed;
`docker ps -a --filter name=p199 -q` prints nothing. No other project's resource was touched.

```
TYPE            TOTAL     ACTIVE    SIZE      RECLAIMABLE
Images          252       48        102.1GB   57.16GB (56%)
Containers      58        10        7.096GB   7.095GB (99%)
Local Volumes   210       76        41.73GB   16.62GB (39%)
Build Cache     245       0         29.44GB   20.93GB
```

## Decisions Made

See `key-decisions`. The decisions of record are D-01, D-02, D-18 to D-26, D-33 and D-37 in
[199-CONTEXT.md](199-CONTEXT.md).

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 3 - Blocking] The Task 2 verify command could not pass before Task 3**
- **Found during:** Task 2
- **Issue:** The command runs all of `operator_tasks_test.exs`, whose Mix output cases were written in the
  red commit (Task 1) and turn green only in Task 3.
- **Fix:** Ran it as written (255 tests, 10 failures, all in "queue observation in Mix output") and again
  with that describe excluded (244 tests, 0 failures). All pass from `65ea637b`.
- **Files modified:** none

**2. [Rule 1 - Bug, introduced here] The red commit broke an existing test**
- **Found during:** plan-level `verify.core` (1448 tests, 1 failure on `9544c482`)
- **Issue:** `9fcb5b03` reworded two `mix verify.postgres` messages that
  `test/mix/tasks/verify_postgres_test.exs` pins. The red check does not run that file.
- **Fix:** Restored both messages and said in `CONTRIBUTING.md` that the task also runs the Oban queue file.
  The full lanes then passed on the new head.
- **Files modified:** `dev/mix/tasks/verify.postgres.ex`, `CONTRIBUTING.md`
- **Committed in:** `b8b7f47a`

**3. [Rule 3 - Blocking] Files outside the plan's list**
- **Found during:** Task 4
- **Issue:** The Failed sync sentence renders in `components/failed_sync.ex`, not in the LiveView. The
  unread-queue stub is needed by four test files and the copy-rule renders.
- **Fix:** Edited the component and added `test/support/copy_stubs/unread_queue.ex`.
- **Committed in:** `9544c482`, `4abfc004`

**4. [Rule 2 - Missing critical] A second commit in Task 4 for screen red evidence**
- **Found during:** Task 4
- **Issue:** The screen tests are not part of the first red commit, so their rows had no committed red SHA,
  which the plan's acceptance check requires.
- **Fix:** Committed the screen tests alone, ran them with the screens unchanged, then committed the fix.
- **Committed in:** `4abfc004`

The Task 4 step that writes its commit into the "lead 3 and screen rows" was applied to the screen rows only.
The lead 3 rows keep `4e86f1ab`, the commit that fixed them.

---

**Total deviations:** 4 (1 bug of my own, 1 missing record, 2 blocking). **Impact on plan:** no scope change
and no check weakened.

## Issues Encountered

- While preparing the screen red commit, a shell loop did not split its file list, so my uncommitted screen
  fixes were restored to `HEAD` before they were saved. They were reapplied from a script; the diff stat and
  the 265 focused tests matched. No other file was affected.
- `verify.ops_ui` logged `too many clients already` from the local Postgres again, as in 199-01, and passed.
  It also printed a `start_async` assigns warning from `sync_drift_live.ex` line 543, outside this plan's
  edits.

## Known Stubs

None.

## User Setup Required

None.

## Next Phase Readiness

- Ready for 199-03. The queue read returns `%{jobs, observed?, not_observed_reason, truncated?,
  truncated_lists}`; `FailedWork.fetch/3` returns `%{rows, queue}`, and the backend map goes beside `queue`
  on `%FailedSyncWorkInspection{}`.
- The unread-and-empty rule for Failed sync lives in `FailedSyncLive`, so a future story with an unread queue
  needs the same step.
- Question for the maintainer (finding N2): promotion is offered as ready while the Oban queue was not read.
  Recommended: have 199-04 block it with that reason. Not changed here.
- Release point 1 still needs the maintainer's explicit yes (199-05). `PATH-01`, `PATH-06` and `FLOW-03` span
  later plans.

## Self-Check: PASSED

The three created files exist; `9fcb5b03`, `01268160`, `4e86f1ab`, `65ea637b`, `4abfc004`, `9544c482`,
`b8b7f47a` and `62f026df` are ancestors of `HEAD`; `199-REPRO.md` holds 55 rows for 199-02.

---
*Phase: 199-documented-path-works*
*Completed: 2026-11-30*
