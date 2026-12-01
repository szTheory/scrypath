---
schema_version: 1
open_count: 1
waived_count: 0
fixed_count: 1
total_count: 2
last_updated: 2026-12-01T17:54:37.073Z
---

# Broken Windows Ledger

> Cross-phase defect register. With `workflow.windows_enforce` enabled, `/gsd-ship` blocks while `open_count > 0`.
> Waive with `gsd-tools windows waive <id> "<reason>"` (reason required).
> Mark fixed with `gsd-tools windows fixed <id>`.

| id | phase | kind | file | line | description | status | reason | recorded_at | resolved_at |
|----|-------|------|------|------|-------------|--------|--------|-------------|-------------|
| 1 | 164 | unrun-verify | scripts/ci_monitor.cjs |  | Exact-SHA candidate and final closeout remain unrun because automatic approval review rejected the push and CI dispatch pending explicit authorization. | fixed |  | 2026-09-26T03:12:54.942Z | 2026-09-26T14:19:23.250Z |
| 2 | 199 | unrun-verify | .planning/phases/199-documented-path-works/199-RELEASE.md |  | npm run ui:review has not run on the merged Phase 199 code: the retained preview web service was not started because its job pruner would delete 3 discarded jobs; the maintainer has not answered whether it may. | open |  | 2026-12-01T17:54:37.073Z |  |

````json
[
  {
    "id": 1,
    "kind": "unrun-verify",
    "phase": "164",
    "file": "scripts/ci_monitor.cjs",
    "line": null,
    "description": "Exact-SHA candidate and final closeout remain unrun because automatic approval review rejected the push and CI dispatch pending explicit authorization.",
    "status": "fixed",
    "reason": "",
    "recorded_at": "2026-09-26T03:12:54.942Z",
    "resolved_at": "2026-09-26T14:19:23.250Z",
    "milestone": "v1.39"
  },
  {
    "id": 2,
    "kind": "unrun-verify",
    "phase": "199",
    "file": ".planning/phases/199-documented-path-works/199-RELEASE.md",
    "line": null,
    "description": "npm run ui:review has not run on the merged Phase 199 code: the retained preview web service was not started because its job pruner would delete 3 discarded jobs; the maintainer has not answered whether it may.",
    "status": "open",
    "reason": "",
    "recorded_at": "2026-12-01T17:54:37.073Z",
    "resolved_at": null,
    "milestone": "v1.50"
  }
]
````
