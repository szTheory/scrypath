---
phase: 202-evidence-model-and-contract
verified: 2026-12-28T20:31:04Z
status: passed
score: 9/9 must-haves verified
covered_files:
  - .planning/phases/202-evidence-model-and-contract/202-01-PLAN.md
  - .planning/phases/202-evidence-model-and-contract/202-01-SUMMARY.md
  - .planning/phases/202-evidence-model-and-contract/202-02-PLAN.md
  - .planning/phases/202-evidence-model-and-contract/202-02-SUMMARY.md
  - lib/scrypath/meilisearch/tasks.ex
  - lib/scrypath/oban/inspect.ex
  - lib/scrypath/operator/diagnosis.ex
  - lib/scrypath/operator/diagnosis/report.ex
  - lib/scrypath/operator/failed_work/translation.ex
  - lib/scrypath/operator/status.ex
  - test/scrypath/live_operator_verification_test.exs
  - test/scrypath/operator/diagnosis_report_test.exs
  - test/scrypath/operator/diagnosis_test.exs
covered_digest: "v5:sha256:b6e7a0696e239b8edfaa471a54e79a1028f0fec3dbdd1943545b8ef3d2c733f0"
behavior_unverified: 0
overrides_applied: 0
decision_coverage:
  honored: 0
  total: 0
  not_honored: []
re_verification:
  previous_status: passed
  previous_score: 9/9
  gaps_closed: []
  gaps_remaining: []
  regressions: []
advisory:
  - finding: "Phase 203's fresh-host Mix task test exceeded its fixed 120s tag timeout during a cold temp-project dependency compile"
    category: other
    reason: "The test builds a throwaway Mix project and compiles dependencies into a fresh build path; on this machine deps.compile alone measured 61.5s before the host project compiles. Not a phase 202 must-have, artifact or link; phase 203 verification records an independent passing rerun of the same named case."
    evidence_status: "reproduced twice (timeout at 120s); phase 203 verification notes the earlier verifier was interrupted during dependency compilation and cites a passing --trace rerun"
  - finding: "scrypath_version is emitted and included in the exact field set but no test asserts its value or the \"unknown\" fallback"
    category: other
    reason: "Value-pinning would couple the contract test to every release version bump; the encoder bounds the string and falls back to \"unknown\". Shape is pinned, value is not."
    evidence_status: "grep: the only test reference to scrypath_version is the exact top-level key-set assertion in diagnosis_report_test.exs"
---

# Phase 202: Evidence Model and Contract Verification Report

**Phase Goal:** An operator can tell what each source observed, which work needs attention and what to inspect next.
**Verified:** 2026-12-28T20:31:04Z
**Status:** passed
**Re-verification:** Yes — the 2026-12-24 report was stale. Phase 203's commit (`4906310a`) later added `Diagnosis.collect_schema/2`, `Report.valid_invocation?/2`, the public `Scrypath.diagnose/2`, and three public-entry tests to `diagnosis_test.exs`; phase 204's tests exercise the same report. All must-haves were re-checked against current HEAD `14cd570a`.

## Goal Achievement

### Observable Truths

