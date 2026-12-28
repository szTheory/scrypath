---
phase: 203-shared-adapters-and-ops-parity
verified: 2026-12-28T20:46:26Z
status: passed
score: 9/9 must-haves verified
covered_files: [".planning/phases/203-shared-adapters-and-ops-parity/203-01-PLAN.md", ".planning/phases/203-shared-adapters-and-ops-parity/203-01-SUMMARY.md", ".planning/phases/203-shared-adapters-and-ops-parity/203-02-PLAN.md", ".planning/phases/203-shared-adapters-and-ops-parity/203-02-SUMMARY.md", ".planning/phases/203-shared-adapters-and-ops-parity/203-03-PLAN.md", ".planning/phases/203-shared-adapters-and-ops-parity/203-03-SUMMARY.md", "examples/scrypath_ecommerce/e2e/phase173_status_actions.spec.ts", "examples/scrypath_ecommerce/e2e/ui_followup.spec.ts", "guides/operator-mix-tasks.md", "lib/mix/tasks/scrypath.diagnose.ex", "lib/scrypath.ex", "lib/scrypath/operator/diagnosis.ex", "lib/scrypath/operator/diagnosis/report.ex", "scrypath_ops/lib/scrypath_ops/posture.ex", "scrypath_ops/lib/scrypath_ops_web/components/search_health.ex", "scrypath_ops/lib/scrypath_ops_web/live/control_room_live.ex", "scrypath_ops/lib/scrypath_ops_web/live/posture_live.ex", "scrypath_ops/test/scrypath_ops_web/live/control_room_live_test.exs", "scrypath_ops/test/scrypath_ops_web/live/posture_live_test.exs", "test/mix/tasks/scrypath_diagnose_test.exs", "test/scrypath/operator/diagnosis_test.exs"]
covered_digest: "v5:sha256:d7c6126204ea8b4c48231ce452e2158a9d373a623ff179b66bb90fd3f2632cd9"
behavior_unverified: 0
overrides_applied: 0
re_verification:
  previous_status: passed
  previous_score: 9/9
  gaps_closed: []
  gaps_remaining: []
  regressions: []
---

# Phase 203: Shared Adapters and Ops Parity Verification Report

**Phase goal:** Operators get the same diagnosis from Mix and a deployed host, and Search health agrees for the same schema.
**Verified:** 2026-12-28T20:46:26Z
**Status:** passed for phase-local behavior
**Re-verification:** Yes; the prior report predated commit `cc44c6cc`, which changed `guides/operator-mix-tasks.md` and `test/mix/tasks/scrypath_diagnose_test.exs`. Re-verified against current HEAD (`14cd570a`).

## Why this pass exists

The previous report was written before `cc44c6cc` (`test(operator): verify packaged diagnosis and document incident handling (#248)`). That commit rewrote the diagnosis section of the operator guide (adding the release wrapper, `bin/my_app eval`/`rpc` guidance and packaged-access limits) and extended the fresh-host process test with a guide-fence contract, a single-document helper and planted-leak stream checks. The covered-input digest is therefore recomputed over the same covered set, verbatim from `gsd_run query verification.fingerprint`.

No Ops or library code changed after the phase commit: `git diff 4906310a..HEAD -- scrypath_ops/ lib/scrypath/ lib/scrypath.ex lib/mix/tasks/scrypath.diagnose.ex` is empty. The Ops truths below rest on the unchanged code and the independently recorded Ops reruns in `203-VALIDATION.md`; this pass re-exercised the changed root-side inputs.

## Observable truths

