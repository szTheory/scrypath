# Project Research Summary

**Project:** Scrypath
**Domain:** Read-only, Ecto-native search diagnosis for on-call operators and automation
**Researched:** 2026-12-24
**Confidence:** MEDIUM

## Executive Summary

v1.51 adds one narrow operator capability to Scrypath: a bounded, read-only, versioned diagnosis report for one host-selected schema, callable as a Mix task and through a normal library function from a deployed release. The report should express what each source actually observed, what was unavailable or partial, and which safe investigation to take next. It is a point-in-time view of bounded retained evidence, not a freshness guarantee or an authorization boundary.

Build on existing Elixir, Ecto, Req, Jason, Meilisearch, and optional Oban code without a new runtime dependency. Put source collection and the minimum shared verdict semantics in the packaged core; make thin Mix and host-owned release adapters project the same result. Adapt ScrypathOps to those semantics without moving its fleet or recovery UI into core. The main risks are false-clear results from incomplete evidence, leakage through existing errors or telemetry, and release wrappers that start consumers or terminate a live node. Explicit source states, a closed bounded output projection, host-side least privilege, and a real packaged-consumer check address these risks.

## Key Findings

### Recommended Stack

Keep the current dependency and compatibility policy. No new runtime package is needed; use existing Jason for the versioned JSON projection and existing ExUnit/Req.Test plus fictional fixtures for deterministic proof.

**Core technologies:**
- **Elixir and OTP:** retain the current support range; keep report construction Mix-free and free of VM termination.
- **Ecto, Req, Meilisearch, optional Oban:** reuse current source integrations and report missing/unavailable evidence honestly.
- **Jason and Mix.Task:** serialize an explicit allowlist and provide a thin CLI adapter; keep one JSON document on stdout and diagnostics on stderr.
- **Packaged host release:** expose an ordinary function for a fixed, host-owned wrapper; prove its lifecycle and output in a clean consumer.

See [STACK.md](STACK.md). Do not infer that an `eval` VM has a running Oban instance or start an entire host application just to make the queue appear observed.

### Expected Features

**Must have (table stakes):**
- One schema-scoped report with identical core semantics through Mix and the release-callable function.
- A versioned, bounded contract with explicit source states, observation time, verdict, error/incomplete distinction, and defined exit behavior.
- Partial evidence that preserves a known failure when another source errors or is not observed; clear only when evidence required for that claim is sufficient.
- Allowlisted fields, bounded output and closed next-check codes; no raw structs, secrets, payloads, backend free text, or repair commands by default.
- A clean packaged-consumer/release check and incident guidance for host setup and limits.

**Should have (differentiators):**
- Parity between the operator UI's per-schema meaning and the new report, backed by shared core rules and fixture expectations.
- Incident-shaped deterministic tests, hostile-input canaries, and held-out expected outcomes. A model evaluation may be advisory only.

**Defer (later or excluded):**
- Repairs, retry/reindex dispatch, MCP, connected authentication, per-schema sync configuration, document-freshness guarantees, infrastructure administration, and action audit trails.
- A public multi-backend abstraction or wholesale move of ScrypathOps views into core.

See [FEATURES.md](FEATURES.md). Its 12 current registered scenarios supersede the v1.50 prep's historical count of 11; only scenarios with report-relevant evidence should count as coverage.

### Architecture Approach

Use a bounded collector to retain independent source observations, a pure core decision over normalized facts, and an explicit allowlisted report projection. Mix and release entry points stay thin; ScrypathOps retains fleet scanning, screen composition, filters, and recovery receipts while consuming the shared per-schema semantics. Keep fixtures in their separate dev/test project and test the packaged core independently.

**Major components:**
1. **Core collector and semantic kernel** — bounded source reads, per-source completeness/errors, verdict, and closed next-check codes.
2. **Versioned report projection** — safe, bounded fields and compatibility/error rules; no raw structs or arbitrary backend text.
3. **Mix and release adapters** — stdout/exit translation in Mix; normal return and host-controlled lifecycle in release code.
4. **Ops adapter and proof harness** — semantic parity, deterministic incidents, hostile-input checks, and packaged-consumer verification.

