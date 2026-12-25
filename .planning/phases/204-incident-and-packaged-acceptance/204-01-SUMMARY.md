---
phase: 204-incident-and-packaged-acceptance
plan: "01"
status: complete
subsystem: diagnosis-acceptance
tags: [incident, privacy, guide]
requires: [shared-diagnosis-api]
provides: [incident-oracles, offline-runtime-guard]
tech-stack:
  added: []
  patterns: [fixed-clock, isolated-process, rejecting-controls]
---

# Phase 204 Plan 01

The public incident tests compare literal outcomes, source states, counts, cuts, reasons, references and ordered check codes at a fixed time. They cover absent and unread sources, colliding IDs, hostile text, sampling, cancellation, pending work, superseded observations, and separate prepared-index activity. The two-page ledger checks the exact cursor and remaining limit. A prepared-only rebuild does not change a retained live success.

The test harness checks read calls and before/after task and job snapshots. It catches planted unexpected reads, writes and mutations. The loopback process test checks separate streams for synthetic values. The real Req client emits four request start and stop pairs against an offline plug. The observer inspects the named events, measurements and metadata, and detaches afterward. An independent log control checks observer sensitivity. These checks cover the subscribed events and the library paths exercised here. Host logging is outside that guarantee.

The runtime guard now protects the test stub. A separate subprocess loads the actual examples in order with synthetic live settings. It checks the stub before making a request. The guide tests reject a removed guard and still exercise the development and production defaults.

## Evidence

The planted empty-queue tracer and the original runtime overwrite each produced a failing named TAP test accepted by the GSD evidence checker. The ignored records are in `.gsd/tdd-evidence/204-01/`. The other negative controls execute inside the passing tests. The coordinator committed the guard and process checks before the complete incident file. These were scoped checkpoints after the observed failures.

The four focused diagnosis files passed 39 tests, and all 14 incident cases passed again after switching the telemetry callback to a named function. The five guide and documentation files passed 135 tests. Formatting, warnings-as-errors compilation and `mix verify.package` passed. The package check took 47s. No live services were needed for this wave. The next plan verifies the real release, permissions and final delivery.

The core gate identified a stale README example and a missing environment in the quick-path evaluator. Both examples now include the guard. The evaluator loads development settings explicitly. The README and docs contract suite passed with warnings treated as errors.
