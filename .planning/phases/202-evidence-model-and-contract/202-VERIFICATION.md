---
phase: 202-evidence-model-and-contract
verified: 2026-12-24T22:34:40Z
status: passed
score: 9/9 must-haves verified
behavior_unverified: 0
overrides_applied: 0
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
covered_digest: "v4:sha256:efaea27c2c2abb8a9b307e38ee3df0156f6e4d80b61d44149f257f1add58c8e7"
---

# Phase 202: Evidence Model and Contract Verification Report

**Goal:** An operator can tell what each source observed, which work needs attention and what to inspect next.

**Status:** passed for the internal evidence model and report contract. This is not a claim that the phase's broader integration and delivery gates are complete: the coordinator owns the remaining mounted retry and hosted checks. Phase 203 owns operator entry points; Phase 204 owns packaged and whole-path acceptance.

**Re-verification:** No, initial verification.

## Observable Truths

| # | Truth | Status | Evidence |
|---|---|---|---|
| 1 | Source tests distinguish unused, unread, failed and truncated observations; sibling failures preserve evidence, including empty cuts, hidden keys and unavailable Oban. | VERIFIED | `diagnosis.ex` collects both reads independently; `diagnosis_test.exs` exercises sibling errors, unused and unread queues, and empty pending cuts. The tagged live test compares scoped and master-key reads, and checks hidden and denied reads. |
| 2 | Verdict tests distinguish invocation errors, incomplete observations and problems; clear requires sufficient evidence, and legacy callers keep their contracts. | VERIFIED | `verdict/1` ranks failed, retrying and pending before completeness; tests exercise errors, missing visibility, cuts and legacy fail-fast order. |
| 3 | Incident tests check bounded counts, reason classes, source-qualified references and explanatory read-only next checks; task completion does not establish document visibility. | VERIFIED | `Report.project_source/2` and `checks/1` project classes and fixed checks; report tests assert overlapping IDs, counts and incident checks. Contract explicitly limits task evidence. |
| 4 | Contract tests pin versions, schema, mode, time, environment, types, codes, errors and unknown-version handling. | VERIFIED | `Report.encode/2` validates its input and emits version 0.1; contract and report tests specify and check field sets, unknown environment, invalid options and unknown format. Future consumers must validate their own input. |
| 5 | Boundary tests enforce bounds and omissions, and exclude private data and executable repairs. | VERIFIED | IDs are validated and capped at 20 per source; final encoding goes through the 32,768-byte guard. Tests check omission, hostile values, fixed errors and encoded-byte boundaries; permitted checks are fixed explanatory text. |
| 6 | A problem survives a failed sibling read with both outcomes visible. | VERIFIED | `diagnosis_test.exs` exercises both failure directions and asserts source states and priorities. |
| 7 | An unused queue, unread queue, observed empty queue and read error are distinct. | VERIFIED | `queue_observation/1` and diagnosis tests distinguish these states; an observed empty queue has observed counts, unavailable sources have null counts. |
| 8 | Counts and reason classes survive detail omissions; IDs from different sources remain distinct. | VERIFIED | Report classifies all observed items before sampling and emits per-source references; report tests assert numeric ordering, collision and omission. |
| 9 | Each next check explains a read-only investigation and purpose. | VERIFIED | The closed `@checks` table supplies fixed explanations and the incident test checks both work and evidence-gap codes. |

**Score:** 9/9 truths verified. Roadmap criteria include the remaining plan truths about clear evidence, versioned outcomes, byte bounds and legacy results.

## Artifacts and Wiring

All five declared artifacts exist and are substantive. The collector calls `Status.backend_history/4`, both status summarizers and `Inspect.read/3`; the report calls `Diagnosis.verdict/1` and the existing `Translation` classifiers. Tests exercise collection through report decoding and a real keyed backend. The contract documents the format and its limits. The automatic link checker reported four false negatives because it looks for target filenames; actual Elixir module aliases and calls establish the links. The plan's classifier link names Diagnosis as the source, while the actual and appropriate caller is its Report module.

Task pages flow from the client through bounded validation, normalization and summaries to the verdict and report. Queue reads flow through the existing inspector and summaries; absent sources do not become observed zeroes. Private source inputs are used for closed classifications and are not projected to JSON.

## Behavioral Evidence and Limits

The coordinator independently reports 118 focused tests and local Dialyzer passed after the unreachable read branch was removed. Core, backend, package, Ops and repository mirrors passed on the prior head; the tagged scoped-key comparison passed on disposable authenticated Meilisearch v1.15, and strict Credo passed. The mounted local retry and required hosted checks remain pending. This verifier inspected the change, named tests and assertions but did not rerun tests or services, as directed. The live test asserts scoped and master task IDs and cuts agree, hidden or denied history does not clear, and collection uses target task GETs. This is evidence for the tested server and scope, not proof of atomic reads or document visibility.

The byte-limit test uses valid encoded JSON at exactly 32,768 and 32,769 bytes directly through the actual guard; these fixtures are not complete reachable report shapes. The report's tighter fields and reference caps limit complete documents independently. No probe scripts were declared for this phase.

## Requirements Coverage

| Requirement | Status | Evidence or scope |
|---|---|---|
| OBS-01, OBS-02 | Satisfied | Independent observations, cuts, unread queue and scoped-key controls above. |
| OBS-03 | Satisfied | Verdict and legacy failure-order tests above. |
| OBS-04 | Satisfied | Source-qualified references, counts, classifications and closed checks above. |
| RPT-01, RPT-02 | Satisfied | Versioned projection, fixed error, contract and boundary tests above. |
| FLOW-02 | Satisfied for this phase | Two plans; implementation remains internal, reuses existing dependencies and classifiers. |
| FLOW-03 | In progress | Keyed test and the core, backend, package, Ops and repository mirrors passed on the prior head; coordinator owns the mounted retry and exact-head hosted checks. These delivery gates are not asserted complete here. |
| FLOW-01, FLOW-04 | Future standing obligations | Release approval and publication verification apply only if release occurs; milestone review is explicitly scheduled after Phase 204. |

All requirements assigned to Phase 202 occur in the plans; no orphaned IDs found. No release or milestone review is claimed.

## Quality and Decision Coverage

No unreferenced `TBD`, `FIXME` or `XXX` markers or disabled-test patterns were found in the inspected phase source and test files. The tests assert specific outcomes and decoded values, including explicit negative controls, rather than just object existence. No circular expected-value generation was found in the phase test files. The decision-coverage query returned: No trackable decisions in CONTEXT.md.

## Human Verification

None for this infrastructure phase. The remaining delivery checks are automated work owned by the coordinator, not human acceptance. The separate milestone-end maintainer review remains required at the later boundary.

## Gaps

No implementation gap found. Completion and progression remain subject to the coordinator's outstanding delivery gates; this report does not certify those checks.

_Verified: 2026-12-24T22:34:40Z_
_Verifier: gsd-verifier_
