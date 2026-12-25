# Phase 203: Shared Adapters and Ops Parity — Research

<user_constraints>
## User Constraints (from CONTEXT.md)

### Locked Decisions

### Public interfaces

- The maintainer approved `Scrypath.diagnose(schema, opts \\ [])` returning `{outcome, json}` and `mix scrypath.diagnose Schema --json`. Use host configuration, accept no credentials on the command line and start no host workers. Only the Mix command maps outcomes to process exit codes. — **Reversibility:** costly — public callers and scripts depend on these conventions.

### Search health

- The maintainer approved sharing the report’s verdict and independent observations, preserving layout and recovery links, and showing evidence gaps alongside known problems. — **Reversibility:** costly — it determines which rows can show Clear.

### Decided autonomously

- [CLI] Q: "How should the task resolve schema names?" → Selected: "Resolve existing modules only and validate the schema before reading" — the resolver is private.
- [CLI] Q: "How should the task handle unsafe input?" → Selected: "Reject extra input with the fixed error document, without echoing arguments" — the parser is local.
- [Runtime] Q: "Which applications should start?" → Selected: "Use the minimum library startup for the Mix process and leave host lifecycle to the caller" — startup implementation is local.
- [Ops] Q: "What should the fleet scan read?" → Selected: "One independent collection per schema, preserving bounded concurrency and retained observations" — internal adapters can change.
- [Ops] Q: "How should uncertainty appear?" → Selected: "Use existing condition text and progress layout, with source-specific gaps readable without color" — presentation follows the existing design.
- [Testing] Q: "How should parity be tested?" → Selected: "Compare responses and rendered UI against identical source evidence and clock, including both sibling failure directions" — cases can grow.

### the agent's Discretion

Keep format 0.1 unchanged. Preserve the current status and recovery APIs, fixture separation and existing token system. Prefer a single decision function and avoid repeated backend calls.

### Deferred Ideas (OUT OF SCOPE)

No write actions, new credentials, connected CLI or per-schema sync configuration. Packaged release proof and full incident guidance remain Phase 204.
</user_constraints>

**Researched:** 2026-12-24
**Domain:** Elixir operator adapters, process lifecycle, and shared read-only diagnosis
**Confidence:** HIGH for repository seams; MEDIUM for startup details pending process proof.

<phase_requirements>
## Phase Requirements

| ID | Description | Research support |
| --- | --- | --- |
| CLI-01 | A Mix caller can request one schema’s diagnosis as a single JSON document on stdout. Process tests check documented exit outcomes for clear, problem, incomplete and tool error, including diagnostic output on stderr. | Thin parser and isolated child-process tests; fixed report error and explicit exit mapping. [VERIFIED: .planning/REQUIREMENTS.md:23-24] |
| CLI-02 | A deployed host can call the same diagnosis function without Mix. It returns normally, starts no host application or workers and never halts a node. Given the same source evidence and clock, both entry points produce equivalent reports. | Shared collector/encoder; separate lifecycle and process ownership. [VERIFIED: .planning/REQUIREMENTS.md:23-24] |
| OPS-01 | Search health and the report agree on the per-schema verdict for matching evidence, including partial history. Automated checks cover the affected screens and preserve fleet and recovery behavior. | One collected evidence value supplies verdict and display; compare rendered screens against independent expected cases. [VERIFIED: .planning/REQUIREMENTS.md:25-25] |
</phase_requirements>

## Summary

Phase 202 already owns independent evidence reads, verdict precedence and a closed report projection. Make both public entry points thin adapters over that implementation and use its collected observations directly in Ops. Do not invoke the existing all-or-nothing status call and then collect again: the two snapshots can differ and double backend traffic. [VERIFIED: lib/scrypath/operator/diagnosis.ex:7-52] [VERIFIED: scrypath_ops/lib/scrypath_ops/posture.ex:85-109]

The current posture row assumes both status sections exist, and its classification ignores source visibility and relevant history cuts. Adapting just the badge cannot preserve sibling failures, retained source times or fleet counts; adapt the full row projection and its consumers while retaining current public status/recovery APIs. [VERIFIED: scrypath_ops/lib/scrypath_ops/posture.ex:254-265] [VERIFIED: scrypath_ops/lib/scrypath_ops/posture.ex:348-391]

**Primary recommendation:** Test a minimal Mix boot in a fresh process and derive every report and Ops row from a single collector invocation; never start a host supervision tree to manufacture queue evidence. [ASSUMED]

