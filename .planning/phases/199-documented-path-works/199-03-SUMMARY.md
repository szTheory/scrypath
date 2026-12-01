---
phase: 199-documented-path-works
plan: 03
subsystem: library
tags: [elixir, meilisearch, operator, mix-tasks, liveview, fixtures, copy-rules, exunit]

requires:
  - phase: 199-documented-path-works
    provides: 199-02's branch head, the queue observation on status and failed work, and the reproduction record and findings files
provides:
  - "Scrypath.Meilisearch.Tasks.read_history/3: the newest tasks of each status in four ordered windows, with the cut windows named"
  - "status.backend truncated? and truncated_lists, and a backend map on %FailedSyncWorkInspection{}"
  - "Error {:task_history_not_visible, %{index_uid: uid}}; {:task_history_truncated, _} no longer exists in lib/"
  - "Mix Backend history lines, N+ counts and a backend object in failed --json"
  - "Fixtures long-history and unreadable-backend scenarios, and the named screen state posture.history_not_visible in the copy rules"
affects: [199-04, 199-05, milestone-end-review]

actuals:
  tokens: 34261
  tasks: 3
  commits: 9

commits: 9
plan_head_before: 98a7e7fc0a149a59e912f650ec172338330f38dd
plan_head_after: 37a4589a9d1117ee14c2adcc1374d006ec1437c9

tech-stack:
  added: []
  patterns:
    - "A history read returns the tasks together with the windows it cut, so every consumer can say which list is a lower bound"
    - "Task state only moves forward, so the unfinished window is read first and the later window wins on dedupe"
    - "One server-like task fake (test/support/meilisearch_task_history.ex) filters by status, limit and total for the library tests"

key-files:
  created:
    - test/support/meilisearch_task_history.ex
  modified:
    - lib/scrypath/meilisearch/tasks.ex
    - lib/scrypath/operator/status.ex
    - lib/scrypath/operator/failed_work.ex
    - lib/scrypath/operator/failed_work/retrieval.ex
    - lib/scrypath/operator/failed_sync_work_inspection.ex
    - lib/scrypath/operator/reconcile.ex
    - lib/scrypath/operator.ex
    - lib/scrypath/cli/operator_task.ex
    - lib/mix/tasks/scrypath.status.ex
    - lib/mix/tasks/scrypath.failed.ex
    - lib/mix/tasks/scrypath.reconcile.ex
    - lib/scrypath.ex
    - guides/operator-mix-tasks.md
    - guides/sync-modes-and-visibility.md
    - fixtures/scrypath_fixtures/lib/scrypath_fixtures/fake_meilisearch_client.ex
    - fixtures/scrypath_fixtures/lib/scrypath_fixtures/logistify.ex
    - fixtures/scrypath_fixtures/lib/scrypath_fixtures/scenarios.ex
    - scrypath_ops/lib/scrypath_ops_web/components/search_health.ex
    - scrypath_ops/test/support/copy_surfaces.ex
    - scrypath_ops/test/support/copy_rules.json

key-decisions:
  - "list_sync_tasks/2 and list_index_tasks/2 read through the same four windows and return the tasks newest first by uid"
  - "Reindex visibility calls list_index_tasks/2 with a task_history_limit of 1, so it ignores the caller's limit and reports nothing as cut"
  - "mix scrypath.reconcile keeps the label Failed work count: and prints Failed work: N+ only when a failed list was cut; before this plan that case was an error"
  - "mix scrypath.failed prints the Backend history line every time, like status and reconcile"
  - "Fixture scenario logistify_history_over_limit_f1 became logistify_long_history (steady queue, row Clear), and logistify_unreadable_backend took over its load-error role"

patterns-established:
  - "A screen is shown to ignore a flag by rendering the same data with and without it and comparing the HTML"

requirements-completed: [PATH-01, PATH-05, FLOW-03]

