---
phase: 199-documented-path-works
plan: 01
subsystem: library
tags: [elixir, meilisearch, index-settings, guides, exunit, contract-tests]

requires:
  - phase: 199-documented-path-works
    provides: discuss decisions D-07 to D-17, D-38, D-42 to D-49 and the research notes
provides:
  - "Public Scrypath.apply_settings/2: creates a missing live index keyed on document_id, applies the resolved settings and waits"
  - "Declared sortable: fields in the settings payload; set-aware, atom-insensitive settings drift"
  - "Golden path that runs live from its own fences; sibling guides, README and Phoenix example held to it"
  - "Scrypath.TestSupport.Guides (fences/3, fence!/3, rename/2, compile!/2) for Phase 201"
  - "Guards: integration files must be in a curated list; every mix scrypath task named in shipped text must exist"
affects: [199-02, 199-04, 199-05, phase-200-walk, phase-201-testing-guide]

actuals:
  tokens: 35584
  tasks: 4
  commits: 5

commits: 5
plan_head_before: d419989d16b38cc8b9cd321b305fe7a482ac388d
plan_head_after: 7a2f2935d265eb81e8ae224c885922b59ad4b088

tech-stack:
  added: []
  patterns:
    - "Guide proof: tests extract a guide's own fences and run them, with a closed harness list and planted mutations that first assert the source changed"
    - "Server-shaped fakes: the applied side of a drift test is written by hand as Meilisearch returns it, never echoed from the declared side"

key-files:
  created:
    - test/support/guides.ex
    - test/support/guide_release_eval.exs
    - test/scrypath/guide_path_live_test.exs
    - test/scrypath/apply_settings_test.exs
    - test/release/guide_path_contract_test.exs
    - test/release/mix_task_reference_contract_test.exs
    - test/release/integration_list_contract_test.exs
    - .planning/phases/199-documented-path-works/199-REPRO.md
    - .planning/phases/199-documented-path-works/199-FINDINGS.md
  modified:
    - lib/scrypath.ex
    - lib/scrypath/config.ex
    - lib/scrypath/meilisearch/index_management.ex
    - lib/scrypath/meilisearch/settings.ex
    - lib/scrypath/operator/index_contract_drift.ex
    - lib/mix/tasks/scrypath.settings.diff.ex
    - guides/golden-path.md
    - guides/relevance-tuning.md
    - README.md

key-decisions:
  - "apply_settings/2 asks whether any source set inline_timeout before resolving config (Config.put_unless_configured/3), then defaults to 60,000 ms per task"
  - "IndexManagement.ensure_live_index/3 returns {:ok, :present} or the create result carrying the task, for 199-04 to reuse"
  - "compute_drift/2 reports normalized (string) keys and values; only the five server-side set keys ignore order and duplicates"
  - "The golden path keeps the publish example and the one search block in separate fences, so the live test can assert the exact id list [4, 1, 2] from the search block"

patterns-established:
  - "A test that calls a function the red tree lacks goes through a small apply/3 helper with a variable argument list, so the red commit compiles and credo stays clean"

requirements-completed: [PATH-01, PATH-02, PATH-03, PATH-06, FLOW-02, FLOW-03]

coverage:
  - id: D1
    description: "Scrypath.apply_settings/2 creates a missing live index keyed on document_id, applies the resolved settings, waits, is safe to rerun and passes errors through"
    requirement: PATH-02
    verification:
      - kind: unit
        ref: "test/scrypath/apply_settings_test.exs (10 tests)"
        status: pass
      - kind: integration
        ref: "test/scrypath/guide_path_live_test.exs#apply_settings/2 against a keyed server"
        status: pass
    human_judgment: false
  - id: D2
    description: "The golden path runs from its own fences against a keyed server and returns [4, 1, 2]; the three planted failures fail as described; a scoped key with the eight documented actions is enough"
    requirement: PATH-02
    verification:
      - kind: integration
        ref: "test/scrypath/guide_path_live_test.exs (10 tests, keyed Meilisearch 1.15)"
        status: pass
    human_judgment: false
  - id: D3
    description: "The documented release command shape applies settings in a mix run --no-start subprocess (a real release was not built)"
    requirement: PATH-02
    verification:
      - kind: integration
        ref: "test/scrypath/guide_path_live_test.exs#release eval shape (D-08)"
        status: pass
    human_judgment: false
  - id: D4
    description: "Sibling guides, README and Phoenix example match the golden path; web-example fences pass the published filter, newest-first sort, default q and no-preload checks on parsed code only (runtime not claimed, see 199-FINDINGS.md)"
    requirement: PATH-02
    verification:
      - kind: unit
        ref: "mix test test/release test/scrypath/docs_contract_test.exs test/scrypath/readme_contract_test.exs (green on ba57746d21)"
        status: pass
    human_judgment: false
  - id: D5
    description: "Declared sortable: fields are sent; sortable attributes and stop words compare as sets and atoms equal strings; contract drift reads the resolved wire; the upgrade note is pinned"
    requirement: PATH-03
    verification:
      - kind: unit
        ref: "test/scrypath/meilisearch/settings_test.exs, operator/index_contract_drift_test.exs, reindex_test.exs"
        status: pass
      - kind: integration
        ref: "test/scrypath/live_meilisearch_verification_test.exs#declared sortables and server-ordered settings"
        status: pass
    human_judgment: false
  - id: D6
    description: "The settings diff message names Scrypath.apply_settings/2 and the drift guide, and every mix scrypath task named in lib/, guides/ and docs/ ships (lead 4)"
    requirement: PATH-06
    verification:
      - kind: unit
        ref: "test/release/mix_task_reference_contract_test.exs, test/mix/tasks/scrypath_settings_diff_test.exs"
        status: pass
    human_judgment: false
  - id: D7
    description: "A test file tagged :integration or :postgres that is in no curated list and no reasoned allowlist entry fails the core lane"
    verification:
      - kind: unit
        ref: "test/release/integration_list_contract_test.exs"
        status: pass
    human_judgment: false
  - id: D8
    description: "Red-to-green record with 36 rows, findings note and keyed mirror ledger row; each fix commit descends from the red commit"
    requirement: PATH-01
    verification:
      - kind: other
        ref: "git merge-base --is-ancestor e1d824696f 13a17e82f4, fc7c3790f7, ba57746d21 (all exit 0)"
        status: pass
    human_judgment: false

