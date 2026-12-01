---
phase: 199-documented-path-works
plan: 04
subsystem: library
tags: [elixir, meilisearch, reindex, primary-key, reconcile, liveview, copy-rules, exunit, release-notes]

requires:
  - phase: 199-documented-path-works
    provides: "199-03's branch head, read_history/3, apply_settings/2 and ensure_live_index/3 from 199-01, the queue observation from 199-02"
provides:
  - "Every document write sends the schema's document_id as primaryKey"
  - "Managed reindex creates a missing live index, and removes an older leftover prepared index through a claim"
  - "Client.delete_index/2, Scrypath.Meilisearch.get_index/2 and delete_index/2 (@doc false), IndexManagement.not_newer?/2"
  - "Reconcile: cutover by index age, task state per index incarnation, no reindex recommendation"
  - "ScrypathOps blocks promoting an index that is not newer than live, and promotion while the Oban queue is unread"
  - "199-RELEASE-NOTES.md, 199-hex-smoke.exs, completed findings and upgrade notes"
affects: [199-05, phase-200-walk, phase-201-testing-guide, milestone-end-review]

actuals:
  tokens: 45087
  tasks: 4
  commits: 10

commits: 10
plan_head_before: 3f89b38a322f5112a0dc60c603eddd01bd45f3f4
plan_head_after: 4771b7aeb62789f69f9a1a3bdc18ff6cba4e1b2d

tech-stack:
  added: []
  patterns:
    - "A delete the server cannot condition goes through a claim index only one run can create"
    - "An index is identified by name and createdAt; history older than createdAt does not describe it"
    - "One stateful index stand-in (test/support/stateful_index_client.ex) for tests where what the server holds between requests matters"

key-files:
  created:
    - test/support/stateful_index_client.ex
    - test/scrypath/reindex_live_test.exs
    - .planning/phases/199-documented-path-works/199-RELEASE-NOTES.md
    - .planning/phases/199-documented-path-works/199-hex-smoke.exs
  modified:
    - lib/scrypath/reindex.ex
    - lib/scrypath/meilisearch/client.ex
    - lib/scrypath/meilisearch.ex
    - lib/scrypath/meilisearch/index_management.ex
    - lib/scrypath/operator/reconcile.ex
    - scrypath_ops/lib/scrypath_ops/promotion_eligibility.ex
    - scrypath_ops/lib/scrypath_ops_web/live/sync_drift_live.ex
    - scrypath_ops/lib/scrypath_ops_web/live/help_live.ex
    - fixtures/scrypath_fixtures/lib/scrypath_fixtures/fake_meilisearch_client.ex
    - examples/scrypath_ecommerce/lib/scrypath_ecommerce/e2e_recovery.ex
    - guides/drift-recovery.md
    - guides/operator-mix-tasks.md

key-decisions:
  - "target_index: equal to the default <live>__reindex name counts as the default name; any other name is never deleted"
  - "A cancelled delete task releases the claim like a failed one; an HTTP or transport error on the delete keeps it"
  - "The document write joins adopter req_options params itself, so map or string-keyed params do not raise beside primaryKey"
  - "The queue-unread promotion copy says pending, not queued, because the copy rule and glossary require it"
  - "A key limited to specific indexes cannot read a swap task (finding N6): not fixed, stated in the guides and release notes"

requirements-completed: [PATH-01, PATH-06, PATH-07, PATH-08, FLOW-02, FLOW-03]

