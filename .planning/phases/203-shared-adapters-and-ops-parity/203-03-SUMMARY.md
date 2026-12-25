---
phase: 203-shared-adapters-and-ops-parity
plan: "03"
status: complete
subsystem: browser-and-delivery
tags: [diagnosis, browser, recovery]
requires: [shared-diagnosis-api, ops-diagnosis-parity]
provides: [connected-recovery, browser-parity]
tech-stack:
  added: []
  patterns: [source-qualified-evidence, test-only-fixtures]
key-files:
  modified: [examples/scrypath_ecommerce/e2e/phase173_status_actions.spec.ts, examples/scrypath_ecommerce/e2e/ui_followup.spec.ts, examples/scrypath_ecommerce/test/support/phase173_fixture_source.ex, scrypath_ops/config/test.exs, test/release/ops_dependency_boundary_test.exs]
---

# Phase 203 Plan 03: Browser proof and delivery

The mounted and standalone fixture routes now exercise readable sibling progress, missing-source markers, keyboard activation and the connected Failed sync work screen with the correct schema selected. The mounted tests also check empty history and failed-history lower bounds. A test-only recovery mount points to the real screen and the standalone fixture uses two fictional schemas. No new production route or dependency was added.

## Regression evidence

- The original mounted and follow-up checks failed on the expected three-step assertion. A disposable endpoint loaded the older fixture for the second RED, since the new fixture already passed. TAP validated both targets. A separate test exposed an unmounted destination after keyboard activation. Both real destinations now connect and show the scoped filter.
- Thirteen local status cases and five follow-up cases passed. The initial local copy failure was caused by an old demo JavaScript bundle. Rebuilding it in the task directory and serving it to the isolated browser resolved the failure. The isolated Docker status suite passed on the recovery candidate and again with the retention fixes in 279s, including 15s of browser execution. The keyboard journey verifies focus and Enter, with programmatic focus placement. An additional 41 Docker checks passed across the shell, time, copy and follow-up suites after waiting for the retained state before copying. No affected checks were skipped or retried in the passing run.
- The [screen evidence](203-UI-EVIDENCE.md) binds 16 pairs to the source and environment. Expected visible copy matched. No omitted pair, changed heading pixel, hidden gap or false Clear survived the comparator. The record specifies the changed layout, alignment-only comparisons and antialiasing limits.
- [Review](203-REVIEW.md) and [security](203-SECURITY.md) findings were addressed. The follow-up tests preserve dated partial failures alongside older complete evidence even when a later source or whole-row read fails. Verified recovery clears the stale partial record. All 94 focused LiveView tests passed.

## Delivery

The required core mirror, package, keyed backend and visibility checks passed. The Node browser contract tests passed. The Ops mirror identified missing catalog boundary entries, then caught a nested module name that compiled with a doubled prefix. The top-level declaration now matches the direct and mounted probes. The catalog and health checks passed again after that change. The repository contract gate passed. The isolated Ops run exposed stale copy and routing contracts. The updated checks require a dated historical failure count, reject stale current verdicts and cover the actual scoped route. Both screens now share the source-specific access explanation. The full direct Ops suite passed after these fixes. The isolated Ops rerun and mounted mirror are tracked separately.

The broader advisory browser run reached its 600-second execution cutoff within the 900-second total budget. It also reported the existing overlay selection assertion for a two-pixel side line, which conflicts with the active fill-and-text rule. The affected UI uses unchanged overlay styles. This run supplies no full-suite pass. The focused status and related browser scenarios are checked separately.

The UI review identified a 12px detail role where the specification calls for 14px. Both mounted and standalone browser checks reproduced it. The corrected body token, 400 weight and 1.5 leading passed all 13 status cases. The full Ops suite and 16 matched pairs passed again on `c4183b00`. The pre-push suite passed in 91s.

The optional cached dependency path hit an empty-array error under the system Bash. The five mounted cases passed in 319s on `7bc62132`. The independent default cold runtime proof passed both test and production in 374s. The final combined rerun uses the default path on the corrected CSS.

The final default cold gate passed in 402s including both dependency graphs, four assets per target, five mounted cases and cleanup. The separate Docker status verifier passed all 13 cases in 201s on the same source.

Hosted checks, merge, retained preview provenance and cleanup remain open.