duration: 45min
completed: 2026-11-30
status: complete
---

# Phase 199 Plan 01: Documented path Summary

**`Scrypath.apply_settings/2`, declared sortable attributes sent and compared as sets, and a golden path that now runs from its own fences against a keyed Meilisearch**

## Performance

- **Duration:** about 45 min
- **Started:** 2026-12-01T02:01:20Z
- **Completed:** 2026-12-01T02:47Z
- **Tasks:** 4
- **Files changed:** 36 (production commits and records; this summary and tracking files excluded)

## Accomplishments

- New public `Scrypath.apply_settings/2`, proven by a wire-level unit file and a keyed live server.
- `sortable:` now reaches Meilisearch. Sortable attributes, stop words, separator tokens, non-separator
  tokens and the dictionary compare as sets; atom `ranking_rules` no longer fail managed reindex.
- The golden path's fences return the published posts newest first against a keyed server, including
  under a scoped key with exactly the documented actions. Before the fix it stopped at publish
  (`Post.changeset/2` undefined), and its config got HTTP 401.
- Sibling guides, README and the Phoenix example match it; the settings diff message names a call that
  exists.

## Task Commits

1. **Task 1 red commit** - `e1d82469` (test)
2. **Task 1 tracer: `Scrypath.apply_settings/2`** - `13a17e82` (feat)
3. **Task 2: sortable and set comparison** - `fc7c3790` (fix)
4. **Task 3: guides, README, example, diff message** - `ba57746d` (fix)
5. **Task 4: reproduction record, findings, ledger row** - `7a2f2935` (docs)

Nothing was pushed. The single PR opens in 199-05.

## Red evidence and TDD

The red check swaps `lib/` back to `e1d82469` on the committed tree: exit 2, 239 tests, 56 assertion
failures, no compile error. [199-REPRO.md](199-REPRO.md) holds one row per defect and labels guards,
negative controls, absent-feature rows and the planted cases that are not reproductions.
`workflow.tdd_mode` is off, so the machine RED classifier was not run (it has no ExUnit adapter).

To avoid freezing a wrong test into the red commit, the fixes were first written in the working tree and
the tests run green against them. The fixes were then set aside as patches, the test-only commit was made
on unfixed code, and the patches were applied one task at a time. The recorded red results come from
committed trees, not from that prototype.

Tracer gate after Task 1 (interactive, end-of-phase, automated verify only): passed on the committed tree,
using the corrected filter command below.

## Lanes run

Run on `ba57746d` or `7a2f2935` (the latter adds planning files only).

| Lane | Result |
|---|---|
| `mix format --check-formatted` | pass |
| `mix test test/release` | 188 tests, 0 failures (3 excluded) |
| Meilisearch, operator, reindex and apply_settings units | 174 tests, 0 failures (1 excluded) |
| `mix verify.package` (twice, including the final head) | pass, 144 tests |
| `MIX_ENV=test mix docs --warnings-as-errors` | pass; the `apply-index-settings` anchor exists |
| keyed `mix verify.backend` with Postgres | pass: live files 6, 4, 1, 1 and 10 tests; Postgres 1 property and 15 tests |
| `PGPORT=5434 mix verify.ops_ui` | pass: boundary 3 tests; ScrypathOps 2 doctests and 820 tests; 247 s |
| `mix verify.phoenix_example` | pass, 18 tests (unkeyed task-scoped server on port 7702, as the CI job runs it) |
| `mix verify.phoenix_example --package` | pass, 18 tests |
| `scripts/ci/pre_push.sh` | 11 passed |
| `MIX_ENV=test mix dialyzer` | 0 errors |
| dependency and protected-file guards, home-path guard | pass; no `mix.exs` or lock file changed |

