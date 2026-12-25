---
phase: "204"
slug: "incident-and-packaged-acceptance"
status: validated
nyquist_compliant: true
wave_0_complete: true
created: "2026-12-24"
updated: "2026-12-24"
---

# Phase 204 — Validation Strategy and Evidence

The two plan summaries and the coordinating agent's completed focused checks establish the phase-local behavior below. Broader delivery mirrors remain in progress and are not represented as passed here.

## Test Infrastructure

| Property | Value |
|----------|-------|
| **Framework** | ExUnit and Mix |
| **Focused diagnosis command** | `mix test test/scrypath/operator/diagnosis_incident_test.exs test/scrypath/operator/diagnosis_test.exs test/scrypath/operator/diagnosis_report_test.exs test/mix/tasks/scrypath_diagnose_test.exs` |
| **Focused guide command** | `mix test test/release/testing_guide_run_test.exs test/release/testing_guide_contract_test.exs test/release/guide_path_contract_test.exs test/release/guide_harness_contract_test.exs test/scrypath/docs_contract_test.exs` |
| **Packaged acceptance command** | `SCRYPATH_INTEGRATION=1 SCRYPATH_DIAGNOSIS_RECEIPT=<fresh temporary path> mix test --only diagnosis_release test/release/diagnosis_release_test.exs` |
| **Package and visibility checks** | `mix verify.package`; `SCRYPATH_INTEGRATION=1 mix test --only diagnosis_visibility test/scrypath/live_operator_verification_test.exs` |

The release test is opt-in because it builds an isolated consumer and starts disposable local services. The test's after-suite guard requires exactly one selected test and a complete scenario receipt; the receipt is unique to each run.

## Per-Task Verification Map

| Task ID | Plan | Requirement | Automated command / evidence | Test file or artifact | Status |
|---------|------|-------------|-----------------------------|----------------------|--------|
| 204-01-01 | 01 | EVAL-01 | Fixed-clock literal incident outcomes, failed queue read, held-out observations, exact bounded reads and negative controls; focused four-file diagnosis command passed 39 tests, with all 14 incident cases rerun successfully | `test/scrypath/operator/diagnosis_incident_test.exs`; diagnosis and report tests | ✅ green |
| 204-01-02 | 01 | EVAL-02 | Hostile-value checks across returned values, process streams, Scrypath logger and telemetry; planted leaks, extra calls and mutations are rejected in the passing tests | `test/scrypath/operator/diagnosis_incident_test.exs`; `test/mix/tasks/scrypath_diagnose_test.exs`; `204-01-SUMMARY.md` | ✅ green |
| 204-01-03 | 01 | DOC-01 | Ordered test and runtime guide evaluation; the guard-removal control fails; dev and prod settings retain runtime config. Focused guide command passed 135 tests | `test/release/testing_guide_run_test.exs`; guide harness and docs contracts | ✅ green |
| 204-02-01 | 02 | DOC-01 | Extracted guide command and fixed wrapper run in a child; all four exit outcomes, separated streams, one-document output, caller continuation, and changed-target/extra-output controls checked | `test/mix/tasks/scrypath_diagnose_test.exs`; `test/release/mix_task_reference_contract_test.exs`; `test/release/walk_doc_fixes_contract_test.exs` | ✅ green |
| 204-02-02 | 02 | REL-01, DOC-01 | Unpacked package contract, installed revision and lock, actual guide fences, Mix command, fresh release eval and unread queue. The explicit run passed twice with matching full scenario receipts; zero-selection control exited 1 | `test/release/diagnosis_release_test.exs`; `test/support/release/diagnosis_consumer.ex`; `test/support/release/diagnosis_services.ex` | ✅ green |
| 204-02-03 | 02 | REL-01, DOC-01, EVAL-02 | Live release RPC observed the seeded pending job while caller and node survived. Exact-index, missing-key, wrong-index, hidden-read, DB grant-removal, denied-write and overgrant controls ran; before/after service snapshots matched and cleanup was recorded. Named docs and README checks, live visibility test, backend verifier and package verifier passed | `test/release/diagnosis_release_test.exs`; `204-02-SUMMARY.md`; `204-SECURITY.md` | ✅ green |

## Evidence Summary

- Plan 01 recorded independent literal report expectations, held-out incident cases, prepared-index exclusion, exact pagination and calls, state snapshots, and planted privacy and mutation controls. Its focused diagnosis run passed 39 tests, the incident file passed all 14 cases on rerun, and its five guide/docs files passed 135 tests. Formatting, warnings-as-errors compilation and `mix verify.package` passed; the package check took 47 seconds.
- Plan 02 recorded package unpacking and contract validation, an isolated production consumer, the published guide's actual Mix/eval/RPC examples, a seeded Meilisearch task and Oban job, read-scope controls and denied writes. The positive release acceptance and its exact receipt passed on both runs. A zero-selection invocation exited 1, so it did not produce false positive evidence.
- The supervised release run took 31.5 seconds (21.2-second build and 2.5-second service setup). The final run under concurrent verification took 86.4 seconds (61.7-second build and 4.7-second service setup). The test report records service versions and sanitized outcomes; no credentials or raw service logs are retained here.
- The coordinating agent also reports passing named documentation and README checks, the standalone live visibility test, the backend verifier and package verifier. No evidence inspected here establishes completion of the broader delivery mirrors that are still running.

## Registered Gaps and Limits

| Gap | Impact | Current disposition | Next evidence needed |
|-----|--------|---------------------|----------------------|
| Broader delivery mirrors are still running | Exact completion status for those gates is not established by the phase-local evidence | Open; not counted as a phase-local behavior gap | Coordinator records each broader gate's final result and any remaining failure before delivery sign-off |
| Packaged acceptance uses a deliberately isolated read-only node with workers, plugins, staging and leadership disabled | Permission measurements describe the diagnostic host, not a general worker node | Documented limitation; no claim about broader host grants | None for this phase; operators must grant worker nodes separately as documented |
| Release publication and milestone-end review | These are maintainer workflow boundaries, not substitutes for executable tests | Pending at their respective boundaries | Explicit release approval and the scheduled milestone-end storybook review |

No phase-local planned behavior remains without an executable passing check. The outstanding broader delivery evidence is tracked separately and must not be inferred from this map.

## Manual-Only Boundaries

| Behavior | Requirement | Why Manual | Disposition |
|----------|-------------|-------------|-------------|
| Release publication | FLOW-01 | The maintainer owns publication approval | No release was published. Approval remains a separate boundary. |
| Milestone-end storybook review | FLOW-04 | Maintainer feedback is a milestone workflow boundary | Offer after the milestone's implementation and delivery checks, before audit and archival. |

## Validation Sign-Off

- [x] All Plan 01 and Plan 02 tasks map to named executable checks.
- [x] Focused behavior tests ran and their positive and negative results are recorded.
- [x] The packaged release test ran with a fresh receipt twice; the zero-selection control failed as required.
- [x] Service evidence includes exact scoped access, denied operations, unchanged state and cleanup.
- [ ] Broader delivery mirrors have completed; the coordinator must record their final outcomes separately.
- [ ] Release publication approval and milestone-end review are complete; both remain at their workflow boundaries.
- [x] `nyquist_compliant: true` — every planned phase behavior has passing automated evidence. This does not claim the broader delivery mirrors are complete.