| # | Truth | Status | Evidence |
|---|---|---|---|
| 1 | Source tests distinguish an unused queue, an unread queue, a failed read and truncated history; a sibling failure preserves the other source's evidence; empty cut windows, scoped keys that hide tasks and an unavailable Oban instance exercise the missing-evidence paths. (Roadmap SC1) | ✓ VERIFIED | `diagnosis_test.exs` "each source survives a sibling error" (both directions), "priority, cancellations, queue modes and empty observations remain distinct" (`:unused`, `:observed` empty, both `:error`), "an unavailable Oban instance is unread rather than empty" (`:unread`, `:no_running_instance`), "a cut pending window remains incomplete after a later success supersedes it" (empty cut window), "success-only cuts remain visible and do not block clear". The scoped-key case is the tagged live test, rerun green this pass against Meilisearch v1.15: empty scoped history incomplete, wrong-index key never clears, key without `tasks.get` yields `:error`. |
| 2 | Verdict tests distinguish an invocation error, an incomplete observation and an observed problem; a known problem survives missing evidence; clear requires sufficient evidence per required source in the selected mode; existing status and failed-work contract tests pass. (Roadmap SC2, plan truth) | ✓ VERIFIED | `verdict/1` (diagnosis.ex:48-59) ranks failed/retrying/pending before completeness and requires `visibility: :verified` plus no relevant cuts for clear. Tests: `{:error, _}` for invalid mode, `{:error, :invalid_invocation}` for bad config with no reads, `{:problem, :failed}` with a sibling error, `{:incomplete, nil}` with both errors. `status_test.exs` and `failed_work_test.exs` pass in the focused run. |
| 3 | Incident tests check bounded counts, reason classes and source-qualified references for overlapping IDs; each next check explains what to inspect and why; dispatch or completion alone never establishes document visibility. (Roadmap SC3) | ✓ VERIFIED | `diagnosis_report_test.exs` "preserves known work alongside an unavailable queue" (backend id 9, one reference, `inspect_failed` + `inspect_queue`), "references are numeric, source qualified, deduplicated and independently bounded" (id 9 in both sources stays distinct), "all closed reason classes survive" (transport, validation, backend_rejected, queue_exhausted, unknown). `@checks` (report.ex:9-15) is a closed table of fixed read-only explanations. `202-CONTRACT.md:33` states neither dispatch nor completion proves document visibility, and no code path derives visibility from them. |
| 4 | Contract tests pin format and library version, schema, mode, observation time, environment, types, enumerations, error shapes, compatibility and unknown-version handling; an unset environment reports unknown. (Roadmap SC4) | ✓ VERIFIED | `diagnosis_report_test.exs` asserts the exact top-level key set including `format`/`scrypath_version`, the exact per-source key set, `environment == "unknown"`, `environment: "staging"`, rejection of `format: "9"` and non-`DateTime` `observed_at` with the fixed error object. `diagnosis_incident_test.exs:183-222` pins `schema == "SearchablePost"`, `mode`, and `observed_at == "2026-01-01T00:00:00Z"`. `202-CONTRACT.md` records field types, allowed values, the fixed error shape and the closed-version policy. Version value is shape-bounded, not value-pinned (advisory). |
| 5 | Boundary tests enforce field, list and total output limits and signal omissions; only allowlisted fields appear; raw records, payloads, credentials, URI userinfo, arbitrary backend messages and executable repairs are excluded. (Roadmap SC5) | ✓ VERIFIED | "hostile values never reach the report" plants URI userinfo, API key, payload, raw error and environment markers through the success and error paths and asserts none appear; "byte limit checks encoded JSON including multibyte characters" exercises the real guard at exactly 32,768 and 32,769 bytes; "sampling twenty references..." proves the 20-per-source cap and independent `details_omitted`; the exact key-set assertions pin the allowlist; `@checks` text contains no commands or repairs. |
| 6 | A problem from either source survives a failed sibling read and both source outcomes remain visible. (Plan 01 truth) | ✓ VERIFIED | `diagnosis.ex:23-46` runs both reads inside independent `read/1` guards and `unwrap/2` builds an error observation per source; test asserts `{:problem, :failed}` with `queue.state == :error` and the reverse. |
| 7 | An unused queue, an unread queue, an observed empty queue and a read error are distinguishable. (Plan 01 truth) | ✓ VERIFIED | `queue_observation/1` (diagnosis.ex:154-192) maps `:sync_mode` to `:unused`, other `not_observed_reason` to `:unread`, and observed reads (empty included) to `:observed` with `visibility: :verified`; all four states asserted across the tests above. |
| 8 | Counts and reason classes survive detail omissions, and identical IDs from different sources remain distinct. (Plan 02 truth) | ✓ VERIFIED | `project_source/2` classifies every observed item before sampling, so counts are totals (29 in the test) while references are capped at 20 with `details_omitted`; references carry `source` so backend 9 and queue 9 stay separate. |
| 9 | Every next check explains a read-only investigation and its purpose. (Plan 02 truth) | ✓ VERIFIED | `checks/1` (report.ex:238-257) emits only codes from `@checks`, each with fixed explanatory text; incident and report tests assert the code lists for work plus evidence gaps. |

**Score:** 9/9 truths verified (0 present-but-behavior-unverified).

### Advisory (New Scope, Unevidenced)

| # | Finding | Category | Why Advisory |
|---|---|---|---|
| 1 | Phase 203's `mix scrypath.diagnose` fresh-host test times out at its fixed 120s tag in this environment | other | Not a phase 202 must-have, artifact or link; a throwaway-project cold compile measured 61.5s for dependencies alone before the host compiles. Phase 203's verification records an independent passing rerun of the same case. |
| 2 | `scrypath_version` is not value-pinned by a test | other | Value-pinning would break on every release bump; the encoder bounds the string and falls back to `"unknown"`. Shape and presence are pinned. |

### Required Artifacts