## Architectural Responsibility Map

| Capability | Primary tier | Secondary tier | Rationale |
| --- | --- | --- | --- |
| Source reads and verdict | Core library | Backend and queue | Existing collector reads independently and owns the shared verdict. [VERIFIED: lib/scrypath/operator/diagnosis.ex:7-52] |
| JSON and process exit | Core report / Mix task | Host process | Report is pure projection; process status belongs to the command. [VERIFIED: lib/scrypath/operator/diagnosis/report.ex:18-59] |
| Fleet and presentation | Ops application | Core library | Existing posture scans, retains references and renders both screens. [VERIFIED: scrypath_ops/lib/scrypath_ops/posture.ex:51-109] |

## Project Constraints (from AGENTS.md)

- Keep work on the current checkout; preserve unrelated edits, current public status and recovery behavior, fixture separation and scope. Use no additional dependencies. Follow `CONTRIBUTING.md` lane mirrors, cheap checks first, and the affected Ops UI review route. [VERIFIED: AGENTS.md]
- Maintain the existing token system, progress layout, recovery links and accessible source-specific text. A screen is called a screen; story notes describe operator intent and observation. [VERIFIED: AGENTS.md]
- Hex publication and release PR merges require explicit maintainer approval. Phase 204 owns packaged acceptance and the complete incident guide. [VERIFIED: .planning/ROADMAP.md:46-53] [VERIFIED: .planning/phases/203-shared-adapters-and-ops-parity/203-CONTEXT.md]

## Standard Stack

Use the repository's existing Elixir, Mix, Jason, ExUnit, Req and optional Oban integrations; no install is planned. [VERIFIED: .planning/research/v1.51/SUMMARY.md] The local OSS reference favors stable public APIs, small dependency sets and documentation included in the package. [VERIFIED: prompts/elixir-opensource-libs-best-practices-deep-research.md]

## Architecture Patterns

```mermaid
flowchart LR
  A[Mix arguments] --> B[Validate existing schema and options]
  H[Host library call] --> C[Resolve host config]
  B --> C
  O[Ops allowlist scan] --> C
  C --> D[One independent collector per schema]
  D --> E[Backend observation]
  D --> F[Queue observation]
  E --> G[Shared verdict]
  F --> G
  G --> I[Report encoder]
  I --> J[Host tuple]
  I --> K[Mix stdout and exit]
  G --> L[Ops row, gaps, fleet and retained references]
```

### Entry point and lifecycle