See [ARCHITECTURE.md](ARCHITECTURE.md). Do not copy Ops ranking unchanged: its current row classification ignores truncation. Preserve existing public status behavior while fixing aggregation deliberately.

### Critical Pitfalls

1. **False clear from incomplete evidence** — model observed, not used, unavailable/error, and truncation separately; preserve failures beside missing evidence and test list-specific truncation and scoped-key ambiguity.
2. **Privacy leaks outside JSON serialization** — audit called code, exceptions, Logger, telemetry, HTTP/Ecto instrumentation, stdout, and stderr with canary secrets; make host-owned logging limits explicit.
3. **Read-only overclaim** — document that credentials and invocation authority belong to the host; an unrestricted shell or RPC can still write. Verify actual minimum permissions rather than prescribing untested scopes.
4. **Release lifecycle harm** — avoid implicit whole-app startup and core halting; use fixed host wrappers and test packaged `eval`/RPC behavior, including no unexpected consumers or writes.
5. **Contract and scope ambiguity** — settle verdict/exit precedence, schema/version rules, and partial-success history treatment before wrappers; do not let fixtures imply production security or agent competence.

See [PITFALLS.md](PITFALLS.md) for safeguards and confidence bounds.

## Implications for Roadmap

Keep the adopted v1.51 scope: one read-only, schema-scoped, versioned diagnosis report through Mix and a release-callable function. Start at Phase 202. A coherent six-plan milestone can use three phases with two plans each:

### Phase 202: Evidence Model and Contract (2 plans)
**Rationale:** Both adapters and Ops parity depend on an explicit definition of observed, incomplete, failed, and unused evidence.
**Delivers:** Independent bounded source collection, pure shared verdict/next-check semantics, and the versioned report/exit contract.
**Addresses:** Truthful evidence, partial-result behavior, safe bounded fields.
**Avoids:** False-clear states, erasing sibling evidence, and accidental contract drift.

### Phase 203: Shared Adapters and Ops Parity (2 plans)
**Rationale:** Once semantics are stable, expose the same report through the Mix task and release-callable function, then align the existing per-schema Ops view without moving its UI responsibilities.
**Delivers:** Thin CLI and release adapters, stdout/stderr and process semantics, and Ops parity on shared rules.
**Uses:** Existing Mix, Jason, Ecto/Req integrations, and optional Oban support.
**Avoids:** Mix-only production instructions, implicit consumer startup, live-node halt, and copying truncation-blind UI ranking.

### Phase 204: Incident and Packaged Acceptance (2 plans)
**Rationale:** Deterministic fixtures cannot prove packaging, release boot, privacy paths, or process behavior, so acceptance must exercise both the shared report and an actual clean packaged consumer.
**Delivers:** Scenario/held-out expectations, hostile-input and leakage checks, release smoke, and concise host setup/limits documentation.
**Addresses:** Table-stakes operational proof and actionable uncertainty.
**Avoids:** Treating fixture agreement as deployment proof or a read-only function as an authorization boundary.

### Phase Ordering Rationale

- Define evidence and compatibility semantics before consumers can accidentally fork them.
- Keep the public adapters and Ops aligned around a small core kernel; preserve Ops-only fleet and recovery responsibilities.
- Schedule packaged-release proof early in Phase 203 planning so host startup and Oban assumptions surface before acceptance is nearly complete.
- Keep existing fixture-project boundaries unless implementation-time consumer inventory or measured CI evidence changes the tradeoff; current research supports no disruptive fold.
- Preserve the adopted next-milestone order: v1.52 catalog breadth, then v1.53 announcement readiness. v1.51 research does not justify reordering or broadening those milestones.

### Research Flags

Phases likely needing deeper research during planning:
- **Phase 202:** Resolve whether success-only history truncation makes the overall report incomplete, exact verdict/exit precedence, and what evidence is necessary to claim clear for each sync mode.
- **Phase 203:** Verify a safe release `eval` setup with the actual host configuration, especially whether queue evidence can be read without a running Oban instance; check actual stdout and exit semantics.
- **Phase 204:** Verify permission and leakage coverage against the actual called path and packaged release; use disposable controlled services where permissions require backend-version evidence.