Not run in this plan, so not claimed:

- `mix verify.core` on the final head. A full `mix test` ran once on the prototype tree before the
  test-only commit (6 properties, 1476 tests, 0 failures, 44 excluded). The final head differs from that
  tree in test files (one drafted live test removed, one docs pin split in two) and one guide sentence;
  the files affected were rerun afterwards. 199-05 runs the full local mirror before the push.
- `mix verify.repository_contracts` and `mix verify.ecommerce_mounted`: not in this plan's list; 199-05.
- `mix verify.no_optional_deps`: no Oban code changed; 199-02 runs it.
- Hosted CI: nothing was pushed.

## Docker cleanup

`p199-meili`, `p199-meili-open`, the `p199` compose Postgres, its volume and network were removed;
`docker ps -a --filter name=p199 -q` prints nothing. No other project's resource was touched.

```
TYPE            TOTAL     ACTIVE    SIZE      RECLAIMABLE
Images          252       48        102.1GB   57.16GB (56%)
Containers      58        10        7.096GB   7.095GB (99%)
Local Volumes   210       76        41.25GB   16.62GB (40%)
Build Cache     245       0         29.44GB   20.93GB
```

## Decisions Made

- `Config.put_unless_configured/3` asks the same three sources `resolve!/1` merges before the 60,000 ms
  default is added. Per-repo config is found the same way as for sync: only when `repo:` is in the call.
- The live test keeps the plan's closed harness list. It is stated in the file header; no separate test
  asserts that the list is closed (the plan flags that prohibition as unverified).
- Added beyond the listed cases, all red-first or labeled guards: golden-path structure checks in the
  offline contract (key line, one page-1 search block, zero diagnostics, projection, example `Post`), live
  cases for the config's authentication and the publish example, and unit cases for error pass-through and
  repo-level `inline_timeout`.

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 3 - Blocking] The Task 1 green command ran more than its describe block**
- **Found during:** Task 1
- **Issue:** The command passes `--include integration` together with `--only describe:...`. The include
  re-includes every integration test, so all 10 live tests ran and 8 not-yet-fixed ones failed (exit 1).
- **Fix:** Ran the same command without `--include integration` (`SCRYPATH_INTEGRATION=1` already lets the
  tag run): exit 0, 2 tests, 8 excluded. Both results were observed; the check proves what the plan meant.
- **Files modified:** none (noted under G1 in 199-REPRO.md)

**2. [Rule 3 - Blocking] A drafted live test would have broken the Task 2 gate**
- **Found during:** Task 1, before the red commit
- **Issue:** An extra, unplanned test in `live_meilisearch_verification_test.exs` isolating the golden
  path's missing settings step could only pass after Task 3, while Task 2 requires that whole file green.
- **Fix:** Removed it before committing and recorded what it showed (HTTP 400 `invalid_search_filter`) as
  an observation in 199-REPRO.md. The missing step is covered by a docs pin (red) and the planted case.
- **Files modified:** none beyond the red commit's contents

---

**Total deviations:** 2 auto-fixed (2 blocking). **Impact on plan:** no scope change and no check weakened.

## Issues Encountered

- During `verify.ops_ui` the local compose Postgres logged `too many clients already` while the
  ScrypathOps suite ran. The lane passed. The cause was not investigated.
- One unlisted guide defect found: the `release eval` example in `guides/relevance-tuning.md` starts the
  whole host application. Recorded as N1 in [199-FINDINGS.md](199-FINDINGS.md); not fixed (D-42 needs a
  scope yes).

## Known Stubs

None.

## User Setup Required

None.

## Next Phase Readiness

- Ready for 199-02. It starts its own services; none are left running.
- 199-04 can reuse `Scrypath.Meilisearch.ensure_live_index/3` and `Client.get_index/2`.
- `PATH-01`, `PATH-06`, `FLOW-02` and `FLOW-03` span later plans: this plan covers its own defects and, of
  the PATH-06 leads, only lead 4.
- Release point 1 still needs the maintainer's explicit yes (199-05). Install lines stay on `~> 0.3`.

## Self-Check: PASSED

The nine created files and `lib/scrypath.ex` exist; `e1d82469`, `13a17e82`, `fc7c3790`, `ba57746d` and
`7a2f2935` are ancestors of `HEAD`.

---
*Phase: 199-documented-path-works*
*Completed: 2026-11-30*