| # | Truth | Status | Evidence |
|---|---|---|---|
| 1 | A single-schema command emits JSON and maps all four outcomes to the documented exit codes, with errors on stderr. | VERIFIED | `lib/mix/tasks/scrypath.diagnose.ex` maps `:clear/:problem/:incomplete/:error` to 0/2/3/1 and writes the fixed stderr line. My rerun of `test/mix/tasks/scrypath_diagnose_test.exs` passed the problem (exit 2), clear (0), incomplete (3), all eight invalid-invocation cases (1, fixed document plus fixed stderr) and boot-failure assertions before the file's known-slow HTTP sub-step. |
| 2 | Identical evidence and time give equivalent Mix and Mix-free reports without starting host workers or terminating the caller. | VERIFIED | Both paths call `Scrypath.diagnose/2` → `Diagnosis.collect_schema/2` → `Report.encode/2`. The process test's parity loop (JSON equality, worker/Repo/Oban probes, `CALLER_CONTINUED`) is recorded passing in `203-VALIDATION.md` and passed the phase's independent rerun. My own rerun hit the environment limit described below, before reaching that loop. |
| 3 | Search health and the report agree, including partial history, with fleet and recovery regression coverage. | VERIFIED | `Posture.observe/2` calls `Diagnosis.collect_schema/2` and `Diagnosis.verdict/1`; both LiveViews consume `Posture`. Code unchanged since the phase commit; the recorded Ops reruns (four named posture tests at lines 52/120/234/1011) passed. |
| 4 | Invalid invocation is closed and does not read sources or disclose arguments. | VERIFIED | `Report.valid_invocation?/2` gates collection before any read; the task validates argument shape and bounded names and resolves existing atoms only. My reruns passed the invalid-invocation and reader-spy assertions (fixed document, fixed stderr, unchanged read count) in both the process test and `diagnosis_test.exs`. |
| 5 | Operators can distinguish unknown, lower-bound, partial and unused source evidence. | VERIFIED | `Posture.display_source/1` projects source state, visibility, cuts and nil counts; `SearchHealth` renders condition words, lower bounds and "success history is partial". Unchanged code; parity/rendering tests present and recorded passing. |
| 6 | Failed refresh retains dated historical evidence without presenting stale Clear as current. | VERIFIED | `Posture.refresh_success_refs/3` and `refresh_partial_refs/3` retain each source at its original `checked_at`; `SearchHealth` labels retained evidence with the original check time and historical failure count. Unchanged code; recorded Ops reruns passed. |
| 7 | Fleet ranking, progress and keyboard recovery remain usable. | VERIFIED | `Posture.sort_by_urgency/1`, `worst_status/1`, `verdict_kind/1` and the progress line are wired; browser specs exercise focus, Enter activation and the recovery destination. Unchanged code. |
| 8 | Matched image/copy comparisons and held-out checks detect unexpected changes and false Clear. | VERIFIED | `203-UI-EVIDENCE.md` records 16 source-matched pairs, visible-copy checks and planted negative controls (missing pair, unrelated pixel/text change, hidden gap, false Clear, mismatched capture metadata), with explicit alignment and antialiasing limits. Unchanged. Not aesthetic approval. |
| 9 | Required local browser gates and affected cases pass. | VERIFIED | `203-VALIDATION.md` records the required mounted and status/follow-up browser runs and the isolated Docker status suite; Plan 03 explicitly classifies the full browser run as advisory, consistent with CONTRIBUTING and CI. An affected failure in any run remains blocking. Unchanged. |

**Score:** 9/9 phase-local truths verified.

## Environment limit on the fresh-host test (recorded explicitly)

My rerun of `test/mix/tasks/scrypath_diagnose_test.exs:36` (the "fresh host…" test) failed twice at its loopback HTTP responder: `:gen_tcp.accept(listener, 10_000)` returned `{:error, :timeout}` because the child `mix scrypath.diagnose` did not connect within the test's fixed 10-second accept window. The run took 196s and then 231s, well past the test's 120s tag, so the machine is slower than the test's fixed sub-windows assume. This is the known environment limit described for the phase 202 re-verification, not a product failure:

- Every assertion before the HTTP sub-step passed (problem/clear/incomplete/error outcomes, stderr contract, invalid-invocation read counts, boot failure).
- The same default-Req HTTP path (four `GET /tasks` status windows) passes independently and in-process: `mix test test/scrypath/operator/diagnosis_incident_test.exs:642` passed in 811ms, asserting the four status windows, real request telemetry and private-safe output.
- `203-VALIDATION.md` records the coordinator's independent passing rerun of the fresh-host test (JSON parity, worker startup, caller continuation).

