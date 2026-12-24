# Architecture research: Agent diagnosis

**Researched:** 2026-12-24
**Scope:** v1.51, one schema, read-only diagnosis through Mix and a deployed release
**Confidence:** High for existing code boundaries; medium for the proposed public contract and release integration until exercised in a packaged consumer.

## Recommendation

Put the shared semantic decision in the packaged core, with a bounded I/O collector and a pure interpretation function. Make Mix, a release-callable function, and the relevant Ops view consume that same decision. Leave fleet aggregation, Phoenix presentation, filtering, and recovery receipts in Ops. Do not introduce an Ops or fixtures dependency into core. The adopted milestone explicitly authorizes a public command, function and versioned JSON contract; repairs, connected authentication, MCP and per-schema sync configuration are outside it ([PROJECT](../../PROJECT.md), [SEED-005](../../seeds/SEED-005-ai-operable-scrypath.md)).

```text
host-selected schema + configuration
  -> bounded core collector -> source observations + completeness
  -> pure core verdict and safe next-check codes
  -> allowlisted report projection -> versioned JSON / return value
     -> Mix task       -> one stdout document, process exit status
     -> release caller -> ordinary return value, host controls output/lifecycle
     -> Ops adapter    -> existing screen copy and fleet presentation
```

Avoid making the JSON DTO the only internal data model: UI-specific text and untrusted backend material should not define the core verdict. Conversely, do not create independent CLI and Ops classification functions. A common pure decision over normalized facts supports parity tests while each caller remains responsible for its own presentation. **Confidence: high.**

## Existing seams and their limits

| Component | What it already does | Architectural consequence |
|---|---|---|
| `Scrypath.sync_status/2`, `lib/scrypath/operator/status.ex` | Returns separate backend and queue data, source observation reason, and bounded history with `truncated?` and `truncated_lists`. | Reuse its reads and model, not the obsolete v1.50-prep suggestion to build partial history from scratch. An attempted read error currently aborts the `with` chain; preserving successful sibling evidence when one source fails requires a deliberate internal collector refactor, not a JSON wrapper. |
| `Scrypath.Oban.Inspect` | Uses a running Oban instance for repo, prefix and supported engine; state-specific bounds and deadline; returns `:no_running_instance` rather than guessing. | A fresh `eval` VM does not automatically have a running Oban. Expose that as not observed unless a carefully validated explicit read mechanism is designed; never silently guess repo/prefix or start consumers for a clear verdict. |
| `ScrypathOps.Posture` | Performs fleet scanning plus row ranking: failed, retrying, pending, unread queue, clear. | Extract the per-schema semantic kernel, retaining Ops fleet scan and presentation. Its `row_status/1` currently ignores both truncation fields, so copying it unchanged can produce an unjustified clear. Update Ops and test parity with the core decision, including incomplete reads. |
| `ScrypathOps.FailedSyncView` | Pure screen model, but includes selection, filters, facets, receipts, copy and UI-specific types. | Share only classifications and eligibility supported by core facts. Keep view composition in Ops; do not move the whole view across the package boundary. |
| `ScrypathOps.RecoveryView` | Enforces evidence requirements for verified recovery; consumes observer and document evidence. | Preserve the rule that a queue completion alone is not verified recovery. Do not invent persistent correlation or claim document freshness in this report when evidence is absent. Recovery state and receipt tracking remain Ops concerns. |
| Package and fixtures | Root `mix.exs` excludes `scrypath_ops`; `scrypath_ops/mix.exs` consumes the separate fixtures project only in dev/test. | Put production behavior under root `lib/`; run cross-interface fixture tests from Ops and separately prove a clean packaged core consumer and release do not need either project. |

## Evidence, verdict, and bounds

Represent each required source independently as observed, not observed, not used, truncated, or error, with bounded reason codes, relevant list-specific completeness and read time. Keep observed failures even if another source is incomplete: a known failure remains actionable while the report also says what was not checked. Do not turn `[]`, an exception, a missing instance, or unavailable credentials into a healthy result. Record that reads are sequential and not an atomic snapshot; successful empty history means only what retained history and the query window cover. Backend tasks can move with index swaps and retention, as documented in `Status`.

An overall clear requires the evidence needed for the claim to be complete and observed, or explicitly not used by the configured sync mode. General `truncated?` can mean only older successes were omitted while failure lists are complete: retain both general and list-specific markers and define whether the report's overall clear is intentionally conservative for *any* partial history or is scoped to complete failure/pending evidence. Do not silently conflate the two. This is a contract decision to settle before coding; the adopted scope requires partial evidence to be explicit. Test known failure plus unknown, partial success-only history, truncated failed lists, unread Oban, backend read error and manual/inline modes. **Confidence: high for the existing distinctions; medium for exact verdict vocabulary.**

