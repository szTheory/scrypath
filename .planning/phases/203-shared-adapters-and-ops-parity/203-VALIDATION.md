---
phase: "203"
slug: "shared-adapters-and-ops-parity"
status: draft
nyquist_compliant: false
wave_0_complete: false
created: "2026-12-24"
---

# Phase 203 — Validation Strategy

> Planned evidence only. Shell syntax checks establish that the commands parse. The implementation, tests, services, UI captures and hosted checks still require execution.

## Test Infrastructure

| Property | Value |
|----------|-------|
| **Framework** | ExUnit, Mix, Playwright and Node test runner |
| **Config file** | `mix.exs`, `scrypath_ops/mix.exs`, `examples/scrypath_ecommerce/playwright.config.ts` |
| **Quick run command** | `mix test test/mix/tasks/scrypath_diagnose_test.exs` after Task 01-01 creates the test |
| **Full suite command** | `mix verify.ops_ui && mix verify.ecommerce_mounted && mix verify.ecommerce_e2e` plus Plan 03 delivery mirrors |
| **Estimated runtime** | Measure focused checks separately from cold package and Docker gates |

## Sampling Rate

- After every task, run its focused command and record any red-to-green change.
- After each wave, run the corresponding regression commands below. Run Ops tests from the nested project with disposable Postgres.
- Before phase verification, require the exact candidate’s scoped results, the full Plan 03 lane mirrors and hosted checks, and the matched image and copy evidence.
- Start with syntax, formatting and focused tests for fast feedback. Record elapsed times and investigate slow gates before repeating them.

## Per-Task Verification Map

| Task ID | Plan | Wave | Requirement | Threat Ref | Secure Behavior | Test Type | Automated Command | File Exists | Status |
|---------|------|------|-------------|------------|-----------------|-----------|-------------------|-------------|--------|
| 203-01-01 | 01 | 1 | CLI-01, CLI-02 | T-203-01, T-203-03 | Process and API parity | process | `mix test test/mix/tasks/scrypath_diagnose_test.exs` | Created in 01-01 | ⬜ pending |
| 203-01-02 | 01 | 1 | CLI-01, CLI-02 | T-203-01, T-203-02, T-203-03 | Stream, lifecycle and legacy regressions | process and unit | `mix format --check-formatted && mix compile --warnings-as-errors && mix test test/mix/tasks/scrypath_diagnose_test.exs test/scrypath/operator/diagnosis_test.exs test/scrypath/operator/diagnosis_report_test.exs test/scrypath/operator/status_test.exs test/scrypath/operator/failed_work_test.exs` | Includes 01-01 target | ⬜ pending |
| 203-01-03 | 01 | 1 | CLI-01, CLI-02, FLOW-02 | T-203-SC | Package and guide compatibility | package and docs | `mix test test/release/mix_task_reference_contract_test.exs test/release/shipped_docs_contract_test.exs test/release/walk_doc_fixes_contract_test.exs && mix verify.package` | Existing | ⬜ pending |
| 203-02-01 | 02 | 2 | OPS-01 | T-203-04, T-203-05, T-203-06 | LiveView report parity | LiveView | `cd scrypath_ops && mix test test/scrypath_ops_web/live/posture_live_test.exs test/scrypath_ops_web/live/control_room_live_test.exs --only diagnosis_parity` | Existing | ⬜ pending |
| 203-02-02 | 02 | 2 | OPS-01 | T-203-04, T-203-05 | Catalog and fixture parity | catalog and integration | `cd scrypath_ops && mix test test/scrypath_ops/fixtures_round_trip_test.exs test/scrypath_ops_web/live/catalog_journey_test.exs test/scrypath_ops_web/catalog_contract_test.exs` | Existing | ⬜ pending |
| 203-02-03 | 02 | 2 | OPS-01 | T-203-04, T-203-07 | Standalone refresh and recovery | LiveView and integration | `cd scrypath_ops && mix test test/scrypath_ops_web/live/posture_live_test.exs test/scrypath_ops_web/live/control_room_live_test.exs test/scrypath_ops_web/live/catalog_journey_test.exs` | Existing | ⬜ pending |
| 203-03-01 | 03 | 3 | OPS-01 | T-203-08, T-203-10 | Mounted and standalone accessibility | browser | `cd examples/scrypath_ecommerce && ./scripts/verify-phase173.sh status` | Existing | ⬜ pending |
| 203-03-02 | 03 | 3 | OPS-01, FLOW-03 | T-203-08, T-203-09, T-203-10 | Isolated Ops and browser preservation | integration and browser | `mix verify.ops_ui && mix verify.ecommerce_mounted && mix verify.ecommerce_e2e` | Existing | ⬜ pending |

*Status: ⬜ pending · ✅ green · ❌ red · ⚠️ flaky*

## Wave 0 Requirements

Existing infrastructure covers the phase. Task 01-01 creates `test/mix/tasks/scrypath_diagnose_test.exs` with its temporary host and child-process probes. Task 01-02 extends those tests. The coordinating agent supplies the external `before/` capture evidence. Confirm its identity before changing either screen and record the source and recipe in the Plan 02 summary.

## Manual-Only Verifications

| Behavior | Requirement | Why Manual | Test Instructions |
|----------|-------------|------------|-------------------|
| Release approval | FLOW-01 | The maintainer owns the release decision | Require explicit approval before release PR merge or Hex publication. Verify the published release afterward. |
| Milestone-end review | FLOW-04 | The maintainer owns feedback on the completed milestone | Offer the refreshed storybook review after Phase 204 and record feedback before audit and archival. |

All Phase 203 behavior has planned automated verification. The coordinating agent owns code and security review, the CI ledger, hosted delivery and preview provenance. Subjective critique is advisory. Missing matched image or copy evidence, failed held-out assertions and demonstrated regressions block completion.

## Validation Sign-Off

- [ ] All eight task commands have executed with the expected outcomes.
- [ ] The fresh-process suite demonstrates both entry points, all four exits and the host lifecycle boundary.
- [ ] Both screens match the report on independent held-out evidence. False Clear and hidden-gap controls fail as expected.
- [ ] Browser receipts, exact-source matched comparisons, required hosted checks and cleanup are recorded.
- [ ] Validation results establish coverage and justify updating the frontmatter.

**Approval:** pending
