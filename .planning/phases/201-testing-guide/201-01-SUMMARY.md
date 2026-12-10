---
phase: 201-testing-guide
plan: 01
subsystem: docs
tags: [testing-guide, req-test, oban-testing, documentation, release-0.4.2]
requires:
  - phase: 200-fresh-consumer-walk
    provides: the ranked walk findings F-01 to F-06
provides:
  - guides/testing-your-app.md, run offline from its own fences
  - the four documentation fixes (Oban config, result shape, sort and relevance, operator key source), each pinned by a no-network test
  - merged fix PR #216 and the open 0.4.2 release PR #217
affects: [201-02]
tech-stack:
  added: []
  patterns: [guide fences compiled and run in a mix run subprocess, pure problems/3 comparison functions with in-memory planted cases]
key-files:
  created:
    - guides/testing-your-app.md
    - test/support/testing_guide_eval.exs
    - test/release/testing_guide_run_test.exs
    - test/release/testing_guide_contract_test.exs
    - test/release/walk_doc_fixes_contract_test.exs
    - .planning/phases/201-testing-guide/201-SENTINELS.md
    - .planning/phases/201-testing-guide/201-FINDINGS.md
    - .planning/phases/201-testing-guide/201-RELEASE.md
  modified:
    - mix.exs
    - guides/golden-path.md
    - guides/sync-modes-and-visibility.md
    - guides/relevance-tuning.md
    - guides/operator-mix-tasks.md
    - guides/phoenix-liveview.md
    - guides/support-and-compatibility.md
    - lib/scrypath.ex
    - lib/scrypath/oban.ex
    - test/release/package_metadata_test.exs
    - test/scrypath/docs_contract_test.exs
    - .planning/reference/CI-EFFICIENCY.md
key-decisions:
  - "The worker names are written as quoted strings in the guide (hidden modules cannot be backticked without a docs warning)"
  - "The compatibility-cell fix for the guide run test stays on the local records branch until Plan 201-02, because the plan holds main still"
duration: one long session
completed: 2026-12-10
status: complete
actuals:
  tokens: 120000
  tasks: 4
  commits: 5
plan_head_before: 90649c89b9a4e4e209e9fd8ecf2b8be2f016164d
plan_head_after: 07024d78d6a09c9414e2cc5dabb1fdbe589f84c0
---

# Phase 201 Plan 01: Testing guide and documentation fixes Summary

An adopter can now test an app that uses Scrypath, inline and with Oban, with no network, from one guide whose code a test in this repository runs; the four small documentation gaps from the walk are closed and pinned; the fix PR is merged and the 0.4.2 release PR is open and unmerged.

## What shipped

- `guides/testing-your-app.md` (in "Guides by task", after common mistakes): a boxed support promise, setup (`req_options` with `plug:` and `retry:`, a `.test` host, no key), a 25-line copy-paste stub that raises on unknown routes, inline tests (upsert, delete, hydrated search, error path), Oban tests (`assert_enqueued` as a subset match, `perform_job` for both workers, error path), processes and async, one tagged live smoke test, and a not-covered list. It says plainly that Scrypath ships no test backend or fake and names no future seam.
- Proof it works: `testing_guide_run_test.exs` runs the guide's fences in a subprocess (8 tests plus 1 excluded live test, exact count, six named behaviors, three planted failures that each fail for their own reason). `testing_guide_contract_test.exs` compares the boxed sentence and the Supported list with real job changesets in both directions. The tagged live test was also run once by hand against a keyed Meilisearch (9 tests, 0 failures).
- Four documentation fixes, with `walk_doc_fixes_contract_test.exs` pinning each to the code: "Configure the Oban path" (sync guide, `Scrypath.Oban` moduledoc, golden-path link), "What a search returns" (golden path, `search/3` doc, LiveView link), "Sort order and relevance" (relevance guide, golden-path sentence), and where the operator tasks read the key from.
- Records: 16 sentinel phrases (each in its built page, new against 0.4.1), the ranked findings with the not-small list, and the release record.
- Fix PR #216 squash-merged on green required checks on the exact head; Release Please opened #217 reading 0.4.2 with the five override bullets, no `Release-As` needed.

## Lib equality

The compiled abstract code of all 102 modules is identical to `scrypath-v0.4.1` (`changed=[]`, exit 0); the planted `max_attempts` change exits 1 naming `Scrypath.Oban.UpsertWorker`. `mix.lock` and `scrypath_ops/lib` are untouched; the only lib files changed are `lib/scrypath.ex` and `lib/scrypath/oban.ex` (doc text); the `mix.exs` diff holds only the two guide lines and one trailing comma.

## Deviations from Plan

**1. [Rule 3 - Blocking] Worker names written as quoted strings**
- **Found during:** Task 2 (`mix docs --warnings-as-errors`)
- **Issue:** both worker modules are `@moduledoc false`, and ExDoc warns on a backticked reference to a hidden module.
- **Fix:** the boxed sentence and Supported list use `"Scrypath.Oban.UpsertWorker"` and `"Scrypath.Oban.DeleteWorker"` (the stored job strings, as `guides/telemetry.md` already does) and say "worker names". The contract test pins the new wording. The release decision message in Plan 201-02 must use the same wording.
- **Files:** `guides/testing-your-app.md`, `test/release/testing_guide_contract_test.exs`

**2. [Rule 1 - Bug] Credo finding in the new contract test**
- **Found during:** Task 4 (first `scripts/ci/pre_push.sh` and `mix verify.core`)
- **Fix:** the pinned sentence became a sigil heredoc; all lanes were rerun on the fixed head. Commit 9c58626f.

**3. [Rule 1 - Bug] Guide run test read only the Elixir 1.19 summary format (found on hosted CI)**
- **Found during:** Task 4 step 6 (advisory `compatibility` cells on Elixir 1.17 and 1.18 failed one test; every required check was green)
- **Fix:** committed on the local records branch (`feb643e7`), not on `main`, because the plan holds `main` still until Plan 201-02's decision. Plan 201-02 should carry it in the records PR (a `test:` commit, which opens no release). Not verified on 1.17 or 1.18 (no toolchain here); the pattern was checked against both printed formats.

**4. [Rule 3 - Process] Privacy guard excluded one already committed plan file**
- The guard regex hits the walker container's own path inside `201-02-PLAN.md`'s verify text (committed by the orchestrator, and exempt in that plan's own rule). The guard ran with that file excluded; the PR title and body hold none.

**5. Optional extras:** the `scripts/ci/pre_push.sh` first run was red only on the Credo finding above.

## Auth gates

None.

## Known Stubs

None. The live smoke test fence is intentionally excluded from the offline run and verified once by hand.

## Left for Plan 201-02

- Merge the `feb643e7` compatibility fix with the records PR (type `test:`), and push the records branch (`gsd/phase-201-records`, local only, upstream unset on purpose).
- The release PR #217 has had no CI; trigger it deliberately after the prep. Do not merge it without the maintainer's explicit yes.
- Use the quoted worker-name wording in the release decision message. Report the plan count (10 against about 8 accepted). The advisory `deep-quality` cell is red from the known dependency-audit advisory.
- STATE.md and ROADMAP.md were not touched here (the protected state files are modified in the working tree and must not be staged).

## Self-Check: PASSED

Files exist (guide, three test files, eval script, three record files); commits 18dbd2c7, 49d53a30, 54d38e84, 9c58626f, 07024d78 are ancestors of the pushed fix branch head; the squash commit 38d731b9 is on `origin/main`; `p201` Docker objects are gone.
