# Agent diagnosis: pitfalls and safeguards

**Researched:** 2026-12-24. **Scope:** read-only v1.51 diagnosis, Mix and release entry points. Static code review and primary-source documentation; no live service tests. Confidence labels describe the evidence, not a security certification. Web sources are medium confidence under the research classifier; repository behavior is based on current source inspection.

## Critical pitfalls

### False-clear from incomplete or hidden evidence

**What goes wrong:** An empty result is treated as proof of health when queue reading is unavailable, history is truncated, access is restricted, or a request fails. A positive report can delay incident response. Status is also a point-in-time observation, not proof of document freshness or future health.

**Current evidence:** `lib/scrypath/oban/inspect.ex` and `operator/status.ex` already distinguish queue observation, and `meilisearch/tasks.ex` returns per-window truncation and detects one scoped-key visibility case: an empty first page with a positive total. The earlier v1.50 prep's missing-observation and all-or-nothing history findings are therefore historical, not current defects. That check cannot establish visibility when a response lacks a useful total or legitimately has no matching tasks; do not claim it proves scope coverage. The backend's task list is paginated and newest-first. [Meilisearch task API](https://www.meilisearch.com/docs/reference/api/async-task-management/list-tasks). **Confidence: medium**, behavior needs executable diagnosis-level tests.

**Prevention:** Carry each required source's observed, unused, partial/truncated and error state into the report; compute a clear verdict only when required evidence is complete for the declared scope. Show bounded history and timestamps, retain failed findings alongside incompleteness, and give a safe next check. Treat 401/403, malformed pages, timeouts and unknown coverage as incomplete, never zero. Define verdict precedence explicitly when a known failure coexists with missing evidence. Test queue missing, permission denied, cut windows, response inconsistencies, concurrent changes, and known failure plus partial observation.

### Privacy is a whole execution path, not a JSON filter

**What goes wrong:** Backend messages may contain indexed content, jobs contain arguments, and failure structures may carry payloads. `operator/failed_work/translation.ex` preserves a replay payload in a recovery reference and passes through backend error messages; its 500-character queue limit is not redaction. Credentials or values may escape through exceptions, stderr, Logger, HTTP or database logging, telemetry, or release boot before a safe serializer runs. Telemetry span exception metadata includes the original reason and stacktrace ([telemetry docs](https://telemetry.hexdocs.pm/telemetry.html#span/3)). **Confidence: high for inspected code and documented telemetry semantics; medium for complete runtime coverage until tested.**

**Prevention:** Construct output from a closed allowlist of typed, bounded fields; never inspect raw structs, args, documents, URLs with userinfo/query secrets, exceptions, or configuration. Default to reason classes and omit record IDs and free text unless explicitly justified; any permitted opt-in text must have strict length and control/bidi handling and be marked untrusted, without promising sanitization defeats prompt injection. Audit the entire called path, including existing telemetry start/stop/exception metadata, Ecto/HTTP instrumentation, logs and error formatting. Ensure errors crossing the diagnosis boundary contain safe codes; document host-owned handlers and logs as outside library control rather than making an absolute privacy claim. Avoid secrets in command arguments. Capture stdout, stderr, Logger and attached telemetry handlers in success, denial, timeout, malformed-data and raised-exception tests with different canary secrets in config, job args, document data and backend errors. Test at Mix and packaged-release boundaries as well as builder level.

### A read-only function is not an authorization boundary

**What goes wrong:** A host grants an agent an unrestricted shell or production RPC, a broad database user, or a Meilisearch admin key because the report itself performs reads. An agent or hostile text can then invoke unrelated writes or exfiltrate data. OWASP recommends enforcing least privilege at downstream systems ([OWASP excessive agency](https://genai.owasp.org/llmrisk/llm062025-excessive-agency/)); PostgreSQL grants are managed independently of application intent ([PostgreSQL privileges](https://www.postgresql.org/docs/current/ddl-priv.html)). **Confidence: medium.**

**Prevention:** Document the host's responsibility to allowlist schema and invocation, restrict database role and schema/table privileges, use a narrowly scoped Meilisearch key with only endpoint actions and indexes actually needed, and protect credentials and network access. Do not prescribe an unverified universal set of actions: trace real calls, check settings/task permissions and key-index behavior on supported server versions, and verify denied writes and out-of-scope reads with disposable services in the implementation phase. A read-only role may still disclose sensitive rows; minimize selected columns and explain that risk. Never render ready-to-run repair commands as agent instructions. Explicitly state that eval/RPC or an unrestricted shell is not a restricted operator API.

### Scoped-key ambiguity and scope leaks

**What goes wrong:** A restricted key appears successful yet sees only a subset of tasks, or a report aggregates another schema, tenant, queue, prefix, or backend index. A namespaced work ID prevents cross-source collision but does not itself authorize access. **Confidence: medium**, exact Meilisearch filtering depends on deployed version and key configuration.

**Prevention:** Derive all reads from the explicitly selected schema, configured index/prefix and correct repo/Oban scope; bound queries and prevent arbitrary module evaluation or atom creation from user input. Treat unknown tenant/index visibility as incomplete, not clear. Test two schemas and prefixes, colliding backend/Oban IDs, denied and partially visible keys, and first-page empty/positive-total responses. Establish how to demonstrate visibility for a genuinely empty index without creating production writes; if it cannot be demonstrated from available credentials and API, report the limitation. Avoid displaying sensitive scope identifiers unless needed and safe.

### Release supervision and termination can cause an outage

**What goes wrong:** `mix` is unavailable in a release; a wrapper that starts the whole host application in a separate `eval` VM may also start Oban consumers, web endpoints or other side effects. An RPC wrapper that halts the VM can terminate the live node. String interpolation of untrusted schema into a release expression can run arbitrary code. Mix documents releases as runtime artifacts without Mix ([release documentation](https://mix.hexdocs.pm/Mix.Tasks.Release.html)). **Confidence: medium**, release topology must be verified against a real packaged fixture.

**Prevention:** Keep report construction Mix-free and return data/errors; only an outer standalone CLI process controls its exit status. Provide a fixed host-owned release wrapper with an explicit schema allowlist; start only demonstrably necessary dependencies and Repo under a short-lived supervisor, with cleanup and no application-wide boot assumption. Document `eval` versus live-node `rpc` authority and avoid interpolated expressions. Test a packaged consumer release with a fake or disposable backend and controlled Repo, checking one parseable JSON document, expected exit behavior, no unexpected consumers or endpoint, and no node termination on RPC error. The release test must detect child starts and network writes, not just assert the final report.

## Moderate pitfalls

### Hostile text and misleading next steps

Backend messages, schema identifiers and job errors are untrusted; terminal control characters, forged lines and instructions can mislead people or agents. Closed reason and next-check codes with fixed explanations prevent an arbitrary message becoming a recommended action; serialization escaping alone does not establish trust. Exercise multiline, bidi, ANSI, embedded JSON and instruction-like content in both human and JSON output, including opt-in paths. **Confidence: medium.**

### Contract drift and overclaiming

A machine consumer can misinterpret a renamed field, omitted observation state or exit code. Version the small report, define unknown fields and incompatible major versions, distinguish tool failure from incomplete evidence, and make stdout one JSON document with diagnostics elsewhere. Golden examples plus semantic tests should assert verdict/source/exit consistency, not merely byte snapshots. Test no Oban, inline, manual, missing config and backend failures. **Confidence: medium; contract choices remain for planning.**

### Expensive diagnosis during the incident

Unbounded pagination, unlimited error strings, slow HTTP calls or fan-out can worsen a saturated service. Set conservative explicit per-source limits and timeouts; report partial results, bounds, cut windows and observation time. Use fixture tests for limits, stalled calls and cancellation. Avoid presenting sequential source reads as an atomic snapshot. **Confidence: medium.**

## Phase-specific checks and adversarial pass

| Phase topic | Adversarial question | Required prevention or evidence |
|---|---|---|
| Evidence model | Can a hidden queue or scoped key yield green? | Failure/partial precedence and scope-aware fixtures, including empty-positive-total and missing-total cases. |
| Serialization and telemetry | Can a secret bypass the JSON renderer through an exception or host logger? | Canary capture across stdout, stderr, Logger, telemetry, and release boot; state host-controlled limits. |
| Permissions | Does read-only code actually constrain an agent with shell or RPC? | Host-enforced least privilege and verified denied writes; do not claim shell isolation. |
| Release | Can diagnosis start a second consumer or halt production? | Mix-free function; fixed wrapper, minimal supervision, packaged-release checks including process and write observations. |
| Contract and evals | Does a fixture pass only because it shares the implementation's assumptions? | Held-out scenario expectations and hostile/permission cases; independent assertions on outcomes, version, exit and source states. Model-based trials, if used, are advisory and cannot establish security. |

**Open questions:** Exact minimal backend permissions and whether no-history visibility can be established under index-restricted keys need version-specific disposable integration evidence. Existing host telemetry handlers, logger configuration, database policies and release boot logic cannot be controlled by this library; document that boundary. No real agent behavior, real deployment, or security boundary was tested in this research.

## Sources and local context

- [Mix release documentation](https://mix.hexdocs.pm/Mix.Tasks.Release.html), [Meilisearch task API](https://www.meilisearch.com/docs/reference/api/async-task-management/list-tasks), [Meilisearch security](https://www.meilisearch.com/docs/resources/self_hosting/security/basic_security), [telemetry span documentation](https://telemetry.hexdocs.pm/telemetry.html#span/3), [PostgreSQL privileges](https://www.postgresql.org/docs/current/ddl-priv.html), and [OWASP excessive agency](https://genai.owasp.org/llmrisk/llm062025-excessive-agency/). Current online docs consulted 2026-12-24; server-version-specific behavior remains to be verified.
- Local: `.planning/PROJECT.md`, `.planning/seeds/SEED-005-ai-operable-scrypath.md`, `.planning/research/v1.50-prep/D-agent-cli.md`, relevant `prompts/` material, and current `lib/scrypath/{operator,oban,meilisearch,cli}` code. Prep is historical and does not override current code or the adopted v1.51 scope.