coverage:
  - id: D1
    description: "With 1,200 succeeded tasks and one older failure, status, failed work (plain and detailed) and reconcile return ok and include the failure; status and the detailed result say the history is partial"
    requirement: PATH-05
    verification:
      - kind: integration
        ref: "test/scrypath/live_operator_verification_test.exs#history past 1,000 tasks (keyed Meilisearch 1.15.2)"
        status: pass
      - kind: unit
        ref: "test/scrypath/operator/{status,failed_work,reconcile}_test.exs#history past 1,000 tasks"
        status: pass
    human_judgment: false
  - id: D2
    description: "Four windows in the fixed order, newest N each, deduplicated with the later window winning; cancelled tasks cannot hide a failure; the index swap type is not requested; a status outside a window is dropped"
    requirement: PATH-05
    verification:
      - kind: unit
        ref: "test/scrypath/meilisearch/tasks_test.exs#history windows"
        status: pass
    human_judgment: false
  - id: D3
    description: "A list that was cut is named even when it ended up empty, and cancelled tasks never count toward the failed-work list"
    requirement: PATH-05
    verification:
      - kind: unit
        ref: "test/scrypath/operator/failed_work_test.exs#a cut failed window is named even when no row is left in the list; status_test.exs#a cut pending window stays named"
        status: pass
    human_judgment: false
  - id: D4
    description: "A key scoped to other indexes gets task_history_not_visible from all three calls, never an empty history; a key that includes the index reads it"
    requirement: PATH-05
    verification:
      - kind: integration
        ref: "test/scrypath/live_operator_verification_test.exs#a key scoped to other indexes gets an error, never an empty history"
        status: pass
    human_judgment: false
  - id: D5
    description: "Mix status, failed and reconcile print whether the backend history is complete or partial, mark a cut count with a plus, carry a backend object in JSON and explain the hidden-history error"
    requirement: PATH-05
    verification:
      - kind: unit
        ref: "test/scrypath/mix_tasks/operator_tasks_test.exs#task history in Mix output"
        status: pass
    human_judgment: false
  - id: D6
    description: "Both operator guides explain partial history, the new error and the upgrade from 0.3.21 or earlier"
    requirement: PATH-05
    verification:
      - kind: unit
        ref: "test/scrypath/docs_contract_test.exs#the operator guides bound a partial task history and own its upgrade note"
        status: pass
    human_judgment: false
  - id: D7
    description: "The fixtures fake filters by statuses before total; the long-history scenario answers ok and partial; the unreadable-backend scenario carries the load-error stories and tests"
    requirement: FLOW-03
    verification:
      - kind: integration
        ref: "scrypath_ops/test/scrypath_ops/fixtures_round_trip_test.exs, fixtures_check_test.exs, fixtures_tracer_test.exs"
        status: pass
    human_judgment: false
  - id: D8
    description: "No ScrypathOps screen crashes on hidden history or warns about partial history; Search health explains the hidden-history state and the copy rules scan it (rendered HTML only; not looked at in a browser)"
    requirement: PATH-05
    verification:
      - kind: automated_ui
        ref: "scrypath_ops LiveView tests for posture, control room, failed sync and sync drift; catalog_contract_test.exs"
        status: pass
      - kind: automated_ui
        ref: "scrypath_ops/test/scrypath_ops_web/copy_rules_contract_test.exs (state posture.history_not_visible)"
        status: pass
    human_judgment: false
  - id: D9
    description: "Red-to-green record for 199-03: 29 rows on one test-only commit, each with its fix commit"
    requirement: PATH-01
    verification:
      - kind: other
        ref: "git merge-base --is-ancestor 9d8c20ae2b d107222d86; git merge-base --is-ancestor 9d8c20ae2b 812097eb35 (both exit 0); red check R3 exit 0"
        status: pass
    human_judgment: false

duration: 59min
completed: 2026-11-30
status: complete
---

