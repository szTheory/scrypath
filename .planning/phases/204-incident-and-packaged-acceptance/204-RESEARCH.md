# Phase 204: Incident and Packaged Acceptance - Research

<user_constraints>
## User Constraints (from CONTEXT.md)

### Locked Decisions

- [Incident evaluation] Q: "What does a pending rebuild establish?" → Selected: "Assert pending live-index sync work and test a separate prepared-index rebuild outside the read window. Explain the limit explicitly." The existing collector reads live-index document tasks. No additional query or claim of document freshness.
- [Tests] Q: "How should evidence be checked?" → Selected: "Use fixed-clock incidents with independently written expectations for the verdict, priority, sources, work IDs and next checks. Reserve held-out combinations, including an unread queue, missing history, overlapping IDs and hostile content." Reuse the existing test seams. Model scoring remains advisory.
- [Privacy] Q: "How should leaks and mutations be detected?" → Selected: "Use distinct sentinels across returned data, errors, process streams, library logs and telemetry. Reject unexpected calls, verify state and exercise planted leaks. Detach observers and distinguish host-owned logging." The test instrumentation is local.
- [Release] Q: "How should the host prove the two lifecycles?" → Selected: "Build a clean consumer from the unpacked Hex artifact. Invoke a fixed, allowlisted host wrapper from a real release. Fresh eval leaves the queue unread. A live node has an Oban instance with workers disabled and proves the caller and node survive." Only the dedicated terminal maps exits. The host owns release access.
- [Permissions] Q: "How should least privilege be established?" → Selected: "Use disposable keyed Meilisearch and a non-owner database role. Establish positive access with a seeded observation and deny missing grants and writes in the test harness. Check inherited grants. Keep fixture provisioning and permission probes separate from diagnosis." No production access or general remote command interface.
- [Guide] Q: "How should examples remain executable?" → Selected: "Use the actual guide examples in the consumer and child tests. Use the approved quiet Mix invocation. Explain bounded history, missing sources, credentials, logging, exit behavior and unrestricted shell authority." Keep the host example narrow.
- [Test configuration] Q: "How should the offline stub survive runtime configuration?" → Selected: "Guard the golden-path Scrypath runtime block with config_env() != :test. Apply the actual examples in order and exercise the non-test settings, with a planted missing guard." Preserve unrelated runtime settings.

### the agent's Discretion

No separate discretion section was recorded. [VERIFIED: .planning/phases/204-incident-and-packaged-acceptance/204-CONTEXT.md]

### Deferred Ideas (OUT OF SCOPE)

No repair actions, new public options, authenticated agent gateway, connected CLI, new dependencies or UI redesign. Explicit release approval and the milestone-end review remain separate boundaries. Two plans remain within the approved seven.
</user_constraints>

<phase_requirements>
## Phase Requirements

| ID | Description | Research support |
| --- | --- | --- |
| EVAL-01 | Deterministic incidents and held-out cases: verdicts, source states, work references and next checks, including unread queue, pending reindex, overlapping IDs, missing history and hostile text. Model scoring advisory. | Fixed-clock independent oracle and held-out matrix below. |
| EVAL-02 | Sentinels across report, failures, stdout, stderr, library logs and telemetry; detect unexpected mutations and calls. | Separate sentinels, observers, planted defects and state snapshots below. |
| REL-01 | Clean packaged consumer, real release wrapper, keyed backend, read-only DB; prove minimum permissions, output and both lifecycles. | Two-process release and disposable permission matrix below. |
| DOC-01 | Executable Mix and release guide; explain boundaries and preserve test stub across runtime config. | Extract actual fences, run combined config and negative guard control. |
</phase_requirements>

**Researched:** 2026-12-24  
**Domain:** Elixir release acceptance, operator incidents and least-privilege evidence  
**Confidence:** HIGH for repository behavior; MEDIUM for external documented mechanics and unmeasured execution cost.

## Summary

Use two sequential plans: (1) deterministic incident/privacy controls plus the guide and config regression; (2) a clean packaged host, disposable least-privilege services, real release eval/rpc and delivery checks. Preserve the contract, existing fixture project and dependency set. The second plan must execute the exact examples produced in the first. [VERIFIED: .planning/phases/204-incident-and-packaged-acceptance/204-CONTEXT.md; .planning/ROADMAP.md]

The collector independently reads backend and queue, retains problems alongside missing evidence, and treats an empty backend observation as unverified. Its actual priority order is `[:failed, :retrying, :pending]`; `:problem`, `:clear`, `:incomplete` are returned under the respective conditions. [VERIFIED: lib/scrypath/operator/diagnosis.ex:23-68, 141-150] This is bounded evidence, never proof of indexed document freshness. [VERIFIED: .planning/phases/202-evidence-model-and-contract/202-CONTRACT.md]

