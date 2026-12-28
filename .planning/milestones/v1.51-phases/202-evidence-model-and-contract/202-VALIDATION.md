---
phase: "202"
slug: "evidence-model-and-contract"
status: validated
nyquist_compliant: true
wave_0_complete: true
created: "2026-12-24"
---

# Phase 202 — Validation Strategy

> Coverage map reconstructed from both completed plan summaries and the current focused tests. The coordinating agent reports 111 focused tests, the tagged keyed integration rerun, and strict Credo passing; this audit did not rerun tests or services.

## Test Infrastructure

| Property | Value |
|----------|-------|
| **Framework** | ExUnit (Elixir/Mix) |
| **Config file** | `mix.exs` and project test configuration |
| **Quick run command** | `mix test test/scrypath/operator/diagnosis_test.exs test/scrypath/operator/diagnosis_report_test.exs` |
| **Full suite command** | `mix test` |
| **Estimated runtime** | Not established by this audit |

## Sampling Rate

- After each implementation task, run its focused command below.
- After each plan, run the listed combined regression command.
- Before phase verification, run `mix format --check-formatted` and the required focused suites.
- Summary files report green focused runs. This validation audit did not execute commands.

## Per-Task Verification Map

| Task ID | Plan | Wave | Requirement | Threat Ref | Secure Behavior | Test Type | Automated Command | File Exists | Status |
|---------|------|------|-------------|------------|-----------------|-----------|-------------------|-------------|--------|
| 202-01-01 | 01 | 1 | OBS-01, OBS-03, FLOW-02 | T-202-02 | Retain each source's observed problem across sibling read failure; keep legacy readers fail-fast | unit | `mix test test/scrypath/operator/diagnosis_test.exs test/scrypath/operator/status_test.exs test/scrypath/operator/failed_work_test.exs` | ✅ | ✅ green |
| 202-01-02 | 01 | 1 | OBS-01, OBS-02, OBS-03 | T-202-01, T-202-02 | Require positive scoped visibility and complete relevant windows; preserve success cuts, cancellation mapping and unread queue reasons | unit | `mix test test/scrypath/operator/diagnosis_test.exs test/scrypath/operator/status_test.exs test/scrypath/operator/failed_work_test.exs test/scrypath/meilisearch/tasks_test.exs` | ✅ | ✅ green per summary |
| 202-01-03 | 01 | 1 | OBS-02, OBS-03 | T-202-01 | Compare scoped-key reads with master-key history and prove hidden/denied history cannot clear | integration | `SCRYPATH_INTEGRATION=1 SCRYPATH_MEILISEARCH_URL=http://127.0.0.1:7700 mix test --only diagnosis_visibility test/scrypath/live_operator_verification_test.exs` | ✅ | ✅ green per summary |
| 202-02-01 | 02 | 2 | OBS-03, OBS-04, RPT-01, RPT-02 | T-202-03 | Decode incident reports; preserve source states, counts/reasons, read-only checks and closed reason classes without copying private errors | unit | `mix test test/scrypath/operator/diagnosis_report_test.exs test/scrypath/operator/failed_work_test.exs` | ✅ | ✅ green |
| 202-02-02 | 02 | 2 | OBS-04, RPT-02 | T-202-03, T-202-04 | Bound and qualify references, preserve counts and verdict under sampling, reject invalid values, and enforce byte limit | unit | `mix test test/scrypath/operator/diagnosis_report_test.exs` | ✅ | ✅ green per summary |
| 202-02-03 | 02 | 2 | RPT-01, RPT-02, FLOW-02 | T-202-03, T-202-04 | Pin report fields, closed values, safe errors and documented version contract | unit + docs review | `mix format --check-formatted && mix test test/scrypath/operator/diagnosis_report_test.exs test/scrypath/operator/diagnosis_test.exs test/scrypath/operator/status_test.exs test/scrypath/operator/failed_work_test.exs test/scrypath/meilisearch/tasks_test.exs` | ✅ | ✅ green |

## Gap Findings

- **202-01-01 — legacy fail-fast behavior: filled.** The new test exercises both `Scrypath.Operator.Status.fetch/3` and `Scrypath.Operator.FailedWork.fetch/3`: a backend error is returned and the queue is not called; with a successful backend read, a queue error is returned. Both source call order and error preservation are observable through the test messages and result assertions.
- **202-02-01 / 202-02-03 — disclosure boundary breadth: filled.** The new hostile-input test injects distinct URI-userinfo, credential, raw-record, error and environment markers through source inputs and invocation errors, then asserts none appears in the JSON. The existing invalid-options/source-code test separately checks fixed safe error output for malformed report inputs.
- **202-02-02 — exact full-document byte boundary:** The summary records a direct `Report.bounded/2` test at exactly 32,768 and 32,769 bytes, including multibyte text. It explicitly says these are valid JSON boundary fixtures, not complete report shapes. The guard itself is covered; a maximum-shaped complete report is not. Keep this as a documented limitation unless a valid full report fixture can reach the boundary without adding an artificial field.

## Wave 0 Requirements

Existing Mix/ExUnit infrastructure is present. No framework installation or new fixture setup is required. The two partial items above are test additions, not infrastructure gaps.

## Manual-Only Verifications

| Behavior | Requirement | Why Manual | Test Instructions |
|----------|-------------|------------|-------------------|
| Explicit maintainer approval before release PR merge/publication and follow-up release verification | FLOW-01 | Approval and publication are external release-process decisions, not library behavior | At release time, verify approval is recorded before merge/publication and complete the documented post-publication verification. |
| Milestone-end maintainer review | FLOW-04 | Requires the maintainer's review of the milestone deliverable | Offer the required review after Phase 204 and before milestone audit/archive; record feedback before continuing. |

FLOW-03 (scoped commits, preservation of local state, lane mirrors, hosted checks and UI review route) is workflow evidence rather than a behavior of the Phase 202 code. The coordinating agent owns those checks and records.

## Validation Sign-Off

- [x] All six planned tasks have automated verify commands.
- [x] Test infrastructure exists and all cited test files are present.
- [x] Summary artifacts report green focused checks, including the tagged keyed integration check.
- [x] Legacy fail-fast ordering and adversarial hostile-input redaction have executable coverage.
- [x] `nyquist_compliant: true` — all planned automated tasks are covered by tests with green results reported by the coordinating agent.

**Approval:** validated 2026-12-24
