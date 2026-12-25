---
phase: "203"
slug: "shared-adapters-and-ops-parity"
status: validated
nyquist_compliant: true
wave_0_complete: true
created: "2026-12-24"
updated: "2026-12-25"
---

# Phase 203 — Validation Strategy and Evidence

The final product candidate is `c4183b00`. Plan summaries and matched screen evidence identify earlier scoped results. The coordinating agent ran the delivery checks and recorded the results here.

## Test Infrastructure

| Property | Value |
|----------|-------|
| **Framework** | ExUnit, Mix, Playwright and Node test runner |
| **Config files** | `mix.exs`, `scrypath_ops/mix.exs`, `examples/scrypath_ecommerce/playwright.config.ts` |
| **Focused process/API command** | `mix test test/mix/tasks/scrypath_diagnose_test.exs test/scrypath/operator/diagnosis_test.exs test/scrypath/operator/diagnosis_report_test.exs test/scrypath/operator/status_test.exs test/scrypath/operator/failed_work_test.exs` |
| **Ops focused commands** | The tagged `diagnosis_parity` test selection; complete assigned posture, Control room, fixture and catalog test set from `scrypath_ops` |
| **Browser commands** | `cd examples/scrypath_ecommerce && ./scripts/verify-phase173.sh status`; follow-up browser verifier with fresh built assets |
| **Delivery mirrors** | `mix verify.ops_ui && mix verify.ecommerce_mounted && mix verify.ecommerce_e2e` |

## Evidence Summary

- The public `Scrypath.diagnose/2` and `Diagnosis.collect_schema/2` exist at `dc71ea18`; the Mix task and Ops posture use the shared collector. Code review at that commit recorded no outstanding findings, with the stated review scope limitation below.
- Plan 01 recorded a cold disposable-consumer CLI/API parity check, all four report outcomes, fixed error behavior, unread queue behavior, no host/Oban startup, option and stream checks, and preservation of caller continuation. Its summary records the package gate passing 148 release contract tests, workflow validation and Hex build/unpack. The latest focused root run passed 94 cases (coordinating-agent report).
- Plan 02 recorded both sibling-source failure directions, empty history, success-only and relevant history cuts, a zero lower-bound held-out case, bounded source reads, keyboard recovery and source-local refresh retention. Its summary reports 172 assigned Ops tests and the added tagged parity case passing. A separate local parity run passed 94 focused cases (coordinating-agent report).
- Browser evidence records 16 source-matched screen pairs across both screens, two queue states, both themes and desktop/mobile widths, with expected copy and negative controls for missing pairs, false Clear, hidden gaps, unrelated pixel/text changes and mismatched capture metadata. The local status browser run passed 13 cases; the follow-up run passed 5 cases with fresh assets. An earlier Docker status run passed 13 cases, including both connected recovery destinations (coordinating-agent report).
- `203-UI-EVIDENCE.md` records exact candidate and baseline identities, environment, fixture, clock, viewport, routes, image/copy digests, comparison limitations and the mobile alignment-only comparison. It does not establish a subjective visual approval.

## Per-Task Verification Map

| Task ID | Plan | Requirement | Automated command / evidence | Test file or artifact | Status |
|---------|------|-------------|-----------------------------|----------------------|--------|
| 203-01-01 | 01 | CLI-01, CLI-02 | Fresh child and Mix-free parity, outcome, unread queue and lifecycle evidence in Plan 01 summary; focused process and diagnosis rerun: 15 cases | `test/mix/tasks/scrypath_diagnose_test.exs`; `test/scrypath/operator/diagnosis_test.exs` | ✅ green |
| 203-01-02 | 01 | CLI-01, CLI-02 | `mix format --check-formatted && mix compile --warnings-as-errors && mix test test/mix/tasks/scrypath_diagnose_test.exs test/scrypath/operator/diagnosis_test.exs test/scrypath/operator/diagnosis_report_test.exs test/scrypath/operator/status_test.exs test/scrypath/operator/failed_work_test.exs`; focused root run passed 94 cases | The command's five listed ExUnit files | ✅ green |
| 203-01-03 | 01 | CLI-01, CLI-02, FLOW-02 | Release contracts and `mix verify.package`; Plan 01 records package gate pass (148 release contract tests, workflow validation, Hex build/unpack) | Release contract tests; `203-01-SUMMARY.md` | ✅ green |
| 203-02-01 | 02 | OPS-01 | Mounted LiveView report parity, sibling source failures, cuts, empty history, bounded reads and recovery; Plan 02 records full assigned Ops test set passing (172 tests), plus later tagged parity coverage; current focused Ops run passed 94 cases | `scrypath_ops/test/scrypath_ops_web/live/posture_live_test.exs`; `control_room_live_test.exs`; `203-02-SUMMARY.md` | ✅ green |
| 203-02-02 | 02 | OPS-01 | Fixture round-trip and catalog contracts are included in the Plan 02 full assigned test result; latest catalog probe boundary correction passed its focused check | `scrypath_ops/test/scrypath_ops/fixtures_round_trip_test.exs`; catalog tests; catalog probe boundary test | ✅ green |
| 203-02-03 | 02 | OPS-01 | Standalone refresh and recovery coverage is in Plan 02's passing full test set; source-local timestamps, consecutive partial reads and recovery are recorded there | LiveView and catalog journey tests; `203-02-SUMMARY.md` | ✅ green |
| 203-03-01 | 03 | OPS-01 | Status browser verifier: 13 local cases passed; follow-up browser verifier: 5 cases passed with fresh assets; two Docker status runs: 13 cases passed each, including both connected recovery destinations | `examples/scrypath_ecommerce/e2e/phase173_status_actions.spec.ts`; `e2e/ui_followup.spec.ts`; browser receipts; `203-UI-EVIDENCE.md` | ✅ green |
| 203-03-02 | 03 | OPS-01, FLOW-03 | Matched image/copy comparisons, planted-defect controls, direct Ops suite and scoped browser checks passed. The full advisory browser run remains red. | `203-UI-EVIDENCE.md`, `203-UI-REVIEW.md`, `203-03-SUMMARY.md` | ✅ scoped proof |

