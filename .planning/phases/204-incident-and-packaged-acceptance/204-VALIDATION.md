---
phase: "204"
slug: "incident-and-packaged-acceptance"
status: draft
nyquist_compliant: false
wave_0_complete: false
created: "2026-12-24"
---

# Phase 204 validation strategy

## Test infrastructure

Use ExUnit, existing release and guide harnesses, a temporary consumer and isolated keyed services. Run the cheap format and focused tests first. Use the project's supported Elixir and OTP toolchain. Keep raw outputs and credentials in disposable directories. The backend and Postgres verifiers use curated file lists. Run the new release proof explicitly and verify that a skipped test cannot count as evidence.

## Sampling rate

Run the changed test file per task. Repeat the scoped release and guide checks after changes to their input examples. Run the required local mirrors before pushing and record any limitations. Measure the real consumer build before deciding whether it belongs in a recurring job.

## Per-task verification map

| Plan | Requirement | Behavior | Automated evidence | Status |
|---|---|---|---|---|
| 01 | EVAL-01 | Independent fixed-clock incidents and held-out observations | Focused report, source and incident tests | Planned |
| 01 | EVAL-02 | Hostile data, leaks, read-only calls and planted violations | Stream, logger, telemetry and call assertions with negative controls | Planned |
| 01 | DOC-01 | Combined offline stub and runtime config | Existing guide tests, guarded and unguarded paths, non-test settings | Planned |
| 02 | REL-01 | Unpacked package, minimum grants, fresh eval and live-node continuation | Explicit isolated keyed release test with negative permission controls | Planned |
| 02 | DOC-01 | Actual Mix and wrapper examples, command outcomes and operational limits | Extracted examples and packaged consumer proof | Planned |

## Manual-only boundaries

The maintainer owns publication approval and the milestone-end review. Neither substitutes for an executable behavior check. The full browser lane is advisory. No UI change is planned.

## Validation sign-off

- [ ] Match each plan task to its executable check.
- [ ] Record positive and negative evidence, cleanup and any gaps.
- [ ] Validate current behavior before the phase verifier runs.
