---
phase: 204-incident-and-packaged-acceptance
plan: "02"
status: complete
subsystem: diagnosis-acceptance
tags: [package, release, permissions, guide]
requires: [incident-oracles, offline-runtime-guard]
provides: [tested-incident-guide, packaged-diagnosis]
tech-stack:
  added: []
  patterns: [isolated-consumer, scoped-runtime, supervised-release]
---

# Phase 204 Plan 02

The operator guide uses a fixed MyApp.Post schema. The process tests extract the quiet Mix command and compile the published wrapper. They exercise all four exit statuses, compare the JSON with the host result and reject an extra output line and a changed target. The README now uses the same offline guard as the golden path. The contract evaluates the example in development mode. The README and docs suite passed after the core suite found both mismatches.

## Packaged acceptance

The explicit acceptance test unpacked the Hex artifact, checked its contract, tagged those bytes locally and checked the installed revision and dependency lock in an independent production build. It compiled the actual guide examples and ran the quiet Mix command, release eval and live RPC. The fresh VM kept the host and Oban stopped. The matching task was visible and the queue was unread with no running instance. RPC observed the seeded pending job with its source-qualified ID. The caller continued and the same node responded again. Jobs and task snapshots matched after the probes.

Meilisearch 1.15 retained the matching success and an unrelated task. The exact-index tasks.get key returned 200 for the matching witness. A missing action returned 403. Wrong-index and unrelated lookups returned 404. Document and task writes returned 403. The denied and hidden reads preserved incomplete evidence. PostgreSQL 16 used a non-owner, non-inheriting role with CONNECT, USAGE on jobs and SELECT on jobs.oban_jobs. Removing USAGE or SELECT left a queue error alongside verified backend evidence. Revoking CONNECT denied a fresh connection. The role lacked memberships, ownership, sequence rights and excess PUBLIC grants. Writes and DDL returned insufficient privilege. The effective grant detector rejected a planted INSERT grant inside a rolled-back transaction.

## Controls and limits

The mismatched guide produced a named failure before the clean run. The ignored RED records are under .gsd/tdd-evidence/204-02/. Zero selection exited 1. The explicit run requires a single executed test, no exclusions or skips and an exact receipt. The coordinator checked the scenario lines package, scoped_witness, mix, fresh_eval, live_rpc, denied_backend, hidden_backend, database_grants, write_denials, unchanged and cleanup.

The initial fixture bound a JSON string instead of an object. The repaired fixture binds the object and checks the stored shape. The review added separate test selection, a private build directory and supervised release cleanup. A planted readiness failure now verifies that the launched process disappears. The final guide and test agree on permissions. These measurements apply to the isolated read-only node with workers, plugins, staging and leadership disabled. The guide describes separate host privileges and the authority of a release shell.

The acceptance check stays opt-in because it builds a clean consumer and uses two isolated services. See the [validation map](204-VALIDATION.md), [security record](204-SECURITY.md) and [review](204-REVIEW.md).

The supervised run took 31.5s with a 21.2s build and 2.5s setup. The final run after README alignment took 86.4s under concurrent verification, with 61.7s for the build and 4.7s for service setup. The explicit check and receipt passed on both runs. The package verifier, named docs checks, standalone live visibility test and backend verifier passed. The guide and incident suite passed with warnings treated as errors.
