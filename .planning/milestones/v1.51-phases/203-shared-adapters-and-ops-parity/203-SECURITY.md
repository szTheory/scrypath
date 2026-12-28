---
phase: "203"
slug: shared-adapters-and-ops-parity
status: verified
threats_open: 0
asvs_level: 1
created: "2026-12-24"
---

# Phase 203 — Security

## Trust boundaries

The command receives schema names and host configuration. The collector reads retained tasks and jobs. The report and the two operator screens expose selected observations. The test infrastructure owns its fictional data, isolated services and capture evidence.

## Threat register

| Threat | Category | Boundary | Severity | Disposition | Mitigation | Status |
|---|---|---|---|---|---|---|
| T-203-01 | Denial of service | Arguments | high | mitigate | Bounded syntax, existing module names and schema validation before reads. Invalid invocations are tested with readers that record every call. | closed |
| T-203-02 | Information disclosure | Command output | high | mitigate | Fixed errors, closed report data and separate stream checks with private input, compiler and runtime sentinels. | closed |
| T-203-03 | Elevation of privilege | Host lifecycle | high | mitigate | Only the terminal command owns exit. Cold process tests check Req-only startup, task GETs, stopped workers and independent Mix-free continuation. | closed |
| T-203-04 | Tampering | Readers to screens | high | mitigate | Shared verdict with fixture tests for missing siblings, empty history, priority and both kinds of cuts. | closed |
| T-203-05 | Information disclosure | HTML | high | mitigate | Escaped identities, static explanations, projected counts and timestamps. Tests reject raw reader messages. | closed |
| T-203-06 | Denial of service | Fleet reads | medium | mitigate | Ordered supervised stream, three concurrent tasks, 15-second timeout and bounded task windows. Tests count source calls. | closed |
| T-203-07 | Tampering | Refresh history | high | mitigate | Verified and partial observations retain separate original times. Whole-row failures and consecutive partial reads preserve dated failure counts. First partial observations carry no historical label. | closed |
| T-203-08 | Tampering | Browser evidence | high | mitigate | [Matched screen evidence](203-UI-EVIDENCE.md) records the checked source and browser identity, viewport, clock, interaction, fixture and file digests. Negative controls reject mismatched records and changes to protected crops and text. | closed |
| T-203-09 | Elevation of privilege | Preview and services | high | mitigate | Preview provenance, seed-disabled restart and scoped disposal. The browser recovery fixture uses only test configuration. | closed |
| T-203-10 | Information disclosure | Phase artifacts | high | mitigate | Fictional inputs, restricted visible text, hashes and redacted credential markers. Full raw local logs remain disposable. | closed |
| T-203-SC | Tampering | Dependencies | high | mitigate | Existing dependencies, lockfiles and the separate fixtures project are unchanged. Catalog adapters compile in dev and test only. | closed |

## Accepted risks

No accepted risks. The Mix command owns a dedicated terminal VM and temporarily captures its standard error. The host API has no global IO changes. The shared review record covers the generated report and the selected fictional evidence. Host logging, custom instrumentation and raw local browser logs require separate handling.

## Audit trail

| Date | Total | Closed | Open | Review |
|---|---:|---:|---:|---|
| 2026-12-24 | 11 | 9 | 2 | Initial review found missing retained evidence and unbound captures. |
| 2026-12-24 | 11 | 11 | 0 | Independent recheck of e7ee1e5e and revised capture evidence confirmed both fixes and connected recovery routes. |

The focused recheck through dc71ea18 confirmed both dated historical references and the updated image manifest. The subsequent catalog boundary check identified two missing probe entries. The names are now fully qualified and present in both probes.

## Sign-off

All registered threats are mitigated. No open blocking findings remain. The security assessment covers the scoped source and evidence, with delivery checks recorded separately.