coverage:
  - id: D1
    description: "Every upsert names the document id as primary key, and adopter request params are kept"
    requirement: PATH-07
    verification:
      - kind: unit
        ref: "test/scrypath/meilisearch_test.exs#the primary key on document writes"
        status: pass
      - kind: integration
        ref: "test/scrypath/reindex_live_test.exs#fresh install (keyed Meilisearch 1.15.2)"
        status: pass
    human_judgment: false
  - id: D2
    description: "A first managed reindex with no live index succeeds, and a second one succeeds"
    requirement: PATH-08
    verification:
      - kind: unit
        ref: "test/scrypath/reindex_test.exs#first and repeated managed reindex"
        status: pass
      - kind: integration
        ref: "test/scrypath/reindex_live_test.exs#repeat reindex"
        status: pass
    human_judgment: false
  - id: D3
    description: "Only an older default-named leftover is deleted, through a claim; stale reads, held claims and unreadable ages delete nothing"
    requirement: PATH-08
    verification:
      - kind: unit
        ref: "test/scrypath/reindex_test.exs#concurrent rebuild guard, leftover refusals, claim release"
        status: pass
      - kind: other
        ref: "race check: the two guard cases fail against the plain check-then-delete commit a5a979d415"
        status: pass
    human_judgment: false
  - id: D4
    description: "Reconcile reports cutover by index age, scopes task state to the index that holds the name and never recommends a reindex"
    requirement: PATH-06
    verification:
      - kind: unit
        ref: "test/scrypath/operator/reconcile_test.exs, test/scrypath/mix_tasks/operator_tasks_test.exs"
        status: pass
      - kind: integration
        ref: "test/scrypath/reindex_live_test.exs#cutover by index age"
        status: pass
    human_judgment: false
  - id: D5
    description: "ScrypathOps blocks promoting an index that is not newer than live, and promotion while the Oban queue is unread, with the approved copy (rendered HTML only; not looked at in a browser)"
    requirement: PATH-06
    verification:
      - kind: unit
        ref: "scrypath_ops/test/scrypath_ops/promotion_eligibility_test.exs"
        status: pass
      - kind: automated_ui
        ref: "scrypath_ops sync_drift_live_test.exs and copy_rules_contract_test.exs"
        status: pass
    human_judgment: false
  - id: D6
    description: "Upgrade notes, guides, findings, release notes draft and project claims"
    requirement: PATH-01
    verification:
      - kind: unit
        ref: "test/scrypath/docs_contract_test.exs and test/release (268 tests); release notes marker check"
        status: pass
    human_judgment: false
  - id: D7
    description: "Keyed install smoke that runs the golden path read from the installed package"
    verification:
      - kind: integration
        ref: "199-hex-smoke.exs with SMOKE_SCRYPATH=path:. (ordered ids [4, 1, 2], sync_status ok); a wrong key exits 1"
        status: pass
    human_judgment: false
  - id: D8
    description: "Red-to-green record for 199-04: 38 rows, each red commit an ancestor of its fix commit"
    requirement: PATH-01
    verification:
      - kind: other
        ref: "git merge-base --is-ancestor over every 04- row in 199-REPRO.md"
        status: pass
    human_judgment: false

duration: 48min
completed: 2026-12-01
status: complete
---

# Phase 199 Plan 04: Reindex, promotion and primary key Summary

**Managed reindex now works on a fresh install and a second time, every write names the document id as primary key, and neither reconcile nor ScrypathOps offers to put older data back**

## Performance

- **Duration:** about 48 min
- **Started:** 2026-12-01T04:55:25Z
- **Completed:** 2026-12-01T05:43Z
- **Tasks:** 4
- **Files changed:** 45 (records included; this summary and tracking files excluded)

## Accomplishments

- On a keyed server, a schema with `id` and `tenant_id` syncs its first record and a slug-keyed schema keeps
  two records. Before, the first failed and the second merged them.
- A first reindex with no live index and a second reindex both succeed. An older leftover is deleted only
  through a claim and only when it is not newer than live.
- Reconcile reports a swapped prepared index as `cutover: :completed`, ignores task history older than the
  index, and never recommends a reindex.
- ScrypathOps blocks promoting old data back, and promotion while the Oban queue was not read.
- Release notes draft, upgrade notes, findings and the install smoke are ready for 199-05.

## Task Commits

