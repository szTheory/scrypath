---
phase: 202-evidence-model-and-contract
plan: "01"
subsystem: operator-diagnosis
tags: [meilisearch, oban, evidence, visibility]
requires: [bounded-task-history, bounded-queue-reader]
provides: [independent-evidence, per-schema-verdict]
affects: [diagnosis-report]
tech-stack:
  added: []
  patterns: [independent-bounded-reads, fail-closed-visibility]
key-files:
  created: [lib/scrypath/operator/diagnosis.ex, test/scrypath/operator/diagnosis_test.exs]
  modified: [lib/scrypath/operator/status.ex, lib/scrypath/meilisearch/tasks.ex, lib/scrypath/oban/inspect.ex, test/scrypath/live_operator_verification_test.exs]
key-decisions:
  - A target-index normalized task is a visibility witness; an empty history remains unverified.
  - Relevant cuts prevent clear while success-only cuts remain separately visible.
status: complete
---

# Phase 202 Plan 01: Evidence Model Summary

Independent bounded backend and queue reads retain observed work when the other source fails, and a pure verdict ranks failed, retrying and pending work ahead of incomplete evidence.

Each source records its state, reason, visibility, relevant cuts, success cuts, summarized work and private inputs. The queue distinguishes unused, unread, observed and error states. Diagnosis validates task page shape, exact index identity, task normalization and cursor progress, and caps each window at 1,000. Existing status and failed-work reads keep their original fail-fast paths; queue success-gap details are added only to diagnosis reads.

## Verification

- The initial focused test failed because the collector did not exist; a later malformed-page case failed on a negative total before validation was tightened.
- Formatting and warnings-as-errors compilation passed. The focused diagnosis and legacy status, failed-work and task suites passed (70 tests); three subsequent diagnosis edge cases also passed.
- The tagged live test passed on a disposable authenticated Meilisearch v1.15 server. Target-scoped and master-key reads agreed for empty history, a success and an older failure below newer successes; success truncation was retained. An unrelated-index key did not clear hidden work, and a key without `tasks.get` produced an error. The request observer saw only target-filtered task GETs during collection.
- The disposable server helper stopped its container in its cleanup path. No key material was recorded.

The witness demonstrates the tested server and index-scoped key behavior, not current document visibility or an atomic snapshot; empty history remains incomplete and retained task history can itself be limited by the backend.

## Deviations from Plan

Execution and metadata commits, state updates and broader lane mirrors are owned by the coordinating agent for this shared checkout. No dependencies were added.

## Self-Check: PASSED

All listed implementation and test files exist and the focused checks above passed.
