---
phase: "202"
slug: evidence-model-and-contract
status: verified
threats_open: 0
asvs_level: 1
created: "2026-12-24"
---

# Phase 202 — Security

## Trust Boundaries

The collector reads task pages and job rows under host credentials. The encoder publishes only the bounded diagnosis projection. The host owns authorization, logging and instrumentation.

## Threat Register

| Threat ID | Category | Component | Severity | Disposition | Mitigation | Status |
| --- | --- | --- | --- | --- | --- | --- |
| T-202-01 | Tampering | Task history | high | mitigate | Reject missing visibility, wrong-window states, incomplete totals, empty continuations and conflicting terminal states. Scoped-key controls and contradictory-page tests cover the false clears. | closed |
| T-202-02 | Denial of service | Queue | medium | mitigate | Oban keeps the state caps and shared deadline. The sibling read survives failure. | closed |
| T-202-03 | Disclosure | Report | high | mitigate | Allowlisted fields, fixed errors, closed classes, bounded references and byte limit. Hostile-input tests cover credentials, URI userinfo, records and raw errors. | closed |
| T-202-04 | Tampering | Report | high | mitigate | Validate modes, source states and required lists. Reject unsupported formats and codes. | closed |
| T-202-SC | Tampering | Dependencies | high | mitigate | Existing Jason dependency. No manifest or lock changes. | closed |

## Accepted Risks Log

No accepted risks.

## Security Audit Trail

| Audit Date | Threats Total | Closed | Open | Run By |
| --- | --- | --- | --- | --- |
| 2026-12-24 | 5 | 3 | 2 | Security auditor |
| 2026-12-24 | 5 | 4 | 1 | Security auditor after the first repair |
| 2026-12-24 | 5 | 5 | 0 | Security auditor after the terminal-state regression |

## Sign-Off

All registered threats have mitigations. The final review confirmed the merge guard preserves legitimate unfinished-to-finished transitions. The coordinator reran the focused and keyed checks. Phase 204 still owns whole-path leakage and minimum permission proof.
