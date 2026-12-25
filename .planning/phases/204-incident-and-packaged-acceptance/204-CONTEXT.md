# Phase 204: Incident and Packaged Acceptance - Context

**Gathered:** 2026-12-24
**Status:** Ready for planning

<domain>
## Phase Boundary

Verify the approved single-schema diagnosis through deterministic incidents and a real packaged consumer. Give operators an executable guide and protect the offline stub when the two setup guides are combined. Keep the existing public contract, dependency set and fixture project.

</domain>

<decisions>
## Implementation Decisions

### Decided autonomously

- [Incident evaluation] Q: "What does a pending rebuild establish?" → Selected: "Assert pending live-index sync work and test a separate prepared-index rebuild outside the read window. Explain the limit explicitly." The existing collector reads live-index document tasks. No additional query or claim of document freshness.
- [Tests] Q: "How should evidence be checked?" → Selected: "Use fixed-clock incidents with independently written expectations for the verdict, priority, sources, work IDs and next checks. Reserve held-out combinations, including an unread queue, missing history, overlapping IDs and hostile content." Reuse the existing test seams. Model scoring remains advisory.
- [Privacy] Q: "How should leaks and mutations be detected?" → Selected: "Use distinct sentinels across returned data, errors, process streams, library logs and telemetry. Reject unexpected calls, verify state and exercise planted leaks. Detach observers and distinguish host-owned logging." The test instrumentation is local.
- [Release] Q: "How should the host prove the two lifecycles?" → Selected: "Build a clean consumer from the unpacked Hex artifact. Invoke a fixed, allowlisted host wrapper from a real release. Fresh eval leaves the queue unread. A live node has an Oban instance with workers disabled and proves the caller and node survive." Only the dedicated terminal maps exits. The host owns release access.
- [Permissions] Q: "How should least privilege be established?" → Selected: "Use disposable keyed Meilisearch and a non-owner database role. Establish positive access with a seeded observation and deny missing grants and writes in the test harness. Check inherited grants. Keep fixture provisioning and permission probes separate from diagnosis." No production access or general remote command interface.
- [Guide] Q: "How should examples remain executable?" → Selected: "Use the actual guide examples in the consumer and child tests. Use the approved quiet Mix invocation. Explain bounded history, missing sources, credentials, logging, exit behavior and unrestricted shell authority." Keep the host example narrow.
- [Test configuration] Q: "How should the offline stub survive runtime configuration?" → Selected: "Guard the golden-path Scrypath runtime block with config_env() != :test. Apply the actual examples in order and exercise the non-test settings, with a planted missing guard." Preserve unrelated runtime settings.

</decisions>

<canonical_refs>
## References

- .planning/ROADMAP.md and .planning/REQUIREMENTS.md
- .planning/research/203-delivery.md and .planning/research/v1.51/SUMMARY.md
- .planning/milestones/v1.50-MILESTONE-AUDIT.md
- .planning/phases/202-evidence-model-and-contract/202-CONTRACT.md
- .planning/phases/203-shared-adapters-and-ops-parity/203-VALIDATION.md
- guides/operator-mix-tasks.md, guides/golden-path.md and guides/testing-your-app.md
- test/release/consumer_smoke_test.exs and test/release/testing_guide_run_test.exs
- prompts/elixir-opensource-libs-best-practices-deep-research.md and prompts/elixir-oss-lib-ci-cd-best-practices-deep-research.md
- [Mix releases](https://mix.hexdocs.pm/Mix.Tasks.Release.html), [Elixir configuration](https://elixir.hexdocs.pm/Config.html), [Meilisearch task permissions](https://www.meilisearch.com/docs/reference/api/async-task-management/list-tasks) and [PostgreSQL privileges](https://www.postgresql.org/docs/current/ddl-priv.html)

</canonical_refs>

<code_context>
## Existing seams

The public function returns an outcome and a JSON document. The terminal command uses the host configuration and should run with MIX_QUIET=1. The queue inspector uses a running instance. The existing release guide harness simulates evaluation, so use a real release for acceptance. Test the exact guide fences against the package.

</code_context>

<deferred>
## Deferred

No repair actions, new public options, authenticated agent gateway, connected CLI, new dependencies or UI redesign. Explicit release approval and the milestone-end review remain separate boundaries. Two plans remain within the approved seven.

</deferred>
