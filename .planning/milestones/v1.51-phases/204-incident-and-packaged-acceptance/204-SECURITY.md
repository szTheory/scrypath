---
phase: "204"
slug: incident-and-packaged-acceptance
status: verified
threats_open: 0
asvs_level: 1
created: "2026-12-24"
---

# Phase 204 security

The independent security review closed all eight controls. The host owns its runtime configuration, credentials, logging and release access. The wrapper limits the schema it selects. An unrestricted release shell retains the authority of the host.

| Control | Evidence | Disposition |
|---|---|---|
| T-204-01 | Synthetic private inputs and planted failures test report fields, streams, logs and subscribed telemetry. | Closed |
| T-204-02 | The call ledger checks the precise read path. State snapshots and planted mutations catch unexpected access. | Closed |
| T-204-03 | Removing the runtime guard breaks the offline test. Development and production retain the documented settings. | Closed |
| T-204-04 | The packaged wrapper selects a fixed schema. A changed RPC target fails the guide check. | Closed |
| T-204-05 | Live witnesses, missing grants, denied writes and a rolled-back INSERT grant exercise the same effective privilege detector. | Closed |
| T-204-06 | A private directory, filtered child environment, runtime-only credentials and both stream checks isolate the disposable consumer. | Closed |
| T-204-07 | A foreground supervisor owns the process group. The planted readiness failure confirms the process exits. The normal run requires successful stop, process exit and empty service labels. | Closed |
| T-204-SC | The consumer checks the installed artifact revision and locked dependency entries. The repository adds no dependency. | Closed |

The review initially held the phase for overgrant detection, credential handling and cleanup. The recheck cleared those findings after the real release rerun and failed-readiness control. [Review record](204-REVIEW.md) and [acceptance evidence](204-02-SUMMARY.md).
