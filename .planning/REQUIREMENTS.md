# Requirements: Scrypath v1.51 Agent diagnosis

**Defined:** 2026-12-24

The [adopted first slice](seeds/SEED-005-ai-operable-scrypath.md) gives an operator or agent a bounded, read-only diagnosis of one schema. The [research](research/v1.51/SUMMARY.md) updates the November proposal against the shipped code.

## v1 Requirements

### Evidence and verdict

- [x] **OBS-01**: An operator can see what Meilisearch and the queue each observed, including an unused queue, an unread queue, a failed read and a truncated history. A source failure preserves the other source’s evidence.
- [x] **OBS-02**: The report distinguishes complete lists from truncated lists and partial success history. Tests cover an empty cut window, a scoped key that hides evidence and an unavailable Oban instance.
- [x] **OBS-03**: An observed problem remains visible alongside missing evidence. A clear verdict requires sufficient evidence for every required source. Tests distinguish incomplete observation, an operational problem and an invocation error. Existing public status and failed-work callers retain their contracts.
- [x] **OBS-04**: An operator can identify affected work by bounded counts, reason classes and source-qualified references. A collision between queue and backend IDs remains unambiguous. Closed next-check codes explain what to inspect and why. Dispatch or completion alone never establishes document visibility.

### Report contract

- [x] **RPT-01**: A consumer can identify the format and library versions, schema, sync mode, observation time and explicit environment. An unset environment reads as unknown. Contract tests pin required types, enumerations, error shapes, compatibility rules and handling of unknown versions.
- [x] **RPT-02**: An operator can tell when details were omitted. Tests enforce field, list and total output bounds. Only allowlisted fields reach the report. Raw records, payloads, credentials, URI userinfo, arbitrary backend messages and executable repair instructions stay out.

### Entry points and operator parity

- [x] **CLI-01**: A Mix caller can request one schema’s diagnosis as a single JSON document on stdout. Process tests check documented exit outcomes for clear, problem, incomplete and tool error, including diagnostic output on stderr.
- [x] **CLI-02**: A deployed host can call the same diagnosis function without Mix. It returns normally, starts no host application or workers and never halts a node. Given the same source evidence and clock, both entry points produce equivalent reports.
- [x] **OPS-01**: Search health and the report agree on the per-schema verdict for matching evidence, including partial history. Automated checks cover the affected screens and preserve fleet and recovery behavior.

### Acceptance and guidance

- [x] **EVAL-01**: Deterministic incident tests and held-out cases check verdicts, source states, work references and next checks. Include unread queues, pending reindex, overlapping IDs, missing history and hostile text. Model scoring remains advisory.
- [x] **EVAL-02**: Sentinel tests cover report data, failures, stdout, stderr, library logs and telemetry. The guide identifies host-owned logging and instrumentation limits. Tests detect unexpected mutations and calls outside the documented read path.
- [x] **REL-01**: A clean consumer builds a release from the package and exercises the fixed host wrapper with a keyed backend and read-only database access. Verify minimum permissions, expected output and process behavior, fresh evaluation without a running queue and a live-node invocation that leaves the node running.
- [x] **DOC-01**: An operator can follow a tested incident guide for Mix and releases. It explains schema allowlisting, credential scope, bounded evidence, exit behavior, missing observations and the authority of an unrestricted shell. The setup keeps the test stub from being overwritten by runtime configuration.

### Standing rules

- [ ] **FLOW-01**: Any Hex publication or release PR merge requires explicit maintainer approval. Release verification follows publication.
- [ ] **FLOW-02**: Limit the public change to the approved diagnosis function, command and contract. Keep existing dependencies and the separate fixtures project. Ask before extending the scope or passing seven plans. Cap each phase at five plans.
- [ ] **FLOW-03**: Use scoped commits, preserve local config and state edits, run local lane mirrors before pushing and record skips. Use keyed external contract tests, required hosted checks and the Ops UI review route for affected screens.
- [ ] **FLOW-04**: Offer the maintainer the milestone-end review after the final phase and before audit and archival.

## Future Requirements

- Catalog breadth remains v1.52, followed by announcement readiness in v1.53.
- Separately authorize guarded recovery actions, connected operator access and per-schema configuration before implementation.

## Out of Scope

- Writes, retries, promotion, reindex, settings changes and executable repair suggestions. The report provides investigation steps only.
- MCP, agent authentication, an unrestricted remote command interface, new backend abstractions and fleet-wide diagnosis.
- Document consistency guarantees and recovery proofs from task history alone.
- Unrelated UI work and broad documentation changes. Carry forward the open promotion and review items in the v1.50 audit.

## Traceability

| Requirement | Phase | Status |
| --- | --- | --- |
| OBS-01 | Phase 202 | Complete |
| OBS-02 | Phase 202 | Complete |
| OBS-03 | Phase 202 | Complete |
| OBS-04 | Phase 202 | Complete |
| RPT-01 | Phase 202 | Complete |
| RPT-02 | Phase 202 | Complete |
| FLOW-01 | Phase 202 | Pending |
| FLOW-02 | Phase 202 | Pending |
| FLOW-03 | Phase 202 | Pending |
| FLOW-04 | Phase 202 | Pending |
| CLI-01 | Phase 203 | Complete |
| CLI-02 | Phase 203 | Complete |
| OPS-01 | Phase 203 | Complete |
| EVAL-01 | Phase 204 | Complete |
| EVAL-02 | Phase 204 | Complete |
| REL-01 | Phase 204 | Complete |
| DOC-01 | Phase 204 | Complete |