# Phase 199 Plan 03: Long task history Summary

**Status, failed work and reconcile now read the newest tasks of each status, succeed past 1,000 tasks, say when the history is partial and refuse to show a hidden history as empty**

## Performance

- **Duration:** about 59 min
- **Started:** 2026-12-01T03:52:59Z
- **Completed:** 2026-12-01T04:52Z
- **Tasks:** 3
- **Files changed:** 44 (records included; this summary and tracking files excluded)

## Accomplishments

- On a live server with one failed task under 1,200 additions, all three calls return ok and include the
  failure. Before, each returned `{:task_history_truncated, _}`.
- A partial history is flagged on `status.backend`, on the detailed failed-work result and in Mix output.
  The plain list carries no flag; an empty plain list still means the failed tasks were read in full.
- A key that cannot see the index's task history gets an error. Before, status showed an empty history.
- The fixtures answer like the server, and every screen renders the new states.

## Task Commits

1. **Task 1 red commit** - `9d8c20ae` (test)
2. **Task 1 tracer: four-window read wired through status** - `d107222d` (fix)
3. **Task 2: failed work, reconcile, Mix wording and docs** - `812097eb` (fix)
4. **Task 3: fixtures and ScrypathOps** - `33255258` (fix)
5. **Credo fix for the new test fake** - `35faec7c` (test)
6. **Guide wording** - `89cb2fe9` (docs)
7. **Fixtures note** - `2f768709` (docs)
8. **Findings and CI timing** - `cd83e9c8` (docs)
9. **Records** - `37a4589a` (docs)

Nothing was pushed. The single PR opens in 199-05.

## Red evidence and TDD

[199-REPRO.md](199-REPRO.md) holds the rows. The plan's red check R3 swapped `lib/` back to `9d8c20ae` on the
committed tracer head: 108 tests, 29 assertion failures, no compile error, `lib/` restored. Of the 29 rows,
19 are reproduced defects and 10 are absent features. Three tests pass on the unfixed code and are listed as
guards or negative controls. `workflow.tdd_mode` is off, so the machine RED classifier was not run (it has no
ExUnit adapter). Task 2 (`tdd="true"`) has its tests in the red commit and turned green in `812097eb`.

Tracer gate after Task 1 (interactive, end-of-phase, automated verify only): passed on the committed tree.

A throwaway check read the history 3,000 times with a limit of 1 while tasks were being added to fresh
indexes: no hidden-history error, and no read came back empty after the first task had been seen. It is not
committed and proves only that run.

## For the milestone-end review

Checked in rendered HTML by tests; nobody looked at these in a browser.

| Where | Change |
|---|---|
| Story `areas/health_schema_row` | `logistify_history_over_limit_f1_not_checked` is now `logistify_unreadable_backend_not_checked`; new `logistify_long_history_partial` (row reads Clear, no warning) |
| Story `areas/health_verdict` | `logistify_history_over_limit_f1` is now `logistify_unreadable_backend` |
| Story `areas/failed_summary` | `logistify_history_over_limit_f1_load_error` is now `logistify_unreadable_backend_load_error` |
| Search health, row error | New sentence: "This key cannot read the index's task history." It replaces the sentence about the history limit |
| Search health, long history | Reads as a history read in full: no warning word or extra text |
| Failed sync, Sync and index, Control room | Hidden history renders as an incomplete check; the first two show the raw error (finding N5) |

Also moved to the unreadable-backend scenario: the copy-rules screen state `failed_sync.scoped_load_error` (its two copy
rules are unchanged), the load-error cases in the fixtures round-trip, fixtures check and tracer tests, and
the Failed sync and Search health seam tests.

## Lanes run