1. Split report-only and collector-only options before `Scrypath.Config.resolve!/1`, following the existing operator boundary; map invalid options, config exceptions and collector failures to the fixed encoder error without disclosing the input. `resolve!/1` merges defaults, repo config and explicit options. [VERIFIED: lib/scrypath/operator.ex:12-33] [VERIFIED: lib/scrypath/config.ex:11-36] [VERIFIED: lib/scrypath/operator/diagnosis/report.ex:18-59]
2. Parse exactly the approved one-schema JSON form. Reject unknown flags, extra operands, malformed names and credentials without reflecting them. Resolve only existing module atoms, then ensure the module is loaded and exposes the schema marker before any backend read. Do not use user input to create atoms. [VERIFIED: lib/scrypath/operator/diagnosis.ex:54-71]
3. `mix app.start --no-start` compiles and loads without starting applications; runtime config is loaded by `mix app.config`. Use these or an equivalent verified boot path, and start only actual library dependencies needed by reads. The exact minimal set and stdout behavior must be established in fresh child-process tests; build/compiler messages can otherwise corrupt stdout. [CITED: https://mix.hexdocs.pm/1.15.7/Mix.Tasks.App.Start.html] [CITED: https://mix.hexdocs.pm/Mix.Tasks.Loadconfig.html] [ASSUMED]
4. The Mix wrapper alone owns process exit translation. Test it in OS processes, including exceptions, stderr diagnostics, unsupported arguments and no host worker startup; never call a VM termination function from the library API. `System.halt/1` terminates the VM, so a task invoked inside a long-running VM must be considered in the implementation and docs. [CITED: https://hexdocs.pm/elixir/System.html#halt/1] [ASSUMED]
5. Contract mapping is `:clear` → 0, `:problem` → 2, `:incomplete` → 3 and `:error` → 1; the fixed error JSON is `{"format":"0.1","outcome":"error","error":"report_unavailable"}`. [VERIFIED: .planning/phases/202-evidence-model-and-contract/202-CONTRACT.md:3-3] [VERIFIED: lib/scrypath/operator/diagnosis/report.ex:16-16]

### Ops parity

The collector calls the backend reader and queue inspector independently, retaining each result. Its priority order is quoted verbatim: `[:failed, :retrying, :pending]`; incomplete required evidence cannot yield clear. Empty backend task history is marked unverified; an unused queue differs from an unread one. [VERIFIED: lib/scrypath/operator/diagnosis.ex:7-52] [VERIFIED: lib/scrypath/operator/diagnosis.ex:124-157]

Keep the existing bounded scan; its concrete settings are `max_concurrency: 3`, `timeout: 15_000`, `on_timeout: :kill_task`. Feed its one collected result into a purpose-built internal row adapter and the shared verdict. Preserve each source's successful timestamp independently when the sibling fails; avoid treating absent source data as zero, current or successful. [VERIFIED: scrypath_ops/lib/scrypath_ops/posture.ex:92-108] [VERIFIED: scrypath_ops/lib/scrypath_ops/posture.ex:369-391]

Current Search health expects status-shaped lists, counts, last success and explicit recovery links; preserve these behaviors by deriving them from the observed summaries, not by reading a second snapshot. Render source-specific missing evidence alongside an observed failure and preserve Control room behavior and fleet sorting. Existing stories and tests construct status-shaped rows, so migrate fixtures deliberately rather than silently passing legacy shapes through the new production decision path. [VERIFIED: scrypath_ops/lib/scrypath_ops_web/components/search_health.ex:70-114] [VERIFIED: scrypath_ops/lib/scrypath_ops/posture.ex:128-153] [ASSUMED]

## Don't Hand-Roll

| Problem | Use instead | Rationale |
| --- | --- | --- |
| Verdict precedence and completeness | `Diagnosis.verdict/1` | One decision function covers both consumers. [VERIFIED: lib/scrypath/operator/diagnosis.ex:32-52] |
| Safe report projection and failure | `Report.encode/2` | Existing fixed error and field validation avoid leaking arbitrary terms. [VERIFIED: lib/scrypath/operator/diagnosis/report.ex:16-59] |
| Fleet concurrency | Existing supervised bounded stream | Existing timeout and ordering behavior already support fleet scans. [VERIFIED: scrypath_ops/lib/scrypath_ops/posture.ex:92-109] |

## Common Pitfalls

- **False clear:** Relevant cuts, unverified visibility and absent sources must remain distinct from empty successful reads; successful-history cuts alone are not relevant cuts. [VERIFIED: lib/scrypath/operator/diagnosis.ex:45-52] [VERIFIED: .planning/phases/202-evidence-model-and-contract/202-CONTRACT.md]
- **Losing partial data:** One sibling may fail after the other returned useful work; exercise both directions and refreshes with prior source-local timestamps. [VERIFIED: lib/scrypath/operator/diagnosis.ex:7-27] [VERIFIED: scrypath_ops/lib/scrypath_ops/posture.ex:369-391]
- **Changing the public contract accidentally:** Format and closed codes are fixed; preserve the existing status and failed-work paths. Update the package task allowlist and its operator guide together; the package contract emits an error for an unlisted public task. [VERIFIED: .planning/phases/202-evidence-model-and-contract/202-CONTRACT.md] [VERIFIED: test/support/release/package_contract.ex:20-35] [VERIFIED: test/support/release/package_contract.ex:80-105]
- **Calling the host startup task:** Existing status task calls `Mix.Task.run("app.start")`; copying it starts host apps and violates the selected lifecycle. [VERIFIED: lib/mix/tasks/scrypath.status.ex:18-25] [CITED: https://mix.hexdocs.pm/1.15.7/Mix.Tasks.App.Start.html]
- **Information leakage:** CLI errors must not echo invalid input or raw source failures; library-level logging and telemetry remain host-controlled, and broader sentinel/permission acceptance belongs to Phase 204. [VERIFIED: .planning/phases/202-evidence-model-and-contract/202-CONTRACT.md] [VERIFIED: .planning/REQUIREMENTS.md:29-32]

## Validation Architecture

| Requirement | Proof | Suggested command |
| --- | --- | --- |
| CLI-01 | Separate OS process, parse exactly one JSON value, check all four process statuses and stderr, unsafe inputs and startup failures. | `mix test test/mix/tasks/scrypath_diagnose_test.exs` (new) [ASSUMED] |
| CLI-02 | Compare API and command reports using same evidence and frozen clock; assert host application/workers not started and function returns on errors. | `mix test test/scrypath/operator/diagnosis_test.exs test/mix/tasks/scrypath_diagnose_test.exs` [ASSUMED] |
| OPS-01 | Held-out expected outcomes and rendered source text for both sibling failures, empty history, success-only and relevant cuts, unused/unread queue, refresh retention, mixed fleet and recovery links. Assert read counts. | `mix verify.ops_ui` [VERIFIED: CONTRIBUTING.md:220-220] |
| Package and compatibility | Package allowlist, guide/docs contract, existing status and recovery tests. | `mix verify.package`; `mix test test/scrypath/operator/status_test.exs` [VERIFIED: CONTRIBUTING.md:11-11] [VERIFIED: CONTRIBUTING.md:36-36] |

Per task run the affected focused tests and formatting first; per wave run relevant complete local mirrors. The canonical Ops gate includes the isolated consumer boundary and Postgres-backed tests; do not replace it with only the direct Ops suite. [VERIFIED: CONTRIBUTING.md:220-220]

## Environment Availability

| Dependency | Observation | Implication |
| --- | --- | --- |
| Mix | `mix --version` reports no configured version through the local shim. [VERIFIED: local command output, 2026-12-24] | Select the project-approved installed toolchain through the existing environment before running checks; do not assume the shell is ready. [ASSUMED] |
| Postgres | Not probed. [ASSUMED] | Ops canonical gate needs its documented Postgres setup. [VERIFIED: CONTRIBUTING.md:220-220] |

## Security Domain

Treat schema names and flags as untrusted; never create atoms from arbitrary input or echo arguments. Preserve the report's allowlist, bounded JSON and fixed error; test no source read for rejected input. Authentication and access control remain host responsibilities; the phase adds no remote interface or credential grant. [VERIFIED: .planning/phases/203-shared-adapters-and-ops-parity/203-CONTEXT.md] [VERIFIED: .planning/phases/202-evidence-model-and-contract/202-CONTRACT.md]

## Assumptions Log

| # | Claim | Risk if wrong |
| --- | --- | --- |
| A1 | Exact startup sequence and required application subset remain to be established by isolated process tests. | Host workers could start, or network reads could fail. |
| A2 | Suggested focused test filename and invocation are planning targets, not existing evidence. | Executor must choose actual test names and setup. |
| A3 | Fixture shape migration can preserve screen and fleet compatibility. | Existing story and consumer behavior can regress unless checked. |
| A4 | Local toolchain selection and Postgres availability require execution-time setup. | Canonical verification may be blocked until configured. |

## Open Questions (RESOLVED)

1. [RESOLVED] Compile and load configuration with Mix app.start --no-start, then start Req and its required dependencies with Application.ensure_all_started(:req). Keep the host and optional Oban stopped. Route scoped Mix diagnostics to stderr and restore settings before emitting the document. Plan 01 verifies that sequence with a cold consumer, default client and separate stdout and stderr.
2. [RESOLVED] Project the collector once per schema into a display row with one current verdict, independent source summaries, visibility, cuts and observation times. Preserve unavailable sources' last successful observations separately by schema and source with their original times. Plan 02 verifies both refresh paths and the unchanged progress layout using fixed fixtures. The baseline captures show a failed task beside a Clear row with empty history, and a second case with an unread queue.

## Sources

- Phase 202 contract and source; Phase 203 context; v1.51 research; project instructions and `CONTRIBUTING.md` (repository source of truth). [VERIFIED: .planning/phases/202-evidence-model-and-contract/202-CONTRACT.md]
- [Mix app.start](https://mix.hexdocs.pm/1.15.7/Mix.Tasks.App.Start.html), [Mix loadconfig](https://mix.hexdocs.pm/Mix.Tasks.Loadconfig.html), and [Elixir System](https://hexdocs.pm/elixir/System.html#halt/1) (official lifecycle references). [CITED: https://mix.hexdocs.pm/1.15.7/Mix.Tasks.App.Start.html]

**Confidence:** HIGH for existing seams and contract; MEDIUM for startup and process behavior until tested. No live services or packaged release were exercised. [ASSUMED]
