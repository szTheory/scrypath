---
phase: 202-evidence-model-and-contract
plan: "02"
subsystem: operator-diagnosis
tags: [report, privacy, compatibility]
requires: [independent-evidence, per-schema-verdict]
provides: [bounded-diagnosis-report, report-contract]
affects: [diagnosis-entry-points]
tech-stack:
  added: []
  patterns: [explicit-projection, closed-codes, bounded-json]
key-files:
  created: [lib/scrypath/operator/diagnosis/report.ex, test/scrypath/operator/diagnosis_report_test.exs, .planning/phases/202-evidence-model-and-contract/202-CONTRACT.md]
  modified: [lib/scrypath/operator/failed_work/translation.ex]
key-decisions:
  - Source-qualified decimal references are sampled independently of counts and evidence cuts.
  - The report never copies raw source errors and uses fixed read-only checks.
status: complete
---

# Phase 202 Plan 02: Diagnosis report summary

The internal report projects independent observations into one versioned, bounded JSON document. Known work wins over missing evidence while both source states remain visible. Closed reason classes reuse the existing translators without constructing recovery data; input indexing avoids repeated scans. Unavailable counts remain null, and source cuts, success gaps and detail omissions are separate.

## Verification and review

- Red-first incident failed because the report module was absent. Boundary tests then exposed invalid-ID classification loss and an incorrect byte fixture; both were corrected. A later contract case exposed acceptance of an unknown unread reason, which was corrected.
- Formatting and the focused report, diagnosis, status, failed-work and Meilisearch task suites passed: 81 tests. The size guard was exercised on valid encoded JSON at exactly 32,768 and 32,769 bytes, including multibyte characters. These boundary documents exercise the guard directly rather than being reachable complete report shapes.
- Review checked closed projection, source-qualified IDs, class counts, hostile errors, no dynamic atom creation, bounded schema and ID values, and legacy translator behavior. No new dependencies or mutation actions were introduced.
- The contract records the exit mapping for the future command and requires consumers to validate their own boundary. This phase does not implement an external document parser or command. Keyed visibility proof and history/atomicity limits are documented in the contract and Plan 01.

## Deviations from Plan

Execution commits, metadata updates, broader local lane mirrors and hosted checks are owned by the coordinating agent in this shared checkout. No commits were created by this executor. The runtime budget guard was tested directly with encoded JSON because the tightly bounded report fields cannot be expanded to the boundary without introducing an artificial field.

## Self-Check: PASSED

The implementation, test and contract files exist and the focused checks passed. The coordinating agent will perform final integration review and verification on the committed tree.