1. **Task 1 red commit** - `a3a687ad` (test)
2. **Task 1 tracer: primary key and first reindex** - `ac02c810` (fix)
3. **Task 2: plain check-then-delete, race evidence only** - `a5a979d4` (refactor)
4. **Task 2: claim before delete** - `cdc9e2e7` (fix)
5. **One clause for the shared age rule** - `6a4ff088` (refactor)
6. **Task 3: reconcile by index age and the promotion block** - `46b8dfed` (fix)
7. **Task 4: notes, findings, release draft, smoke** - `58a551ff` (docs)
8. **Two more keyed live cases** - `e1f7b9ae` (test)
9. **Guide wording** - `5ee52f24` (docs)
10. **Evidence record and timings** - `4771b7ae` (docs)

Nothing was pushed. The single PR opens in 199-05.

## Red evidence and TDD

[199-REPRO.md](199-REPRO.md) holds the rows. The plan's red check swapped `lib/` back to `a3a687ad` on the
committed tracer head: 123 root tests with 32 assertion failures and 22 ScrypathOps tests with 4, no compile
error, `lib/` restored. The two race cases pass on the old code; they failed (2 of 2) against the committed
plain version `a5a979d4`, and pass with the claim. Reds marked "absent feature" in the record are not counted
as reproductions. `workflow.tdd_mode` is off, so the machine RED classifier was not run (no ExUnit adapter).

Tracer gate after Task 1 (interactive, end-of-phase, automated verify only): both commands re-run on the
committed tree and passed.

## For the maintainer

1. **A key limited to specific indexes cannot confirm a swap (finding N6, not introduced here, not fixed).**
   Meilisearch 1.15.2 accepts the swap and answers `task_not_found` for it, even for a `<live>*` pattern.
   `reindex/2` with cutover then reports an error although the swap ran. The guides and release notes say to
   use a key whose index list is `*`. Fixing it needs another way to confirm a swap, which needs a scope yes;
   best decided before release point 1.
2. **Where the new queue block stops a working setup (D-54, accepted cost, now concrete).** With
   `sync_mode: :oban`, promotion stays blocked on any engine other than Basic or Lite (Oban Pro's engine,
   MySQL) and where ScrypathOps runs without that Oban instance. Only the `:oban_inspector` option unblocks
   it, and no guide documents it. Not tried against Pro or MySQL. The demo app sets an inspector.
3. **Other recorded, unfixed:** `req_options: [params: ...]` crashes task history reads (N7, older than this
   plan); a refused rebuild can make a good prepared index read `:failed` (N8); the help screen still says
   promotion is blocked while a reindex runs, which the open hazard shows is not always true (N13).

## For the milestone-end review

Checked in rendered HTML by tests; nobody looked at these in a browser.

| Where | Change |
|---|---|
| Sync and index, promotion notice | "Prepare a new index first; this one is not newer than the live index." |
| Sync and index, Reindexing text | "This index holds the previous data. Promoting it would put that data back." This is also what shows after a successful promotion |
| Sync and index, promotion notice | "Check that ScrypathOps can read the Oban queue; pending and failed sync jobs are unknown." |
| Help, Zero-downtime reindexing | Added: "Promote only after your reindex call has returned." |

## Lanes run

| Lane | Head | Result |
|---|---|---|
| Task verify commands (all nine in the plan) | each on its task's tree | pass |
| keyed `mix verify.backend` with Postgres | `58a551ff` and `5ee52f24` | pass: every live file (`reindex_live_test` 8, then 10 tests) and Postgres 1 property and 15 tests, plus 5 |
| `PGPORT=5434 mix verify.ops_ui` | `58a551ff` | pass: boundary 3 tests; ScrypathOps 2 doctests and 848 tests, 0 failures; 345 s |
| `mix verify.core --exclude integration --exclude docs_contract` | `58a551ff` | pass: 6 properties, 1513 tests, 0 failures (139 excluded); docs and the build without Oban; 482 s |
| `mix verify.package` | `58a551ff` and `5ee52f24` | pass: 147 tests |
| `mix credo --strict` | `5ee52f24` tree | pass |
| `MIX_ENV=test mix dialyzer` | `58a551ff` | 0 errors (no `lib/` change after it) |
| demo app `mix test`, warnings-as-errors compile | tree of `46b8dfed` | pass: 43 tests, with the server key set in the test VM. Without it 5 tests fail with HTTP 401, because the demo config carries no key |
| `node scripts/ci/ui_literal_policy.cjs` | `58a551ff` tree | exit 0 |
| branch guard (home paths, account name, protected files) | `4771b7ae` | pass; no `mix.exs` or lock file changed, no file deleted |

