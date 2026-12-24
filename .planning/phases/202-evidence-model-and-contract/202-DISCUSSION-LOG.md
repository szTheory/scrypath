# Phase 202: Evidence Model and Contract - Discussion Log

> Audit trail only. Decisions are in CONTEXT.md.

**Date:** 2026-12-24
**Phase:** 202
**Areas discussed:** evidence, contract, privacy

## Evidence and precedence

| Option | Description | Selected |
| --- | --- | --- |
| Recommended | A failed, retrying or pending item means problem even if a sibling read failed. Without observed work, missing required evidence means incomplete. Clear requires complete relevant lists and verified visibility. Success-only truncation is disclosed separately. | ✓ |
| Alternative | Require full success history even for a narrow verdict | |

**User’s choice:** Approve the recommended contract.

## Report and exit contract

| Option | Description | Selected |
| --- | --- | --- |
| Recommended | Start with format 0.1 and closed read-only next-check codes. Reserve Mix exits 0 for clear, 1 for tool or invocation error, 2 for observed work and 3 for incomplete. | ✓ |
| Alternative | Expose raw status structures or use a different exit mapping | |

**User’s choice:** Approve the recommended contract.

## Privacy

| Option | Description | Selected |
| --- | --- | --- |
| Recommended | Limit output to 32 KiB and 20 source-qualified work IDs per source. Omit raw errors, payloads and secrets. | ✓ |
| Alternative | Publish counts alone or expose unrestricted details | |

**User’s choice:** Approve the recommended contract.

## Decided autonomously

[auto] [Collection] Q: "How to read sources?" → Selected: "Reuse the existing bounded status readers independently, preserving legacy fail-fast status behavior" — internal call order is local
[auto] [Collection] Q: "How to handle visibility?" → Selected: "Require positive evidence of visibility for a clear verdict. An ambiguous empty response is incomplete" — the proof mechanism is internal
[auto] [Verdict] Q: "How to classify work?" → Selected: "Use Search health priority failed, retrying, pending. Include cancellations as failed in status and preserve failed-work API semantics" — the shared internal ranking is isolated
[auto] [Verdict] Q: "How to test uncertainty?" → Selected: "Use paired source failures, scoped keys, cut windows, unused queues and success-only truncation" — fixtures can be extended
[auto] [Projection] Q: "How to classify errors?" → Selected: "Reuse closed reason classes, use unknown for unrecognized inputs and keep free text private" — classification implementation is internal
[auto] [Projection] Q: "Which references to keep?" → Selected: "Keep newest validated decimal work IDs per source and mark omitted details independently of source completeness" — the sampling algorithm is local
[auto] [Projection] Q: "How to enforce bounds?" → Selected: "Check encoded size and return a safe minimal error if necessary, never cut serialized JSON" — the encoder is private

## Deferred Ideas

Writes and connected access remain outside the milestone.
