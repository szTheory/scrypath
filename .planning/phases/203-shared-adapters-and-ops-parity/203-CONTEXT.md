# Phase 203: Shared Adapters and Ops Parity - Context

**Gathered:** 2026-12-24
**Status:** Ready for planning

<domain>
## Phase Boundary

Expose the version 0.1 report to Mix and deployed hosts. Align Search health with the collector and verdict. Phase 204 owns the packaged acceptance exercise and incident guide.

</domain>

<decisions>
## Implementation Decisions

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

</decisions>

<code_context>
## Existing Code Insights

### Reusable Assets

Phase 202 supplies Diagnosis.collect/3, verdict/1 and Report.encode/2. Reuse the current configuration resolver. The public task allowlist is in test/support/release/package_contract.ex.

### Established Patterns

Existing tasks launch the host and allow CLI credentials. The diagnosis command needs a narrower lifecycle and parser. Search health and Control room share the Posture model. The current sync_status path discards the other source on failure.

### Integration Points

Use lib/scrypath.ex, lib/mix/tasks, the package and guide contracts, scrypath_ops/lib/scrypath_ops/posture.ex and the Search health component. Respect the brand playbook and retained preview workflow.

</code_context>

<specifics>
## Specific Ideas

Run a fresh host process without Oban and verify the unread queue remains visible. Compare sibling failures, unavailable evidence, empty backend history, success-only cuts, relevant cuts, unused queues, refresh failures and mixed fleets. Keep the existing progress line and no new screen.

</specifics>

<deferred>
## Deferred Ideas

No write actions, new credentials, connected CLI or per-schema sync configuration. Packaged release proof and full incident guidance remain Phase 204.

</deferred>
