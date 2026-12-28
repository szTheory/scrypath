---
phase: 203-shared-adapters-and-ops-parity
plan: "01"
status: complete
subsystem: operator-diagnosis
tags: [diagnosis, mix, json]
requires: [202-evidence-model-and-contract]
provides: [shared-diagnosis-api, diagnosis-cli]
affects: [operator-guide, package-contract]
tech-stack:
  added: []
  patterns: [shared-collector, closed-report, terminal-owned-exit]
key-files:
  created: [lib/mix/tasks/scrypath.diagnose.ex, test/mix/tasks/scrypath_diagnose_test.exs]
  modified: [lib/scrypath.ex, lib/scrypath/operator/diagnosis.ex, lib/scrypath/operator/diagnosis/report.ex, guides/operator-mix-tasks.md, test/support/release/package_contract.ex, test/release/package_contents_test.exs, test/release/consumer_smoke_test.exs, test/scrypath/operator/diagnosis_test.exs]
key-decisions:
  - The CLI owns the terminal process and temporarily captures VM-wide standard error; shared live VMs must use the library API instead.
  - Validate report format, schema and timestamp before collecting evidence.
---

# Phase 203 Plan 01: Shared diagnosis adapters summary

The shared diagnosis API and single-schema CLI use the version 0.1 report and independently preserve backend and queue observations. The CLI maps the four outcomes to process exit codes; the library returns normally.

## Evidence

- A disposable consumer with a locally scoped fake task client compiled cold, read a failed backend task and reported an unread queue with exit 2. A separate Elixir process with Mix removed returned the identical decoded document at the CLI timestamp and continued running. Neither process started the host application or Oban; the fake client observed four task reads per diagnosis.
- Clear, problem and incomplete reports matched a Mix-free caller at the same observation instant. Invalid command shapes returned the fixed error and did not read a source. The API also rejects invalid schema, report format and timestamp before source reads.
- Cold compiler and runtime warning sentinels did not reach the command streams. A controlled runtime boot failure produced the fixed error. A loopback HTTP responder handled only the default Req client's task GETs and yielded incomplete evidence for empty retained history.
- With optional Oban available but not started, a disposable `mix run --no-start` check reported the queue as unread with `no_running_instance` and confirmed Oban remained stopped. The disposable consumer without Oban reported `oban_not_available`.
- The operator regression and documentation contracts passed together, including the diagnosis process test. Formatting and compilation with warnings treated as errors passed. The package gate passed 148 release contract tests, workflow validation and a Hex build and unpack in 60 seconds. The final focused rerun passed after adding the error comparison.

## TDD and review

The first tracer's target assertion failed before implementation with exit 1 instead of the expected exit 2; its validated TAP record is in ignored task evidence. After the implementation, parity and lifecycle checks passed. A second validated RED exposed a runtime warning on stderr; the terminal task captures that output and the focused test passed. The parent checkpointed the RED and GREEN changes.

Review found that invalid timestamps could reach readers, so report invocation validation now runs before collection and has a reader-spy regression. The terminal task temporarily redirects the VM-wide standard error device because a group leader alone does not capture explicit stderr writes. This is deliberately restricted to a standalone terminal process; unrelated writers in a shared VM could be affected. The public library API does not alter IO settings. The original status and failed-work regression tests passed.

## Remaining verification

The Mix-free child also checks the returned tag against the report and compares the fixed error byte-for-byte with the command error. The final local mirrors and hosted checks belong to Plan 03.

## Cleanup

Disposable consumer files and the local HTTP listener are owned and removed by the test. The command watchdog is stopped and waited after each child. Process-list inspection is unavailable in this sandbox; all launched command sessions returned. The parent retains the task evidence and handles final cleanup and package verification.
