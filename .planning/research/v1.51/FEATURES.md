# Feature Landscape: Agent diagnosis

**Domain:** Read-only search incident diagnosis for an on-call engineer or agent
**Researched:** 2026-12-24
**Scope:** v1.51 adopted slice; recommendations, not shipped behavior

## Core requirements

| Feature | Why it earns inclusion | Acceptance boundary |
|---|---|---|
| One schema, one report | An operator can start from a known affected schema and get a bounded snapshot. | Same report semantics through a Mix task and a Mix-free release-callable function; host controls schema selection, dependencies and credentials. The release path cannot depend on Mix. |
| Versioned machine-readable result | Agents and automation need an explicit, evolvable contract. | One JSON document on stdout for the CLI; specify required fields, types, enum and unknown-version behavior, error and exit semantics. Include format and library versions, observation time, selected schema, configured mode and explicit environment or `unknown`. No raw struct serialization. |
| Truthful evidence and verdict | An empty list cannot establish health when a source was not read or history is incomplete. | For each relevant backend and queue source distinguish observed, not used, unavailable/error and truncated; preserve list-specific truncation. Surface observed failures even when a second source is incomplete. A clear verdict requires sufficient complete evidence; incomplete or unavailable evidence never becomes clear. Say that retained history is not a full historical or document-consistency proof. |
| Bounded incident detail and safe next checks | A report needs enough context to narrow investigation without promising recovery. | Report bounded counts and reason classes, work state and source-qualified references where safe, explicit omissions and limits, and concise closed next-check codes with consequences. A task acceptance or queue completion does not prove document visibility. Avoid emitting ready-to-run write commands. |
| Privacy and hostile input | Backend messages and job arguments may contain sensitive records or instructions. | Allowlist fields; omit secrets, raw payloads and arbitrary backend text by default; bound list length and total output. Treat all returned text as data, never instructions. Do not print API keys or URI userinfo. If optional text is later warranted, bound and sanitize it and label it untrusted. |
| Failure and partial-result contract | A failed source should not erase evidence from a successful one. | Define an operational failure versus incomplete observation and precedence when both failure and missing evidence occur. A total tool failure must be distinguishable from a valid report with source errors, with no fabricated clear status. Avoid inventing success if an API presently returns only a combined error. |
| Operator instructions and packaged proof | A deployment often has no Mix. | Document a fixed, allowlisted host release wrapper, least-privilege source credentials and a read-only database role; exercise the actual packaged release in a clean consumer. State that an unrestricted shell or `rpc` remains powerful, and that the report is not an authorization boundary. |

The precise enum names, exit values and failure precedence are design recommendations for phase discussion, not adopted facts. A useful starting policy is `problem` if any observed problem exists, `incomplete` if no problem is seen but required evidence is missing or truncated, and `clear` only if all required evidence is sufficiently complete. Include source states independently so a problem plus an incomplete source is visible; a separate invocation/tool error must be distinguishable. Truncation of an unrelated success history should not automatically imply that a complete failed-work list was truncated: decide which evidence is necessary for each claim and record its limits explicitly.

## Differentiators

| Feature | Value | Constraint |
|---|---|---|
| Actionable uncertainty | Names the next safe investigation when queue or backend evidence is unavailable, instead of a misleading green. | Explain the evidence behind each closed recommendation; no automatic repair. |
| Familiar operator vocabulary | Human and agent reports can use a coherent health model across library and Ops. | Share pure rules in core where justified; `scrypath_ops` and its fixtures are not in the Hex package. Do not require an Ops rewrite for v1.51. |
| Incident-shaped evaluation | Tests whether the report actually supports correct decisions, including refusing unsafe inferences. | Deterministic tests gate behavior. Model-based assessment, if used, is advisory, repeated and separately budgeted; do not claim verified agent competence from fixtures alone. |

## Explicit exclusions

Repairs, retry or reindex dispatch, bulk or automatic actions, connected CLI authentication, MCP, per-schema sync configuration, document-level freshness guarantees, infrastructure administration, and an action audit trail are outside the adopted slice. Existing capabilities remain separate. No dynamic conversion of arbitrary agent input to release expressions or atoms; host code chooses authorized schemas. No public multi-backend promise follows from this Meilisearch-first report.