## Registered Gaps and Limits

| Gap | Impact | Current disposition | Next evidence needed |
|-----|--------|---------------------|----------------------|
| Full advisory browser run timed out and reported an older overlay assertion | No broad browser pass | Required mounted and targeted browser checks cover the changed paths | Track the unrelated overlay expectation separately |
| Hosted exact-head checks and merged-main/retained-preview provenance are not established in the evidence inspected here | Plan 03 success criteria require exact-head delivery checks and both retained review entry points on merged main | Open | Coordinating agent records hosted results, merge/tree parity, preview preflight/review and cleanup evidence |
| Code review was targeted despite its `deep` label | Review says 29 files were listed, but changed tests/fixtures were scoped by diff rather than read in full | Warning / scope caveat, no concrete finding | Preserve the recorded limitation; do not describe this as exhaustive review |
| UI visual evidence contains known comparison limits | Four desktop Control room action crops vary at small antialiased card corners; mobile comparison uses alignment-only images for eight action crops; sidebar theme controls have small repeat-capture variation | Warning / recorded caveat | Keep originals and context in `203-UI-EVIDENCE.md`; do not claim whole-page pixel identity or aesthetic approval |

The catalog boundary test caught two missing catalog probe entries for the new fixture adapter and nested client. Both probe lists were corrected and the focused boundary check passed.

The local core run passed in 511s, including the no-Oban build. The package contract passed in 67s. Keyed backend and independent visibility checks passed in 27s and 4s. Repository contracts passed in 460s. The CI browser Node step passed in 61s and the pre-push check passed in 104s. The Ops direct dev probe then found a doubled module prefix. A clean compile confirmed the corrected name and 156 focused catalog and health tests passed. The isolated Ops mirror passed in 428s on `2e198aec`. The full direct suite passed again on `7bc62132`. Dialyzer passed in 6s.

The separate Docker shell, time, copy and follow-up run passed 41 cases. A copy test initially clicked before the refreshed row had settled. It now waits for the incomplete refresh notice and retained observation, then verifies the exact copied timestamp. The 133 focused Ops checks and 902 direct suite tests plus doctests passed after the recovery contract and historical copy fixes.

The full advisory browser run timed out after 618s and reported a pre-existing overlay expectation. That assertion requires a two-pixel side line on the palette, drawer and manage sheet. The current CSS specifies fill and text instead. No overlay styles changed. The full advisory result stays red, with targeted browser runs covering the changed paths. Required mounted verification is independent.

## Manual-Only Verifications

| Behavior | Requirement | Why Manual | Disposition |
|----------|-------------|------------|-------------|
| Release approval | FLOW-01 | The maintainer owns the release decision | Phase 203 does not publish or merge a release PR. Explicit approval remains required. |
| Milestone-end review | FLOW-04 | Maintainer feedback is a workflow boundary | Offer the refreshed storybook review after Phase 204, before milestone audit and archival. |
| Subjective rendered critique | OPS-01 | Taste judgment is not established by automated matched-image checks | Advisory only; automated image/copy regressions and missing evidence still block completion. |

## Validation Sign-Off

- [x] Existing infrastructure and test targets are present.
- [x] Fresh-process CLI/API, Ops parity, browser and matched image/copy evidence are recorded.
- [x] Scoped Ops and browser proof recorded. The advisory run and its limits are documented.
- [ ] Hosted exact-head checks and merged-main preview provenance recorded.
- [ ] Cleanup of task-owned resources confirmed by the coordinating agent.
- [x] The phase behavior has automated checks. Delivery remains tracked separately.

The final committed product snapshot passed the Docker status suite in 201s and the combined mounted gate in 402s, including both runtime dependency graphs, asset checks, five mounted cases and cleanup. Phase-local behavioral evidence is complete. Hosted delivery and retained review remain separate.

## Independent rerun after the first verification

The coordinator reran `mix test test/mix/tasks/scrypath_diagnose_test.exs --trace` with the project toolchain. The fresh-host process test passed in 13s, including JSON parity, worker startup and caller continuation. Within `scrypath_ops`, the isolated Postgres run of `mix test test/scrypath_ops_web/live/posture_live_test.exs:52 test/scrypath_ops_web/live/posture_live_test.exs:120 test/scrypath_ops_web/live/posture_live_test.exs:234 test/scrypath_ops_web/live/posture_live_test.exs:1011 --trace` passed all four selected tests. These cover source-local recovery, historical failures, lower bounds and retained timestamps.

The first verifier treated the full browser result as a required gate. The plan's failure condition refers to required gates and affected cases. [CONTRIBUTING.md](../../../CONTRIBUTING.md) explicitly lists the scheduled full browser job as advisory. The full run remains red. Its overlay failure concerns palette, drawer and manage sheet selection, outside the changed progress details. The required mounted and affected browser cases have independent passing runs.

## Script invocation on the support floor

PR 246 exposed a pre-task Mix banner on Elixir 1.17.3 with a path dependency. The maintainer approved `MIX_QUIET=1 mix scrypath.diagnose Schema --json` for scripts. The fresh-host test uses that setting on the child process and still parses the entire stdout. It passed locally on Elixir 1.17.3 and 1.18.4 with OTP 27 and 1.19.0 with OTP 28. The command name, arguments and outcome mapping are unchanged.
