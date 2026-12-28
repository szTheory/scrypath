---
phase: 203-shared-adapters-and-ops-parity
plan: "02"
status: complete
subsystem: ops-diagnosis
tags: [diagnosis, liveview, catalog, source-retention]
requires: [shared-diagnosis-api]
provides: [ops-diagnosis-parity, source-local-refresh-history]
affects: [search-health, control-room, catalog]
tech-stack:
  added: []
  patterns: [shared-collector, bounded-scan, source-local-retention]
key-files:
  created: [scrypath_ops/catalog/lib/scrypath_ops/catalog/diagnosis_fixture.ex]
  modified: [scrypath_ops/lib/scrypath_ops/posture.ex, scrypath_ops/lib/scrypath_ops_web/components/search_health.ex, scrypath_ops/lib/scrypath_ops_web/live/control_room_live.ex, scrypath_ops/lib/scrypath_ops_web/live/posture_live.ex, scrypath_ops/test/scrypath_ops_web/live/posture_live_test.exs, scrypath_ops/test/scrypath_ops_web/live/control_room_live_test.exs]
key-decisions:
  - Preserve current source observations and retain only missing sources at their original check times.
  - Adapt the fictional error sentinel at the dev/test Ops boundary while retaining the fixture project's legacy contract.
metrics:
  completed: 2026-12-24
actuals:
  tokens: 17065
  tasks: 3
  commits: 9
  plan_head_before: 8c31827e3df0e1d5c7f310e89949a5edbbb6c5bd
  plan_head_after: 4d031578cf01212e73302464b0bdfe289d384e3d
---

# Phase 203 Plan 02: Shared Ops diagnosis summary

Search health, Control room and fictional catalog stories now derive their per-schema verdict from the shared diagnosis collector while preserving known work beside an unavailable source.

## Implementation and evidence

The bounded supervisor stream collects each schema once. The display projection contains the diagnosis verdict, source state and visibility, relevant and success-only cuts, category counts and safe success timestamps; unknown counts stay absent and raw source errors and inputs are discarded. Failed, retrying and pending work rank ahead of incomplete evidence and Clear. Source-local references retain the original check time and historical failure count when that source is missing; the surviving source continues to update. Control room refreshes display current partial evidence instead of replacing it with a prior fleet verdict.

Both mounted screens were compared with the decoded report for a failed backend task with a queue read error and the reverse case. Additional checks cover empty unverified history, an observed failed-history lower bound, a synthetic zero-observed lower bound, a success-only cut, keyboard-accessible recovery links, and one queue attempt plus four bounded task windows per schema. Consecutive partial reads verify the two sources retain their own check times and failure counts. The catalog uses the same observation path and a dev/test-only adapter for the fictional backend error; direct legacy fixture assertions remain intact.

The full assigned Ops health, Control room, catalog contract, fixture round-trip and recovery journey test set passed after restoration of the mutation controls (172 tests). The subsequently added zero-bound case passed with the tagged parity set (eight tests). Formatting of all assigned files passed. Test startup emitted existing optional esbuild and tailwind configuration warnings; no dependency was added. Two intentional mutations were independently caught: false Clear failed the empty-history assertion, and replacing the queue failure sentence failed the mounted sibling-failure assertion. Both source files were byte-compared with their saved originals after restoration.

The coordinating executor captured the committed-source baseline, frozen clock, fixtures, routes, viewports, browser, fonts and themes in the task-owned external `scry-203.RV9OBcFp` baseline directories. Plan 03 owns the matched image and visible-copy comparisons, browser checks and final delivery. The comparison details are recorded in [UI evidence](203-UI-EVIDENCE.md).

## TDD Gate Compliance

The tracer RED used a real mounted ExUnit test: the independent diagnosis report showed failed backend work with an unavailable queue, and Search health failed the assertion requiring the queue gap. Its actual TAP result passed the RED evidence classifier before implementation. A later validated RED showed that Control room omitted a success-only history cut while both screens otherwise showed Clear; the fix passed that test. The standalone fixture and refresh migration did not receive its own separate pre-implementation RED commit: existing tests initially failed during the migration, but those failures were not submitted as valid target-assertion evidence. The standalone refresh tests, including consecutive partial reads and recovery, passed on the completed implementation. The missing pre-implementation checkpoint remains a sequencing deviation.

## Deviations from Plan

- The Control room test stub and two dev/test fixture-boundary files were added to scope to filter task windows and turn the fictional legacy error sentinel into a valid independent source read failure. The fixture project and dependency graph were not changed.
- The held-out zero-count cut is injected into the two real screen renderers because a valid concrete history cut normally contains observed work. The nonzero cut is exercised through mounted routes and the real collector.

## Self-Check: PASSED

The assigned source and test files exist, the recorded plan commits are ancestors of the recorded head, the mutation sources match their originals, and the final focused tests pass. Shared planning and browser-evidence edits belong to the coordinating executor.