Bound per-source reads, total time, row counts and output bytes. Use source-qualified opaque references only if necessary; derive eligibility from existing core semantics, not arbitrary client text. Project an explicit allowlist of JSON fields: avoid raw structs, job args, backend error messages, keys, indexed documents, tenant identifiers, URLs with userinfo and unsolicited executable commands. Any optional untrusted text requires separate explicit policy and sanitization; omission is the safer initial default. Preserve source errors as bounded codes, not exception messages. Host-side least-privilege credentials and schema allowlists enforce access; a read-only function does not constrain an agent with unrestricted shell access ([Meilisearch API keys](https://www.meilisearch.com/docs/reference/api/keys), [OWASP excessive agency](https://genai.owasp.org/llmrisk/llm062025-excessive-agency/)). **Confidence: medium:** validate exact backend permissions and database grants against the implemented reads.

## Mix and release boundary

Use one Mix-free library function with structured return and no `System.halt`, process termination, implicit application boot, or logging of secrets. A thin Mix wrapper handles arguments, prints exactly one JSON document to stdout and translates result to exit status; diagnostics belong on stderr. Validate schema names against a host-controlled list or existing atoms, never create atoms or interpolate untrusted input into an evaluated expression. Host application code supplies schema/configuration and starts only required dependencies and a correctly configured repo; its deployment controls credentials.

An `eval` command launches a separate VM with release applications not started; `rpc` executes on the running node. Thus a generic `ensure_all_started(:host_app)` example can inadvertently start another supervision tree and queue consumers, and halting inside the shared function can stop the running production node via `rpc`. The host should use a fixed, reviewed wrapper with explicit startup and never interpolate external input into an eval expression. A release `eval` lacking an Oban instance must truthfully report queue not observed unless the host provides a supported, bounded reader with explicit repo/prefix/engine; demonstrate the chosen path in a real clean-consumer release. Do not claim a fully observed Oban report merely because Req and the repo started. See [Mix release documentation](https://mix.hexdocs.pm/Mix.Tasks.Release.html) and [Oban configuration](https://oban.hexdocs.pm/Oban.html). **Confidence: high for lifecycle; medium for exact host startup recipe until the release test.**

Version the machine contract explicitly; define compatibility, required/optional fields, source states, verdict/exit-code precedence, and unknown-field handling before publication. Separate an operationally incomplete result from invalid invocation/tool failure, and define the combination of failure and incompleteness without losing either. Test stdout purity and real exit behavior in subprocesses; the core function must return normally even when called on the live node. The Terraform JSON documentation is a useful compatibility precedent, not a mandatory borrowed schema ([source](https://developer.hashicorp.com/terraform/internals/json-format)).

## Fixtures-folding revisit

Revisited as required by [Phase 197](../storybook-catalog/PAUSE-1-PHASE-197.md): recommend **keep the separate fixtures project for this slice**, with incident tests run from the existing Ops dev/test consumer. The recorded paired hosted measurements showed cost near noise, and its catalog and mounted journey use the same fixtures. Static dependency search still finds `scrypath_ops` as the declared Mix consumer; diagnosis tests under that app would add a use, not an independent Mix consumer. Verify the consumer inventory and six formerly unused helper functions at implementation time; this research did not run a current hosted timing measurement. No evidence here supports a disruptive fold solely to test diagnosis. Revisit on a genuine second independent consumer, loss of current uses, or a measured material warm CI regression; do not treat this recommendation as overruling any recorded owner decision. **Confidence: medium.**

## Adversarial pass and phase sequence

- **“A pure builder alone guarantees shared truth.”** No: parity needs both callers actually to invoke the extracted decision and exercise identical incidents. The current UI rank ignores truncation. Test shared outcomes and keep UI-only copy separate.
- **“Reuse `sync_status` and all sources survive failures.”** No: its current `with` stops at the first error. Design a partial-observation collector while preserving existing public API compatibility; test failure in each source independently.
- **“Release support means start the application.”** That can start a second Oban consumer tree. Test an actual packaged release with bounded startup and prove what happens when no Oban instance exists; no live production test is required.
- **“All history truncation means a present fault.”** It can be normal older success history. Keep incompleteness separate from observed failure and preserve list-specific lower bounds.
- **“Fixture agreement proves deployed behavior.”** Fixtures are deterministic and useful, but cannot prove release boot, packaging, permissions or live services. Add an isolated clean-consumer packaged-release check, hostile input and source-failure tests. Do not present model evaluation as deterministic proof.
- **“Extract the Ops view wholesale.”** Its fleet, screen selection and receipt concepts would leak into the core package. Extract the minimum semantic kernel only; avoid expanding this milestone into recovery or UI redesign.

Suggested ordering: (1) define observation/contract invariants and refactor source collection plus shared verdict; (2) adapt Ops and add deterministic parity/partial-history cases; (3) add Mix and release entry points with projection and process semantics; (4) run fixture incidents, hostile-input and packaged consumer/release proof, then document host setup. The exact split can vary, but contract and shared semantic rules must precede wrappers. No live tests were run in this research.

## Sources and gaps

- Repository: `lib/scrypath/operator/status.ex`, `lib/scrypath/oban/inspect.ex`, `scrypath_ops/lib/scrypath_ops/{posture,failed_sync_view,recovery_view}.ex`, `mix.exs`, `scrypath_ops/mix.exs`, fixtures project, [v1.50 prep](../v1.50-prep/D-agent-cli.md), and [Phase 197 fixture decision](../storybook-catalog/PAUSE-1-PHASE-197.md). Static inspection, high confidence within stated boundaries.
- [Mix release](https://mix.hexdocs.pm/Mix.Tasks.Release.html), [Oban](https://oban.hexdocs.pm/Oban.html), [Meilisearch API keys](https://www.meilisearch.com/docs/reference/api/keys), [Terraform JSON format](https://developer.hashicorp.com/terraform/internals/json-format), [OWASP](https://genai.owasp.org/llmrisk/llm062025-excessive-agency/): primary documentation, current pages; exact permissions and implementation behavior still require focused verification.
- Local reference considered: `prompts/elixir-oss-lib-ci-cd-best-practices-deep-research.md` recommends package-boundary, optional-dependency and documentation verification; validate against the actual implementation and current toolchain.
- Open: whether a safe, independently configured read-only Oban inspector can support `eval` without a running Oban instance; chosen field semantics and success-only truncation policy; package-release boot and stdout/exit behavior; empirical usefulness to outside adopters. None is established by this static pass.
