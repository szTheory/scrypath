# Phase 202: Evidence Model and Contract - Context

**Gathered:** 2026-12-24
**Status:** Ready for planning

<domain>
## Phase Boundary

Deliver independent bounded evidence, a shared per-schema verdict and the safe versioned report. Phase 203 owns public entry points and Ops integration. Phase 204 owns packaged acceptance and incident guidance.

</domain>

<decisions>
## Implementation Decisions

### Evidence and precedence
- A failed, retrying or pending item means problem even if a sibling read failed. Without observed work, missing required evidence means incomplete. Clear requires complete relevant lists and verified visibility. Success-only truncation is disclosed separately. — **Reversibility:** costly — consumers rely on the verdict.

### Report and exit contract
- Start with format 0.1 and closed read-only next-check codes. Reserve Mix exits 0 for clear, 1 for tool or invocation error, 2 for observed work and 3 for incomplete. — **Reversibility:** costly — scripts rely on the version and exit mapping.

### Privacy
- Limit output to 32 KiB and 20 source-qualified work IDs per source. Omit raw errors, payloads and secrets. — **Reversibility:** costly — changing the disclosure policy affects consumers.

### Decided autonomously
- [Collection] Q: "How to read sources?" → Selected: "Reuse the existing bounded status readers independently, preserving legacy fail-fast status behavior" — internal call order is local
- [Collection] Q: "How to handle visibility?" → Selected: "Require positive evidence of visibility for a clear verdict. An ambiguous empty response is incomplete" — the proof mechanism is internal
- [Verdict] Q: "How to classify work?" → Selected: "Use Search health priority failed, retrying, pending. Include cancellations as failed in status and preserve failed-work API semantics" — the shared internal ranking is isolated
- [Verdict] Q: "How to test uncertainty?" → Selected: "Use paired source failures, scoped keys, cut windows, unused queues and success-only truncation" — fixtures can be extended
- [Projection] Q: "How to classify errors?" → Selected: "Reuse closed reason classes, use unknown for unrecognized inputs and keep free text private" — classification implementation is internal
- [Projection] Q: "Which references to keep?" → Selected: "Keep newest validated decimal work IDs per source and mark omitted details independently of source completeness" — the sampling algorithm is local
- [Projection] Q: "How to enforce bounds?" → Selected: "Check encoded size and return a safe minimal error if necessary, never cut serialized JSON" — the encoder is private

### the agent's Discretion

Use existing dependencies. Keep the report small, identify the schema, library, time, mode and explicit environment or unknown. Fail closed on unsupported versions and codes. Preserve partial counts and distinguish sampled detail from complete evidence.

</decisions>

<code_context>
## Existing Code Insights

### Reusable Assets

The existing task windows and Oban state reads have bounds and truncation flags. The failed-work translator already classifies errors. Reuse its classification without serializing its recovery payload.

### Established Patterns

Status.fetch currently fails on the first source error. Search health ranks failed, retrying, pending, unverified and clear. Preserve that ordering and add completeness checks.

### Integration Points

See lib/scrypath/operator/status.ex, lib/scrypath/meilisearch/tasks.ex, lib/scrypath/oban/inspect.ex and scrypath_ops/lib/scrypath_ops/posture.ex. Use the research in .planning/research/v1.51.

</code_context>

<specifics>
## Specific Ideas

The maintainer approved the contract direction. A known failure with a missing queue remains a problem and still shows the missing queue. A scoped key returning no tasks cannot prove visibility by itself.

</specifics>

<deferred>
## Deferred Ideas

No repair actions, remote authentication, per-schema sync configuration or new runtime dependencies.

</deferred>