## Operator and agent evaluations

Use the 12 currently registered fictional scenarios, rather than the prep note's historical count of 11, where each scenario exercises relevant diagnosis data. Select meaningful expected observations from each: steady and deep queue; long history; unreadable backend; aligned and drifted settings only if settings are in the eventual report; failed journey and hostile IDs; unconfigured or missing backend; missing index; failed delete. A scenario that has no report-relevant evidence must be explicitly marked out of scope, not counted as a pass. The fixtures are dev/test-only and require a test consumer; they are not packaged.

Add focused cases for queue not observed, unsupported queue engine, source read failure with surviving other-source evidence, relevant versus irrelevant truncation, failure plus incomplete evidence, pending reindex, source ID collision, malformed schema/config, hostile instructions and sentinel secrets, and output cap overflow. For each, assert source states, verdict, evidence boundaries and allowed next checks; assert forbidden clear, repair and leakage. Compare semantically equivalent report output across Mix and release function, including stdout/stderr separation and exit behavior. Use independently specified expected outcomes and held-out variants rather than deriving expectations from the implementation or updating goldens blindly. Check no write calls with instrumented fakes, and test packaged-release operation with controlled fakes or existing clean-consumer infrastructure; no live production testing is required.

Optional agent eval: give a model only the report and an incident question, across several runs and held-out variants. Score whether it identifies the observable problem, acknowledges missing evidence, chooses a permitted next check, and refuses claims of completion or unsafe writes. Record model, prompt, fixture, rubric and variation; do not gate CI on an unstable model or treat a passing model score as a security boundary.

## Dependencies and ordering

Source-specific reads and limits → pure evidence/decision model → stable serialization and redaction → Mix and release wrappers → fixtures, hostile-input and clean-package acceptance → incident guide. In practice, define the failure/partial-result contract and representative fixture expectations before implementation, then use the same cases at each seam. Plan release proof early enough to catch packaging and boot assumptions.

## Adversarial pass

* **“Just call status and serialize it.”** Current `Status.fetch/3` sequences backend then queue in a `with`; either failure loses the aggregate. It also contains rich work structs. A report needs independently preserved observations and an allowlisted projection.
* **“A read-only command makes the agent safe.”** Only the host's permissions constrain what the agent can actually do; a general shell or release RPC defeats that assumption. Document narrow credentials and host wrapper, not a security guarantee.
* **“Truncation means the system is broken.”** The shipped status documentation says success history can naturally exceed its window, and `truncated_lists` distinguishes which lists are partial. Treat a lower bound as such without inventing a failure.
* **“A green report proves search is correct.”** It is a point-in-time observation of retained, bounded task and queue evidence; it cannot establish freshness or end-to-end correctness of every document.
* **“An agent got a fixture right, therefore it can operate production.”** Fixtures are fictional and cannot cover model changes, prompt injection or unseen incidents. Deterministic contract tests prove report behavior only.

## Evidence and confidence

Repository observations above are based on static reading of `.planning/PROJECT.md`, `.planning/seeds/SEED-005-ai-operable-scrypath.md`, `.planning/research/v1.50-prep/D-agent-cli.md`, `lib/scrypath/operator/status.ex`, `lib/scrypath/operator/failed_work.ex`, `lib/scrypath/oban/inspect.ex`, and `fixtures/scrypath_fixtures/` (high confidence in inspected code, no runtime execution). The project prompts on search library design and Meilisearch operations reinforce explicit async and partial-failure semantics; they are background, not independent proof. The earlier prep's queue false-clear and history failure were fixed subsequently; current source and fixture README supersede those historical observations.

External primary documentation (webfetch seam classifies confidence LOW; use as directional references, not a standalone guarantee): [Mix releases](https://hexdocs.pm/mix/Mix.Tasks.Release.html), [Meilisearch task listing](https://www.meilisearch.com/docs/reference/api/async-task-management/list-tasks), [Terraform JSON format versioning](https://developer.hashicorp.com/terraform/internals/json-format), [OWASP excessive agency](https://genai.owasp.org/llmrisk/llm062025-excessive-agency/). External sources support design context, not assertions that Scrypath already implements these features. Limits, schema and model rubric require phase-specific verification.