A throwaway run against the keyed server showed the demo swap fixture replaces the older target after a
promotion. Another showed what each limited key does on a rerun: a `<live>*` key cleans up, exact names
refuse as before, a key without `indexes.delete` gets 403 and leaves a claim.

Not run in this plan, so not claimed:

- `scripts/ci/pre_push.sh`, `mix verify.repository_contracts` and its Node half,
  `mix verify.ecommerce_mounted`, `mix verify.phoenix_example`: the first three are 199-05's mirror. The
  changed demo files are inputs of the mounted lane, so it is the one that exercises them in a browser.
- Hosted CI: nothing was pushed.
- A published package: the smoke ran against this checkout only.

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 1 - Bug this change would have introduced] Adopter request params beside `primaryKey`**
- **Found during:** Task 1. `Req` joins params with `Keyword.merge/2`, so a map or string-keyed
  `req_options[:params]`, which worked on writes before, would have raised.
- **Fix:** the write joins them itself; the document id wins over an adopter `primaryKey`. Committed in
  `ac02c810`.

**2. [Rule 3 - Blocking] `delete_index` delegator moved from Task 1 to Task 2**
- It would have pointed at a client function the plan adds in the plain commit. `a5a979d4`.

**3. [Rule 1] Age rule written as two clauses**
- Task 2's acceptance search asks for one `def not_newer?(`. Merged after the Task 2 checks. `6a4ff088`.

**4. [Rule 3 - Blocking] Files outside the plan's list**
- `test/support/meilisearch_integration.ex` (list and delete indexes), `meilisearch_task_history.ex`
  (`get_index/2`) and `live_operator_verification_test.exs`, whose setup had no live index and therefore
  reads as unobserved under D-34; it now creates one first. `a3a687ad`. The CI ledger row got new timings.

**5. [Rule 2] Tests beyond the plan's list**
- Claim release on a failed, already-gone, unanswered and undeletable delete; a live index created by another
  writer; `cutover?: false`; a live D-35 case (`a3a687ad`). Two must-have edges had no live case (keyless
  empty index, later record first); added after the lanes with a failing run on an extracted copy of the red
  commit (`e1f7b9ae`).

**6. [Rule 2 - Truthfulness] Key scope for swaps in the guides and release notes**
- The planned key list alone would have been misleading (finding N6). `58a551ff`.

**Process notes:** the fix was drafted in the working tree to check the new tests before the red commit, then
removed; the red evidence was taken on committed trees. The D-54 and N4 operator guide text landed with Task 4,
not Task 3. One long draft test run of this plan was stopped and its leftover process ended.

---

**Total deviations:** 6 (2 bugs, 2 blocking, 2 missing coverage or claims). **Impact on plan:** no scope change
and no check weakened.

## Issues Encountered

- `mix verify.ops_ui` logged `too many clients already` from the local Postgres again and passed.
- The `start_async` assigns warning from `sync_drift_live.ex` appeared again; the line it names predates this
  plan.

## Known Stubs

None.

## User Setup Required

None.

## Docker cleanup

`p199-meili`, the `p199` compose Postgres, its volume and network were removed;
`docker ps -a --filter name=p199 -q` prints nothing and no volume created since the services started is left.
Other projects' resources changed during the run; no command of this plan targeted them.