| Artifact | Expected | Status | Details |
|---|---|---|---|
| `lib/scrypath/operator/diagnosis.ex` | Independent collection and pure per-schema verdict | ✓ VERIFIED | 193 lines. Independent guarded reads, per-source observation maps, closed invocation validation before any read, pure `verdict/1`. Wired: `Report.encode/2` calls `Diagnosis.verdict/1`; `Scrypath.diagnose/2` calls `collect_schema/2`. |
| `test/scrypath/live_operator_verification_test.exs` | Real keyed visibility controls | ✓ VERIFIED | 995 lines; `@tag :diagnosis_visibility` case rerun green this pass (1 test, 0 failures) against a disposable keyed Meilisearch v1.15. |
| `lib/scrypath/operator/diagnosis/report.ex` | Explicit versioned projection and bounded encoding | ✓ VERIFIED | 258 lines. Closed field construction, validation before projection, `Jason.encode` then byte guard, fixed error object. Wired into `Scrypath.diagnose/2`. |
| `test/scrypath/operator/diagnosis_report_test.exs` | Contract, incident and privacy checks | ✓ VERIFIED | 257 lines, 9 tests, all green. |
| `.planning/phases/202-evidence-model-and-contract/202-CONTRACT.md` | Format, compatibility and review reference | ✓ VERIFIED | 5,005 bytes; field table, bounds, closed values, error shape, exit mapping, worked example matching the decoded test output, and the keyed-proof/task-vs-document-visibility limits. |

### Key Link Verification

| From | To | Via | Status | Details |
|---|---|---|---|---|
| `diagnosis.ex` | `status.ex` | Shared bounded history read and state summaries | ✓ WIRED | Alias plus `Status.backend_history/4` with `diagnosis: true` (line 27), `Status.summarize_backend/1` (141), `Status.summarize_queue/1` (189). |
| `diagnosis.ex` | `oban/inspect.ex` | Independent `read/3` in the selected mode | ✓ WIRED | Alias plus `Inspect.read(schema, config, opts ++ [diagnosis: true])` (line 33); `inspect.ex` returns `:unused`/`:unread` observations rather than errors. |
| `report.ex` | `diagnosis.ex` | Shared verdict and independent evidence | ✓ WIRED | Alias plus `Diagnosis.verdict(evidence)` (line 40). |
| `diagnosis.ex` | `failed_work/translation.ex` | Existing closed reason classifiers | ✓ WIRED (via `report.ex`) | Diagnosis collects the private `inputs`; `report.ex` aliases `Translation` and calls `classify_backend_error/1` and `classify_queue_job/1` (lines 220-221). The plan named Diagnosis as the caller; the effective caller is the projection module that classifies. Intent (reuse closed classifiers, keep free text private) holds. |

### Data-Flow Trace (Level 4)

Not applicable — this is an internal library/evidence pipeline with no rendered dynamic data. The equivalent trace was run: task pages flow client → bounded page validation → normalization → summaries → verdict → projection; queue rows flow the existing inspector → summaries; absent sources yield null counts, never observed zeroes (`project_source/2` non-observed clause).

### Behavioral Spot-Checks

| Behavior | Command | Result | Status |
|---|---|---|---|
| Focused diagnosis, report, legacy status/failed-work and task suites | `mix test test/scrypath/operator/diagnosis_test.exs test/scrypath/operator/diagnosis_report_test.exs test/scrypath/operator/status_test.exs test/scrypath/operator/failed_work_test.exs test/scrypath/meilisearch/tasks_test.exs` | 86 tests, 0 failures | ✓ PASS |
| Operator directory plus the Mix diagnose task | `mix test test/scrypath/operator/ test/mix/tasks/scrypath_diagnose_test.exs` | 124 tests, 1 failure (the phase 203 fresh-host 120s timeout above) | ✗ FAIL (out of phase scope, advisory) |
| Keyed visibility proof against a disposable authenticated Meilisearch v1.15 | `SCRYPATH_INTEGRATION=1 SCRYPATH_MEILISEARCH_URL=http://127.0.0.1:7700 SCRYPATH_MEILISEARCH_API_KEY=… mix test --only diagnosis_visibility test/scrypath/live_operator_verification_test.exs` | 1 test, 0 failures (8 excluded) | ✓ PASS |
| Formatting | `mix format --check-formatted` | no diff | ✓ PASS |
| Contract example matches decoded output | Read `202-CONTRACT.md:31` against `diagnosis_report_test.exs` assertions | backend id 9 validation, `problem`/`failed`, `inspect_failed` + `inspect_queue`, error text absent — matches | ✓ PASS |

The disposable container (`scrypath-verify-202-meili`) was stopped and removed; no key material was recorded. No probe scripts are declared for this phase.

### Test Quality Audit

| Test File | Linked Req | Active | Skipped | Circular | Assertion Level | Verdict |
|---|---|---|---|---|---|---|
| `test/scrypath/operator/diagnosis_test.exs` | OBS-01, OBS-02, OBS-03 | 14 | 0 | No | Behavioral (state pairs, verdict tuples, read counts) | PASS |
| `test/scrypath/operator/diagnosis_report_test.exs` | OBS-04, RPT-01, RPT-02 | 9 | 0 | No | Value (decoded maps, exact key sets, byte sizes) | PASS |
| `test/scrypath/operator/diagnosis_incident_test.exs` (phase 204, cited for contract values) | OBS-04, RPT-01 | 14 | 0 | No | Behavioral | PASS |
| `test/scrypath/live_operator_verification_test.exs` `:diagnosis_visibility` | OBS-02 | 1 | 0 | No | Behavioral (keyed server, request observation) | PASS (ran) |