| Lane | Head | Result |
|---|---|---|
| `mix format --check-formatted` (root and `scrypath_ops`) | `33255258` | pass |
| `mix test test/scrypath/operator test/scrypath/meilisearch test/scrypath/mix_tasks` | `33255258` | 198 tests, 0 failures (1 excluded) |
| seven focused `scrypath_ops` files (`PGPORT=5434`) | `33255258` | 264 tests, 0 failures |
| keyed `live_operator_verification_test.exs` | `33255258` | 7 tests, 0 failures; no authentication or truncation error in the output |
| keyed `mix verify.backend` with Postgres | `33255258` | pass: live files 6, 7, 1, 1 and 10 tests; Postgres 1 property and 15 tests, plus 5 |
| `PGPORT=5434 mix verify.ops_ui` | started on `33255258` | pass: dependency boundary 3 tests; ScrypathOps 2 doctests and 839 tests, 0 failures. `35faec7c` and `89cb2fe9` were committed while it ran; they change a root test support file and two guides |
| nine focused `scrypath_ops` files, again | `2f768709` | 336 tests, 0 failures |
| keyed `mix verify.backend` with Postgres, again | `2f768709` | pass: live files 6, 7, 1, 1 and 10 tests; Postgres 1 property and 15 tests, plus 5 |
| docs contract, README contract and `test/release` | `2f768709` | 288 tests, 0 failures (3 excluded) |
| `mix verify.package` | `2f768709` | 146 tests, 0 failures |
| `MIX_ENV=test mix dialyzer` | `2f768709` | 0 errors |
| `mix verify.core --exclude integration --exclude docs_contract` | `2f768709` | pass: 6 properties, 1475 tests, 0 failures (130 excluded); docs and the build without Oban |
| dependency, protected-file and home-path guards | `37a4589a` | pass: no `mix.exs` or lock file changed, none of the three protected config files committed, no home path in the diff or messages, no file deleted |

Not run in this plan, so not claimed:

- `scripts/ci/pre_push.sh`, `mix verify.repository_contracts` and `mix verify.ecommerce_mounted`: 199-05.
- `mix verify.phoenix_example`: not in this plan's list. Its smoke test calls `list_sync_tasks/2`, which
  still returns the tasks; it was not run.
- Hosted CI: nothing was pushed.

## Known limits

- The plain `failed_sync_work/2` list carries no flag (Criterion 5 reading).
- `mix scrypath.reconcile` can print `Failed work: N+` when only older cancelled tasks were left out. The
  report has no field that tells the two cases apart, and the plan adds none. N is then the full count.
- A key limited to exact index names makes reconcile fail once `<index>__reindex` has history (finding N4).
- One call makes four task requests (reconcile makes twelve). Slow links were not measured.
- Live proofs ran against Meilisearch 1.15.2 only.
- Reconcile now succeeds past 1,000 tasks, so the old error no longer blocks a second promotion by accident.
  D-34 (199-04) must ship in the same PR; the branch stays unpushed.

## Docker cleanup

`p199-meili`, the `p199` compose Postgres, its volumes and network were removed;
`docker ps -a --filter name=p199 -q` prints nothing, and no unused volume created today after the services
started was left behind. No other project's resource was touched.

```
TYPE            TOTAL     ACTIVE    SIZE      RECLAIMABLE
Images          252       49        102.1GB   57.09GB (55%)
Containers      59        11        7.833GB   7.095GB (90%)
Local Volumes   211       77        41.78GB   16.62GB (39%)
Build Cache     245       0         29.44GB   20.93GB
```

## Decisions Made

See `key-decisions`. The decisions of record are D-01, D-27 to D-33 in [199-CONTEXT.md](199-CONTEXT.md).

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 3 - Blocking] One live assertion moved from the red commit to Task 2**
- **Found during:** Task 1
- **Issue:** Task 1's verify runs the whole live describe after changing only `tasks.ex` and `status.ex`. The
  detailed failed-work `backend` assertion needs Task 2's struct.
- **Fix:** The red commit's live test asserts the detailed call's rows only; `812097eb` adds the flag
  assertion. Its red evidence is in `failed_work_test.exs`.