```
TYPE            TOTAL     ACTIVE    SIZE      RECLAIMABLE
Images          251       48        102GB     57.09GB (55%)
Containers      58        10        7.096GB   7.095GB (99%)
Local Volumes   210       76        41.73GB   16.62GB (39%)
Build Cache     245       0         29.44GB   20.93GB
```

## Next Phase Readiness

- Ready for 199-05: release notes draft, upgrade notes and `199-hex-smoke.exs` are committed. It starts its
  own services.
- `.planning/PROJECT.md` says Phase 199 is merged to `main`. That becomes true only when 199-05 merges the PR.
- Release point 1 still needs the maintainer's explicit yes. Finding N6 is worth deciding before it.

## Self-Check: PASSED

The four created files exist; the ten commits are ancestors of `HEAD`; the acceptance searches of all four
tasks give their expected counts; every 04- row of `199-REPRO.md` has a red and a fix commit that
`git merge-base --is-ancestor` accepts.

---
*Phase: 199-documented-path-works*
*Completed: 2026-12-01*

## Addendum: D-55

Added on 2026-12-01, after the sections above, on the maintainer's decision D-55. Where they say promotion
stays blocked on an unsupported Oban engine, this replaces them. The frontmatter counts cover the first run
of the plan only.

**Changed.** When the queue was not read because the engine is not supported
(`not_observed_reason: :unsupported_engine`), ScrypathOps promotion stays available. The promotion notice is a
warning, "Promotion available, queue not checked", with "Scrypath doesn't read this Oban engine, so pending
and failed sync jobs are unknown. Check your Oban jobs before you promote." The other blocks still apply, and
every other unread reason except `:sync_mode` still blocks. Help, both guides, the release notes draft,
finding N2 and `.planning/PROJECT.md` say the same. `evaluate/1` returns the same shapes as before.

**Commits.** `080aa16fa5` (failing tests), `343ab47d74` (fix), then the docs commit holding this addendum.
Rows 04-39 to 04-43 and check R6 in [199-REPRO.md](199-REPRO.md): 88 tests, 5 assertion failures on the red
tree.

**Not proven.** No Oban Pro engine and no MySQL server was tried: the screen tests use a stand-in `Oban`
module that reports `Oban.Engines.Dolphin`. The new notice and help text were checked in rendered HTML only,
not in a browser. Nothing was pushed.

**For the milestone-end review.**

| Where | Change |
|---|---|
| Sync and index, promotion notice on an unsupported engine | New warning state (title and text above); the promote button is enabled |
| Help, Zero-downtime reindexing | New paragraph on the unread-queue block and its exception; "while sync work is pending or failed" became "while the checks find sync work pending or failed" |

**Lanes on `822acaeeb4`.**

| Lane | Result |
|---|---|
| `mix format --check-formatted`, root and `scrypath_ops` | pass |
| ScrypathOps promotion eligibility, sync drift, shell contract, a11y contract and copy rules files | 136 tests, 0 failures |
| `mix test test/release test/scrypath/docs_contract_test.exs` | 268 tests, 0 failures (3 excluded) |
| `PGPORT=5434 mix verify.ops_ui` | pass: dependency boundary 3 tests; ScrypathOps 2 doctests and 855 tests, 0 failures; 222 s; the local Postgres logged `too many clients already` again |
| `node scripts/ci/ui_literal_policy.cjs` | exit 0 |
| branch guard (home paths, account name, protected files) | pass |

Not rerun for this change, so not claimed for it: keyed `mix verify.backend`, `mix verify.core`,
`mix verify.package` (two guides changed), credo, dialyzer, the mounted lane and hosted CI. 199-05's mirror is
next. The task-scoped Postgres container and network were removed; no volume was left.

**Open, not changed here.**

- The confirmation dialog does not repeat the warning. The notice stays on the page behind it.
- Help still says promotion stays blocked while the reindex is still running (finding N13, the open hazard).
- The changelog upgrade notes and drift recovery open with "no longer promotes old data back". That covers the
  index age rule only; promoting during a running reindex is still not blocked, and neither text says so.