**Disabled tests on requirements:** 0. **Circular patterns:** none — expected reason classes, counts and IDs are hand-written literals, not generated from the system under test. **Insufficient assertions:** none observed.

### Requirements Coverage

| Requirement | Source Plan | Description | Status | Evidence |
|---|---|---|---|---|
| OBS-01 | 202-01 | Each source's observation, including unused/unread/failed/truncated; sibling failure preserves evidence | ✓ Satisfied | Truths 1, 6, 7 |
| OBS-02 | 202-01 | Complete vs truncated lists and partial success history; empty cut window, hidden scoped key, unavailable Oban | ✓ Satisfied | Truth 1; tagged live test rerun green |
| OBS-03 | 202-01 | Problem alongside missing evidence; clear needs sufficient evidence; invocation error distinct; legacy contracts kept | ✓ Satisfied | Truth 2; legacy reader test and status/failed-work suites green |
| OBS-04 | 202-02 | Bounded counts, reason classes, source-qualified references; overlapping IDs unambiguous; closed next checks; dispatch/completion never prove document visibility | ✓ Satisfied | Truths 3, 8, 9 |
| RPT-01 | 202-02 | Format/library versions, schema, mode, time, explicit environment; unknown version handling | ✓ Satisfied | Truth 4 (version value advisory only) |
| RPT-02 | 202-02 | Omitted-details signal, output bounds, allowlisted fields, no raw/private/executable content | ✓ Satisfied | Truth 5 |
| FLOW-01 | 202-02 (standing) | Release PR merge / Hex publication requires explicit maintainer approval | ⏳ Future standing obligation | No release or merge is claimed by this phase; tracked at milestone level (REQUIREMENTS.md: Pending) |
| FLOW-02 | 202-01, 202-02 (standing) | Limit public change to the diagnosis function, command and contract; keep dependencies and fixtures project; plan caps | ✓ Satisfied for this phase | Two plans, within the five-plan cap; `git show --stat` on both commits shows no `mix.exs`/`mix.lock` change; the public surface added later is the approved `Scrypath.diagnose/2` and Mix task |
| FLOW-03 | 202-01, 202-02 (standing) | Scoped commits, preserved local edits, local lane mirrors, keyed external contract test, hosted checks | ⏳ In progress (coordinator-owned) | At this HEAD: focused suites and the keyed external test pass; local lane mirrors and hosted checks were owned by the coordinator and recorded in the phase 203/204 artifacts. Not asserted complete here. |
| FLOW-04 | 202-02 (standing) | Milestone-end maintainer review before audit and archival | ⏳ Future standing obligation | Scheduled after Phase 204; the repo is currently paused for milestone review |

All ten IDs assigned to Phase 202 appear in the plans (202-01: OBS-01..03, FLOW-02, FLOW-03; 202-02: OBS-04, RPT-01, RPT-02, FLOW-01..04). No orphaned IDs.

### Decision Coverage

No trackable decisions in CONTEXT.md (query returned `skipped: true, reason: "no trackable decisions"`). The three reversal-cost decisions and seven autonomous choices are nonetheless reflected in the code: failed/retrying/pending precedence and clear requiring verified complete evidence (`verdict/1`), format 0.1 with closed codes and the reserved exit mapping (`@checks`, `202-CONTRACT.md`), and the 32 KiB / 20-per-source bounds with no raw text (`@limit`, `project_source/2`, `@error`).

### Anti-Patterns Found

| File | Line | Pattern | Severity | Impact |
|---|---|---|---|---|
| — | — | None | — | No unreferenced `TBD`/`FIXME`/`XXX`, no disabled tests, no placeholder returns, no console-log-only paths in the inspected phase files. |

## Human Verification

N/A — infrastructure/foundation phase with no user-facing elements. The one behavior-dependent claim (a scoped key cannot clear hidden evidence) was exercised by an automated keyed test this pass rather than deferred to a human.

## Gaps Summary

No implementation gap found. All nine must-have truths hold at current HEAD, all five declared artifacts exist, are substantive and are wired, and every key link resolves. OBS-01 through OBS-04 and RPT-01 through RPT-02 are satisfied. FLOW-02 is satisfied for this phase; FLOW-01, FLOW-03 and FLOW-04 are milestone-level standing obligations that this report does not certify (delivery gates remain coordinator-owned; the milestone review is pending). The two advisory items above are outside this phase's must-haves and do not block.

---

_Verified: 2026-12-28T20:31:04Z_
_Verifier: gsd-verifier_