Standard patterns (no broad research phase needed):
- Thin `Mix.Task`, Jason allowlist projection, fixture-driven ExUnit tests, and keeping the optional Ops package out of core are established patterns. Their exact contract and release lifecycle still need targeted verification in the phases above.

## Confidence Assessment

| Area | Confidence | Notes |
|------|------------|-------|
| Stack | MEDIUM | Existing deps and APIs are inspectable; release startup, stdout, exit behavior, and supported host configuration were not exercised. |
| Features | HIGH | Adopted scope and exclusions are explicit; exact verdict names, field set, and exit precedence remain design choices. |
| Architecture | HIGH | Current package boundaries and key code seams were inspected; release integration and chosen shared kernel need implementation proof. |
| Pitfalls | MEDIUM | Strong source-level and primary-doc basis; no runtime, permission, logging, release, or live-service tests were run. |

**Overall confidence:** MEDIUM

### Gaps to Address

- **Queue observation in a release `eval`:** existing inspector uses a running Oban instance and reports no instance honestly. Decide whether a bounded explicitly configured reader is warranted or whether incomplete queue evidence is the supported outcome; do not start workers to manufacture completeness.
- **Verdict and truncation semantics:** distinguish omitted old successes from truncated failure/pending lists and define what each claim requires.
- **Whole-path privacy and permissions:** test canary leakage through logging/telemetry and verify real minimum backend/database permissions; documentation must distinguish library behavior from host controls.
- **Release topology:** establish behavior in a clean packaged consumer, including no unexpected supervision tree, stdout purity, exit status, and no node termination via RPC errors.
- **Adopter value:** no outside-adopter evidence or real agent behavior was tested. Keep deterministic report correctness as the gate; any model eval stays advisory.

### Changes of Mind and Reconciliation

- The v1.50 prep proposed adding a queue reader and treated queue false-clear as a current defect. Current source inspection supersedes that: bounded queue inspection and truncation exist, but the inspector depends on a running Oban instance. The remaining release-context gap is real and narrower.
- The prep's all-or-nothing status concern remains relevant: `Status.fetch/3` can stop on a source error, so sibling evidence preservation requires collector work rather than serialization alone.
- The seed sketch calls for reusing ScrypathOps view modules; package boundaries rule out direct reuse from core. Reconcile this by extracting only shared pure semantics into core and adapting Ops, not by importing Ops into the Hex package.
- Keep the fixtures project separate for this slice. The architecture research found no evidence that a disruptive fold is worth its cost; revisit only on a real second independent consumer, loss of existing uses, or a material measured regression.

## Sources

### Primary (HIGH confidence)
- Repository inspection: `.planning/PROJECT.md`, `.planning/seeds/SEED-005-ai-operable-scrypath.md`, `.planning/research/v1.50-prep/D-agent-cli.md`, and current source under `lib/scrypath/{operator,oban,meilisearch}` and `scrypath_ops/lib/scrypath_ops/`.
- [Mix release documentation](https://mix.hexdocs.pm/Mix.Tasks.Release.html) — release command/runtime boundary.
- [Oban documentation](https://oban.hexdocs.pm/Oban.html) — queue configuration and running-instance assumptions.
- [Jason API](https://jason.hexdocs.pm/Jason.html), [Req API](https://req.hexdocs.pm/Req.html) — existing encoding and HTTP/testing stack.
- [Meilisearch task API](https://www.meilisearch.com/docs/reference/api/async-task-management/list-tasks) and [API keys](https://www.meilisearch.com/docs/reference/api/keys) — bounded task reads and credential scope considerations.
- [Telemetry span documentation](https://telemetry.hexdocs.pm/telemetry.html#span/3) — exception metadata risk.
- [PostgreSQL privileges](https://www.postgresql.org/docs/current/ddl-priv.html) — host-owned database authorization.

### Secondary (MEDIUM confidence)
- [Terraform JSON format](https://developer.hashicorp.com/terraform/internals/json-format) — versioned machine-readable contract precedent.
- [OWASP excessive agency](https://genai.owasp.org/llmrisk/llm062025-excessive-agency/) — downstream least-privilege principle.
- `prompts/elixir-opensource-libs-best-practices-deep-research.md` — local package-boundary and dependency guidance.

---
*Research completed: 2026-12-24*
*Ready for roadmap: yes*