- **Committed in:** `812097eb`

**2. [Rule 3 - Blocking] Files outside the plan's list**
- **Found during:** Tasks 1 to 3
- **Issue:** The integration helper's body-taking request was private. The history limit and the backend map
  reach Mix output only through the three Mix task modules. D-33 asks every screen to handle the new error,
  and two screens' test files were not listed.
- **Fix:** Added `submit_task!/2` and `await_finished_task!/2` to `test/support/meilisearch_integration.ex`
  and the shared fake `test/support/meilisearch_task_history.ex`; edited `scrypath.status`, `scrypath.failed`
  and `scrypath.reconcile`; added one case each to the Control room and Sync and index tests.
- **Committed in:** `9d8c20ae`, `812097eb`, `33255258`

**3. [Rule 1 - Bug] A cut queue list did not mark the failed-work count**
- **Found during:** Task 2
- **Issue:** `Failed work: N` had no plus when a failed or retrying Oban list was cut (D-25 asks for `500+`).
- **Fix:** The count carries a plus when any list that feeds it was cut. No test covers the queue case alone.
- **Committed in:** `812097eb`

**4. [Rule 3 - Blocking] The new test fake failed strict Credo**
- **Found during:** plan-level gates, running `mix credo --strict` ahead of `verify.core`
- **Issue:** `test/support/meilisearch_task_history.ex`, added in the red commit, chained three filters.
- **Fix:** One filter over the same three conditions.
- **Committed in:** `35faec7c`

**5. [Rule 1 - Bug, introduced here] Two doc sentences said more than the code does**
- **Found during:** proofreading after Task 3
- **Issue:** The guides said every task was read, but status and failed work read document additions and
  deletions only. The fixtures README said finding F4 was still open, and 199-01 fixed it.
- **Fix:** Corrected both, and made the reconcile `Failed work: N+` sentence name the lists that set it.
- **Committed in:** `89cb2fe9`, `2f768709`

---

**Total deviations:** 5 (3 blocking, 2 bugs, one of them introduced here). **Impact on plan:** no scope change and no check weakened.

## Issues Encountered

- `mix verify.ops_ui` took about 15 minutes locally, 763 s of it the cold dependency-boundary test, on a
  machine busy with other builds (hosted: 386 to 419 s). The time is recorded in
  [CI-EFFICIENCY.md](../../reference/CI-EFFICIENCY.md). It logged `too many clients already` from the local
  Postgres again, as in 199-01 and 199-02, and passed. The `start_async` assigns warning from
  `sync_drift_live.ex` also appeared again; this plan does not edit that file.
- The red commit's task fake failed strict Credo. Running `mix credo --strict` before the first fix commit
  would have caught it earlier; the red check runs only the six test files.

## Known Stubs

None.

## User Setup Required

None.

## Next Phase Readiness

- Ready for 199-04. `read_history/3` returns `%{tasks, cut_windows}`; reconcile reads the prepared target
  with one task per status. Each head is the newest by uid, so D-35's "enqueued at or after createdAt" rule
  can be applied to those heads without reading more.
- Open for the maintainer from 199-02 (finding N2): should 199-04 block promotion while the Oban queue was
  not read? Not changed here.
- Findings N4 and N5 are recorded in [199-FINDINGS.md](199-FINDINGS.md).
- Release point 1 still needs the maintainer's explicit yes (199-05). `PATH-01` and `FLOW-03` span later
  plans.

## Self-Check: PASSED

`test/support/meilisearch_task_history.ex` exists; the nine commits are ancestors of `HEAD`; `199-REPRO.md`
holds 29 rows for 199-03, each with a red and a fix commit that `git merge-base --is-ancestor` accepts; the
acceptance searches of all three tasks give their expected counts.

---
*Phase: 199-documented-path-works*
*Completed: 2026-11-30*