**Primary recommendation:** build the evidence from real task and job witnesses, with separate provisioning credentials and independent negative controls; never infer least privilege from an empty response.

## Architectural Responsibility Map

| Capability | Primary tier | Secondary tier | Rationale |
| --- | --- | --- | --- |
| Read and verdict | Library collector | Backend and queue | The collector reads each source and derives a bounded outcome. [VERIFIED: lib/scrypath/operator/diagnosis.ex:23-68] |
| Mix process output | Terminal adapter | Library | Command prints JSON and owns terminal exit. [VERIFIED: lib/mix/tasks/scrypath.diagnose.ex:18-30] |
| Release access | Host | Library | Host controls fixed schema allowlist and release access; library returns normally. [VERIFIED: .planning/phases/204-incident-and-packaged-acceptance/204-CONTEXT.md] |
| Fixture and access control | Disposable services and harness | Host | Provisioning and negative permission probes are outside diagnosis. [VERIFIED: .planning/phases/204-incident-and-packaged-acceptance/204-CONTEXT.md] |

## Project Constraints (from AGENTS.md)

- Use the main checkout; no new worktrees. Preserve unrelated edits and use task-scoped temporary files and service resources; clean them and verify cleanup. Run apps and tests in the background unless foreground is necessary. [VERIFIED: AGENTS.md]
- Follow CONTRIBUTING for the changed gates, run cheap checks first, and record exact-head local/hosted evidence and CI timing opportunities. Snapshot gates need committed input; do not rerun against stale HEAD. [VERIFIED: AGENTS.md; CONTRIBUTING.md]
- Keep public diagnosis scope and dependencies unchanged. Hex publication and release PR merge need explicit approval; offer milestone-end storybook review after this phase. [VERIFIED: .planning/REQUIREMENTS.md; AGENTS.md]
- No personal home paths in committed files; use repo-relative paths. [VERIFIED: AGENTS.md]

## Standard Stack

Use the existing Elixir/ExUnit, Ecto, Req, Oban, PostgreSQL and Meilisearch stack; the clean host may declare the host-side dependencies it needs, but do not add dependencies to Scrypath. [VERIFIED: mix.exs; .planning/phases/204-incident-and-packaged-acceptance/204-CONTEXT.md] The project declares `elixir: "~> 1.17"`, `{:oban, "~> 2.21", optional: true}`, `{:req, "~> 0.6.1 or ~> 0.7"}` and `{:postgrex, "~> 0.22", only: :test, runtime: false}`. [VERIFIED: mix.exs:10-16, 114-130] No package installation or new dependency is recommended; a package legitimacy audit is not applicable.

## Architecture Patterns

```mermaid
flowchart LR
 A[Guide fences] --> B[Clean unpacked Hex consumer]
 B --> C{Invocation}
 C --> D[Fresh release eval]
 C --> E[Running release RPC]
 D --> F[Fixed host wrapper]
 E --> F
 F --> G[Diagnosis collector]
 G --> H[Keyed Meilisearch reads]
 G --> I[Running Oban read or unread]
 H --> J[Bounded JSON]
 I --> J
 K[Separate admin fixture setup] --> H
 K --> I
```

### Plan 01: Independent incidents, privacy and executable guidance

Use the existing injectable client and queue inspector: their test implementations record calls and accept controlled responses. [VERIFIED: test/scrypath/operator/diagnosis_test.exs:1-42] Assert independently written expected decoded output with fixed clock, not values derived from collector implementation. Cover a failed backend plus failed queue read; pending live-index work; pending prepared-index rebuild separately outside the live-index read; observed queue with overlapping backend/queue numeric IDs; an unread queue; empty/removed backend history; relevant cut and success-only cut; hostile text in error and job payload. Hold combinations back from case construction, including a problem plus a missing source and identical IDs. Assert source state, null versus zero counts, lower bounds, reference source and ID, priority and each permitted check, not just outcome. The contract states `"failed"`, `"retrying"`, `"pending"`, source values `"observed"`, `"unused"`, `"unread"`, `"error"`, and checks `"inspect_failed"`, `"inspect_retrying"`, `"inspect_pending"`, `"inspect_backend"`, `"inspect_queue"`. [VERIFIED: .planning/phases/202-evidence-model-and-contract/202-CONTRACT.md:3-23]