I did not weaken or modify the test. The one unexercised slice in my own run is the Mix-free parity loop; its code is present and wired, and the phase's recorded independent rerun covers it.

## Artifacts, links and data flow

All ten declared artifacts exist and the artifact checker reported `all_passed` for all three plans (4/4, 4/4, 2/2). Manual tracing establishes the links the filename-based checker cannot see (Elixir module calls and browser routes do not name target paths): task → `Scrypath.diagnose/2` → collector → encoder; `Posture.observe/2` → collector/verdict; both LiveViews → `Posture` and the shared health component; browser fixtures → rendered routes and the recovery destination. Dynamic health data comes from collected source evidence; test fixtures stay on test/catalog routes. The `test/release/ops_dependency_boundary_test.exs` catalog probe lists both `ScrypathOps.Catalog.DiagnosisFixture` and its `FailedTaskClient` in the direct and mounted probes.

## Requirements coverage

| Requirement | Source plan | Assessment | Evidence |
|---|---|---|---|
| CLI-01 | 203-01 | SATISFIED | Command implementation, guide contract and the process test's outcome/stderr/exit assertions (my rerun passed all but the environment-limited HTTP sub-step). |
| CLI-02 | 203-01 | SATISFIED | Shared `Scrypath.diagnose/2`, Mix-free caller script and worker/Repo/Oban probes; recorded independent passing rerun; real-Req path passed independently. |
| OPS-01 | 203-02, 203-03 | SATISFIED locally | Shared verdict, mounted parity, fleet, refresh/retention and recovery tests; required mounted and affected browser checks passed. |
| FLOW-01–04 | 203-01–03 | Standing obligations | Release approval and milestone review remain at their later boundaries; hosted exact-head checks, merge and retained-preview provenance remain delivery obligations (see `203-VALIDATION.md`). |

REQUIREMENTS.md maps exactly CLI-01, CLI-02 and OPS-01 to Phase 203; no orphaned requirements were found. Phase 204 owns EVAL-01/02, REL-01 and DOC-01.

## Checks and test quality

- Artifact checks passed for all three plans. Decision coverage: `check.decision-coverage-verify` reports "no trackable decisions" (non-blocking). No declared probe paths, human-check blocks or prohibition items were found in the plans.
- Tests are value- and behavior-level, not existence-level: full JSON equality, exact exit codes, exact stderr bytes, read-count spy, worker/Repo/Oban probes, caller continuation, and multi-step refresh/retention assertions. No disabled tests or unresolved debt markers were found in the inspected files.
- My reruns: `mix test test/scrypath/operator/diagnosis_test.exs test/release/mix_task_reference_contract_test.exs test/release/shipped_docs_contract_test.exs test/release/walk_doc_fixes_contract_test.exs` → 74 tests, 0 failures; `test/release/guide_harness_contract_test.exs test/scrypath/guide_path_live_test.exs` → 9 tests, 0 failures; `diagnosis_incident_test.exs:642` → 1 test, 0 failures. The fresh-host test failed only at its HTTP sub-step (see above).
- The later commit's new checks pass: guide-fence command equality, single-document rejection of extra output, and planted-leak stdout/stderr checks.
- Matched visual evidence is scoped to its described crops (mobile alignment-only images, antialiased corner variance); it does not establish whole-page pixel identity or independent aesthetic approval. Subjective visual review is advisory under the phase contract.

## Advisory (re-verification)

The full advisory browser run remains red (recorded timeout and a pre-existing overlay assertion on unchanged palette/drawer/manage-sheet styling); it does not block the phase-local gate, and the required mounted and affected browser checks passed. Hosted exact-head checks, merge, merged-main tree parity, retained preview preflight/review and cleanup confirmation remain open delivery obligations under Plan 03. This phase-local verdict does not attest to their completion. The fresh-host test's fixed 10s accept window is a test-timing fragility in a slow environment; it does not reflect a product defect.

## Human Verification

N/A — the phase's acceptance is covered by automated process, Ops, browser and matched-image checks. The only unexecuted slice in this pass (the Mix-free parity loop) is covered by the recorded independent rerun and independently corroborated by the in-process real-Req path.

---

_Verifier: Claude (gsd-verifier)_