Give unique markers to task payload, credentials, URI userinfo, error text and job fields; scan returned report and failures, stdout and stderr separately, captured Scrypath-owned logs and telemetry. Assert the expected source reads and reject all unexpected network/queue operations; snapshot disposable task/job state before and after diagnosis. Add planted report, stream, log, telemetry and mutation leaks proving each detector fails, and always detach telemetry observers. Do not claim control over host-owned instrumentation. [VERIFIED: .planning/phases/204-incident-and-packaged-acceptance/204-CONTEXT.md]

Write the incident guide using a fixed allowlisted host wrapper; no arbitrary schema-to-atom conversion from input or generalized command dispatcher. Test the exact documentation fences, including `MIX_QUIET=1 mix scrypath.diagnose MyApp.Post --json`. The command documents statuses `0`, `2`, `3`, `1` for clear, problem, incomplete and error; only the terminal performs halts. [VERIFIED: lib/mix/tasks/scrypath.diagnose.ex:8-15, 18-30] Explain that unrestricted shell/release access retains the host account's authority, even if this wrapper is narrow. Distinguish queue not observed from empty, missing/expired history from healthy, and host logging from report filtering. [VERIFIED: .planning/phases/202-evidence-model-and-contract/202-CONTRACT.md]

The testing guide sets `req_options: [plug: {Req.Test, MyApp.Meili}, retry: false]`, while the golden path presents runtime configuration. [VERIFIED: guides/testing-your-app.md:31-44; guides/golden-path.md:42-48] Guard only that golden-path Scrypath runtime block with `config_env() != :test`; evaluate actual testing and golden fences in normal config order, demonstrate offline request reaches the real stub and unexpected request fails, and test non-test config still applies. A deliberately unguarded variant must make the combined-config regression fail. Preserve unrelated runtime configuration. [VERIFIED: .planning/phases/204-incident-and-packaged-acceptance/204-CONTEXT.md] `config_env()` is the documented config-time environment accessor. [CITED: https://hexdocs.pm/elixir/Config.html]

### Plan 02: Artifact, real release and least privilege

Existing `test/release/consumer_smoke_test.exs` uses `mix hex.build --unpack --output`, checks the unpacked archive before initializing a local Git repo, tags it and resolves isolated clean consumers from that artifact; it isolates `HEX_HOME`, `MIX_HOME`, `MIX_BUILD_PATH`, `MIX_DEPS_PATH`, and `MIX_ENV`. [VERIFIED: test/release/consumer_smoke_test.exs:7-49, 297-325, 586-603] Reuse/extract this pattern and verify the consumer lock points at the artifact, not the checkout. Construct a production release of a host with the guide's real wrapper and schema; assert the packaged guide and extracted examples are the ones executed. Existing `test/support/guide_release_eval.exs` explicitly says `"It does not build or run a real release."` [VERIFIED: test/support/guide_release_eval.exs:1-4] It cannot satisfy REL-01 by itself. `MIX_ENV=prod mix release` assembles a release. [CITED: https://hexdocs.pm/mix/Mix.Tasks.Release.html]

Fresh `bin/<host> eval` must invoke the guide wrapper in a new VM with its required clients started, but no host application or Oban instance: assert one complete JSON document and the documented unread queue reason; verify no worker starts. In a separate live release, start the host with an Oban instance with queues/workers disabled, then invoke the same wrapper with `rpc`; assert observed seeded queue evidence, return to the caller, node liveness after the call, and stable job state. Run a second harmless liveness call to distinguish an RPC response from a still-running node. Capture streams separately; stop only the task-owned node even on failure. Check exit mapping through the dedicated Mix terminal, and do not call `System.halt` inside the reusable host wrapper. [VERIFIED: .planning/phases/204-incident-and-packaged-acceptance/204-CONTEXT.md; lib/mix/tasks/scrypath.diagnose.ex:18-30] Release eval/rpc lifecycle and exact command behavior must be confirmed against the actual target release, not the simulated helper. [CITED: https://hexdocs.pm/mix/Mix.Tasks.Release.html]

Use a task-owned disposable keyed Meilisearch and Postgres, with an admin-only provisioning path. Create a target index and retained matching task, plus a seed job in a separate transaction; wait for seed visibility before diagnosis. Give the runtime key only tested task-reading action and target index scope; verify the positive response includes the expected seeded target task. Independently show a missing task grant fails, unrelated-index evidence is unavailable, and a document/task write using the same runtime key is denied. Meilisearch exposes task listing via `GET /tasks`; scope behavior must be proved against the actual selected service version. [CITED: https://www.meilisearch.com/docs/reference/api/async-task-management/list-tasks]

Provision a non-owner, non-superuser database role separately, grant only access needed by the actual read, and verify role membership, inherited/PUBLIC privileges and effective table/schema privileges. Prove diagnosis reads a seeded matching job, then remove each required grant in isolation and observe denial/incomplete evidence; attempt writes and DDL with the runtime role and require denial. Restore grants between probes. Neither administrative setup nor permission probing belongs in the diagnostic wrapper. PostgreSQL object owners have inherent modification rights and inherited roles can confer privileges. [CITED: https://www.postgresql.org/docs/current/ddl-priv.html] Exact minimum grants are an experimental result, not assumed: record version, commands, positive witness and negative failures in phase evidence. [ASSUMED]

### Anti-patterns to avoid

- An empty task list is not a positive scope witness; seed and observe a matching task. [VERIFIED: .planning/phases/202-evidence-model-and-contract/202-CONTRACT.md]
- A path-backed child or simulated eval cannot prove packaged release behavior. [VERIFIED: test/mix/tasks/scrypath_diagnose_test.exs:11-17; test/support/guide_release_eval.exs:1-4]
- Do not merge stderr into stdout when proving the JSON-only boundary: the existing smoke harness does merge it. [VERIFIED: test/release/consumer_smoke_test.exs:600-603]
- Successful dispatch or completed tasks do not establish document visibility. [VERIFIED: .planning/phases/202-evidence-model-and-contract/202-CONTRACT.md]

## Don't Hand-Roll

| Problem | Use instead | Reason |
| --- | --- | --- |
| Archive and consumer isolation | Existing unpack/tag/isolated consumer harness | Proves the consumer resolves the actual package artifact. [VERIFIED: test/release/consumer_smoke_test.exs:7-49, 297-325, 586-603] |
| Documentation extraction | Existing guide fence helpers | Executes shipped guide text rather than a duplicated example. [VERIFIED: test/support/guide_release_eval.exs:9-13, 24-33] |
| Queue state discovery | Existing running Oban inspector | It obtains the repo and prefix from the instance and reports unread when unavailable. [VERIFIED: lib/scrypath/oban/inspect.ex:87-106] |

## Code Examples

Use the exact documented command, including the quiet setting:

```bash
MIX_QUIET=1 mix scrypath.diagnose MyApp.Post --json
```

Source: [VERIFIED: lib/mix/tasks/scrypath.diagnose.ex:4-15]. The concrete release wrapper and permission SQL should be taken from the executed guide and harness produced by the plans, not invented in this research.

## Common Pitfalls

- **Test-only config falsely passes:** evaluating the testing guide alone misses runtime overwrite. Execute both in their real order and plant the missing guard. [VERIFIED: .planning/phases/204-incident-and-packaged-acceptance/204-CONTEXT.md]
- **Queue appears empty in fresh eval:** the inspector requires an existing instance; assert `:no_running_instance` as unread, then separately establish a running instance with disabled workers. [VERIFIED: lib/scrypath/oban/inspect.ex:87-106]
- **Observer blindness:** a clean output is insufficient unless each leakage and mutation detector catches a planted fault; ensure observers are detached and streams are separate. [VERIFIED: .planning/phases/204-incident-and-packaged-acceptance/204-CONTEXT.md]
- **Permission false positive:** a privileged owner or inherited role can mask missing grants; seed and verify effective rights plus denial. [CITED: https://www.postgresql.org/docs/current/ddl-priv.html]

## Environment Availability

| Dependency | Observation | Consequence |
| --- | --- | --- |
| Elixir/Mix | asdf shims present; no version selected in this shell; installed versions listed include `1.17.3-otp-27`, `1.18.4-otp-27`, `1.19.0-otp-28`. [VERIFIED: command probe] | Select the project-supported toolchain explicitly before running checks. |
| Docker, psql | Executables present; daemon and services not probed or started. [VERIFIED: command probe] | Provision disposable services during execution; availability is not yet proven. |
| Context7 | `ctx7` command not found; no Context7 MCP tools exposed. [VERIFIED: tool inventory and command probe] | Official documentation consulted directly. |

No services were started during research. No missing dependency is known to block execution; actual service readiness remains unverified. [VERIFIED: command probe]

## Validation Architecture

ExUnit is the existing framework. The service-free first wave should run `mix format --check-formatted`, the diagnosis and task tests, the guide regression and focused docs contracts; the package/release and keyed-service tests run after fixture setup. `mix test test/scrypath/docs_contract_test.exs`, `mix docs --warnings-as-errors`, `mix verify.package`, and `mix verify.backend` are named project checks for relevant changes. [VERIFIED: CONTRIBUTING.md:11, 31-39, 171-187] Select the supported toolchain first.

| Requirement | Focused proof | Wave 0 gap |
| --- | --- | --- |
| EVAL-01 | `mix test test/scrypath/operator/diagnosis_test.exs` plus new independent/held-out incident cases | Add fixed-clock matrix, including prepared-index exclusion and overlapping source IDs. |
| EVAL-02 | Focused diagnosis and command tests with planted leak and mutation controls | Add isolated observers and separate child streams. |
| DOC-01 | `mix test test/release/testing_guide_run_test.exs test/scrypath/docs_contract_test.exs` plus actual guide fences | Add combined runtime/test config and guard-removal control; exercise both environments. |
| REL-01 | New focused packaged release acceptance against disposable keyed services, then `mix verify.package` and `mix verify.backend` | Add clean production consumer, real eval/rpc, permission matrix and teardown; wire into an appropriate recurring existing gate. |

Use the focused tests per task, relevant canonical gates per wave, and exact-head required lane mirrors before delivery. Recent Phase 203 recorded approximately 67 seconds for its package gate, 27 seconds for keyed backend checks, 511 seconds for core and 460 seconds for repository contracts; those are historical observations, not this phase's measured duration. [VERIFIED: .planning/phases/203-shared-adapters-and-ops-parity/203-VALIDATION.md] Record actual build and service setup times and avoid rebuilding the package independently for every scenario. After failures, tear down owned processes, temporary files and containers, and verify cleanup. [VERIFIED: AGENTS.md]

## Security Domain

| Concern | Application and control |
| --- | --- |
| Authentication and authorization | Real disposable backend key and non-owner DB role; enforce allowlist at host wrapper and test actual grants. [VERIFIED: .planning/phases/204-incident-and-packaged-acceptance/204-CONTEXT.md] |
| Input validation | Fixed schema allowlist; malformed arguments hit the documented fixed error path. [VERIFIED: lib/mix/tasks/scrypath.diagnose.ex:33-47, 79] |
| Data disclosure | Separate sentinels and fault controls for every requested output channel; host logs remain host-owned. [VERIFIED: .planning/phases/204-incident-and-packaged-acceptance/204-CONTEXT.md] |
| Session and cryptography | No new session or cryptographic mechanism in scope. [VERIFIED: .planning/phases/204-incident-and-packaged-acceptance/204-CONTEXT.md] |

## Assumptions Log

| # | Claim | Risk if wrong |
| --- | --- | --- |
| A1 | Exact minimal database and backend grants remain to be measured against the packaged release and chosen service versions. [ASSUMED] | A role may fail at runtime or carry unnecessary privilege; require both positive and negative probes before claiming proof. |

## Open Questions (RESOLVED)

1. **Rebuild interpretation:** assert live-index pending work and separately exercise a prepared-index rebuild outside the read window; no freshness claim or extra query. [VERIFIED: .planning/phases/204-incident-and-packaged-acceptance/204-CONTEXT.md]
2. **Release lifecycle:** use fresh real eval and a separate running-node rpc through the same narrow wrapper; do not substitute simulated eval. [VERIFIED: .planning/phases/204-incident-and-packaged-acceptance/204-CONTEXT.md; test/support/guide_release_eval.exs:1-4]
3. **Exact grants:** measure during execution using seeded witnesses, revoke-one-at-a-time and write-denial probes; do not hard-code unproven grants. This is an implementation verification task, not a scope decision. [ASSUMED]

## Sources and Metadata

- Repository sources cited inline; source contract: `.planning/phases/202-evidence-model-and-contract/202-CONTRACT.md`.
- Official references: [Mix releases](https://hexdocs.pm/mix/Mix.Tasks.Release.html), [Elixir Config](https://hexdocs.pm/elixir/Config.html), [Meilisearch task list](https://www.meilisearch.com/docs/reference/api/async-task-management/list-tasks), [PostgreSQL privileges](https://www.postgresql.org/docs/current/ddl-priv.html).
- Local reference prompts: `prompts/elixir-opensource-libs-best-practices-deep-research.md`, `prompts/elixir-oss-lib-ci-cd-best-practices-deep-research.md` support package and test discipline; current repository contract controls decisions. [VERIFIED: local prompt inspection]
- Confidence: repository architecture HIGH; official external guidance MEDIUM; unmeasured grants and costs LOW until execution. The `classify-confidence` seam returned LOW for websearch and MEDIUM with verification. [VERIFIED: classify-confidence command]
- Research date 2026-12-24; revisit external service permission behavior when service versions change.
