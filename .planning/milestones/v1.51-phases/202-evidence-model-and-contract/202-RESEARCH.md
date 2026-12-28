# Phase 202: Evidence Model and Contract — Research

<user_constraints>
## User Constraints (from CONTEXT.md)

### Locked Decisions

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

### Deferred Ideas (OUT OF SCOPE)

No repair actions, remote authentication, per-schema sync configuration or new runtime dependencies.
</user_constraints>

<phase_requirements>
## Phase Requirements

| ID | Description | Research support |
|---|---|---|
| OBS-01, OBS-02 | Independent source observations, unused/unread/error distinctions and truncation | Collector and visibility proof below. [VERIFIED: .planning/REQUIREMENTS.md] |
| OBS-03 | Preserve problem precedence and legacy caller contracts | Pure verdict and explicit compatibility tests below. [VERIFIED: .planning/REQUIREMENTS.md] |
| OBS-04 | Bounded source-qualified references, reason classes and next checks | Explicit safe projection and numeric ID rules below. [VERIFIED: .planning/REQUIREMENTS.md] |
| RPT-01, RPT-02 | Versioned, typed, bounded and private report | Schema and encoded-byte tests below. [VERIFIED: .planning/REQUIREMENTS.md] |
| FLOW-01–04 | Publication approval, scope/plan limits, verification, milestone review | Preserve standing milestone workflow in roadmap. [VERIFIED: .planning/ROADMAP.md] |
</phase_requirements>

## Summary

Build a new internal collector that reads each bounded source independently, followed by a pure shared decision and a strict projection. Keep the existing public fail-fast readers and their outputs unchanged. The current task visibility check detects one hidden-history case, but accepting an empty response is not positive proof. [VERIFIED: lib/scrypath/operator/status.ex:109-136; lib/scrypath/meilisearch/tasks.ex:94-124]

**Primary recommendation:** treat empty history as incomplete unless a separate, positively validated proof establishes access to the target index's task history; retain a known problem even when visibility or the other source is unknown. [VERIFIED: .planning/phases/202-evidence-model-and-contract/202-CONTEXT.md]

## Architectural Responsibility Map

| Capability | Primary tier | Secondary tier | Rationale |
|---|---|---|---|
| Bounded collection | Library core | Meilisearch / Oban | Source-specific reads; independent evidence. [VERIFIED: lib/scrypath/operator/status.ex:109-136; lib/scrypath/oban/inspect.ex:54-93] |
| Per-schema verdict and projection | Library core | Later adapters | One decision for later CLI and Ops integration. [VERIFIED: .planning/ROADMAP.md] |
| Presentation and process exit | Later adapters | Core | Phase 203 owns entry points and Ops. [VERIFIED: .planning/phases/202-evidence-model-and-contract/202-CONTEXT.md] |

## Project Constraints (from AGENTS.md)

- No new worktrees; preserve unrelated changes; follow CONTRIBUTING verification and use cheap checks first. [VERIFIED: AGENTS.md]
- Keep dependencies small and existing fixture project separate; no publication or release-PR merge without explicit approval; maximum five plans per phase and ask before exceeding seven milestone plans. [VERIFIED: AGENTS.md; .planning/REQUIREMENTS.md]
- Local lane mirrors precede pushes; require keyed external contracts, and retain evidence of skips. UI integration belongs to a later phase and follows the repository review process. [VERIFIED: AGENTS.md; .planning/REQUIREMENTS.md]
- Do not put absolute home paths or account names into committed artifacts. Consult relevant local search/Elixir material under prompts. [VERIFIED: AGENTS.md]

## Standard Stack

Use the existing dependency lock and add nothing. Exact declared constraints: `{:ecto, "~> 3.13"}`, `{:oban, "~> 2.21", optional: true}`, `{:req, "~> 0.6.1 or ~> 0.7"}`, `{:jason, "~> 1.4"}`; declared Elixir constraint `"~> 1.17"`. [VERIFIED: mix.exs:10-17,117-124] The lock currently records Ecto `3.14.3`, Oban `2.24.2`, Req `0.7.5`, and Jason `1.4.5`. [VERIFIED: mix.lock:11-34] These are locked versions, not claims about current registry releases. ExUnit and existing source fixtures provide the local test pattern. [VERIFIED: test/scrypath/operator/status_test.exs:1-24]

## Architecture Patterns

```mermaid
flowchart LR
  A[Schema and configuration] --> B[Independent bounded reads]
  B --> C[Backend evidence]
  B --> D[Queue evidence]
  C --> E{Observed problem?}
  D --> E
  E -- yes --> F[Problem verdict]
  E -- no --> G{Required evidence complete and visible?}
  G -- no --> H[Incomplete verdict]
  G -- yes --> I[Clear verdict]
  F --> J[Allowlisted bounded report]
  H --> J
  I --> J
```

### Visibility proof and legacy compatibility

1. `Tasks.read_history` queries separate windows and aborts that read on an error. Its `ensure_visible` only rejects `results == []` and positive `total`; other responses pass. A zero-total or missing-total empty response therefore supplies no positive proof. [VERIFIED: lib/scrypath/meilisearch/tasks.ex:19-31,53-81,94-124]
2. Carry visibility as a distinct evidence field in the new path, without tightening `Status.fetch/3` or `FailedWork.Retrieval.fetch/3`: both currently use a fail-fast `with`. [VERIFIED: lib/scrypath/operator/status.ex:109-125; lib/scrypath/operator/failed_work/retrieval.ex:8-18]
3. A candidate proof is a successfully returned, normalized task whose index is exactly the requested index; first prove with keyed real-backend tests that this implies visibility of the relevant task histories under supported Meilisearch versions and credentials. [ASSUMED] A distinct index endpoint or a host-supplied boolean is not established as task-access proof by the cited task API. No validated witness means incomplete, including truly empty history; never create a task to manufacture evidence. [CITED: https://www.meilisearch.com/docs/reference/api/async-task-management/list-tasks]
4. Preserve the source list's completion markers separately from visibility. Pending and failed cuts block clear, including an empty cut list; a success-only cut remains disclosed without itself forcing incomplete. [VERIFIED: lib/scrypath/operator/status.ex:139-156; .planning/phases/202-evidence-model-and-contract/202-CONTEXT.md]
5. In the queue, only the reader's positive observed result proves an empty read; modes with no queue mark it unused. An unavailable or unsupported instance is not an observed empty queue. The exact reasons are `:sync_mode | :oban_not_available | :no_running_instance | :unsupported_engine`. [VERIFIED: lib/scrypath/oban/inspect.ex:43-67,87-110]

### Classification and compatibility

Rank observed work before incompleteness: failed, then retrying, then pending; otherwise incomplete before clear. Preserve every source's evidence and failure state independently. Status maps cancellation to failure, while failed-work's retrieval behavior must remain unchanged. [VERIFIED: lib/scrypath/operator/state.ex:75-95; lib/scrypath/operator/failed_work/retrieval.ex:8-18; .planning/phases/202-evidence-model-and-contract/202-CONTEXT.md]

Reason classes are exactly `:transport | :validation | :backend_rejected | :queue_exhausted | :unknown`; extract and reuse the existing classifier without changing its legacy constructors. Queue translation constructs recovery details and arbitrary reason text, so projection must never serialize its complete output. [VERIFIED: lib/scrypath/operator/failed_work.ex:78-86; lib/scrypath/operator/failed_work/translation.ex:34-57,72-82,181-207]

### Safe projection

Use an explicit map of permitted fields, with closed enumerations and bounded strings. A `State` identifier is `id: term()` and references/metadata are maps: never assume either is already safe. [VERIFIED: lib/scrypath/operator/state.ex:13-25] Accept only nonnegative integers or fully consumed ASCII decimal strings within an explicit digit bound, canonicalize to decimal strings, order by numeric value descending, deduplicate per source, and retain at most 20 per source. [ASSUMED] Reject malformed, signed, whitespace, partial, huge or nonnumeric IDs; count them as omitted, rather than echoing them. Represent source and ID separately so equal IDs from different sources remain distinguishable. Counts include observed entries regardless of reference eligibility and are lower bounds when relevant source lists are cut. [VERIFIED: .planning/phases/202-evidence-model-and-contract/202-CONTEXT.md]

Build only closed next-check codes paired with fixed explanations; no commands, raw exceptions, payloads, credential-bearing URLs, arbitrary environment strings or recovery actions. Enforce the size after JSON encoding in bytes (32 KiB = 32,768 bytes); return a fixed minimal safe error if over budget, with no byte slicing. Pin version `0.1`, required fields, allowed values and unsupported-version/code behavior with contract tests. [VERIFIED: .planning/phases/202-evidence-model-and-contract/202-CONTEXT.md]

## Don't Hand-Roll

| Problem | Use instead | Why |
|---|---|---|
| Queue and task enumeration | Existing bounded readers | They implement windowing, cut markers and queue read budget. [VERIFIED: lib/scrypath/meilisearch/tasks.ex:49-82; lib/scrypath/oban/inspect.ex:18-31,126-146] |
| JSON escaping and serialization | Existing Jason dependency | Keep one encoded JSON document and measure its bytes. [VERIFIED: mix.exs:117-124] |
| Failure categorization | Existing translation classification | Preserve stable classes and avoid parallel inference rules. [VERIFIED: lib/scrypath/operator/failed_work/translation.ex:181-207] |

## Common Pitfalls

- **False clear:** empty, malformed, or inaccessible task history cannot independently prove visibility; missing relevant windows remain incomplete. [VERIFIED: lib/scrypath/meilisearch/tasks.ex:94-124]
- **Hidden problem:** collect both sources even after one fails; preserve known work and report the failed source separately. [VERIFIED: .planning/phases/202-evidence-model-and-contract/202-CONTEXT.md]
- **Information leakage:** `FailedWork` includes reason, metadata and recovery; `State` contains open-ended reference and metadata. Project only explicitly approved fields, and test hostile text across output and error paths. [VERIFIED: lib/scrypath/operator/failed_work.ex:58-75; lib/scrypath/operator/state.ex:15-25]
- **Overclaiming:** task completion or an empty history is not proof of current document visibility; reads occur at different times and history has retention limits. [VERIFIED: lib/scrypath/operator/status.ex:5-6,22-25; .planning/REQUIREMENTS.md]
- **Compatibility regression:** shared helper extraction must not change legacy status failure ordering, error tuples, cancellation behavior, or failed-work recovery semantics; retain existing tests and add focused contract assertions. [VERIFIED: lib/scrypath/operator/status.ex:109-125; lib/scrypath/operator/failed_work/translation.ex:60-82]

## Validation Architecture

Existing ExUnit tests: `test/scrypath/operator/status_test.exs`, `test/scrypath/operator/failed_work_test.exs`, `test/scrypath/meilisearch/tasks_test.exs`. [VERIFIED: repository file inventory] Run the focused files with `mix test` first, then the repository's applicable CONTRIBUTING lane mirrors. [VERIFIED: AGENTS.md] New focused files should cover:

| Requirements | Cases |
|---|---|
| OBS-01–03 | Both paired source failures; observed failure plus unread sibling; each mode's unused/unread queue; cut empty pending/failed windows; success-only cut; cancellation; regression of both legacy APIs. [VERIFIED: .planning/REQUIREMENTS.md] |
| OBS-02–03 | Real keyed backend: target-scoped and wrong-index keys, genuinely empty history, non-empty history, scoped hidden data, and permission denial; distinguish witness, ambiguity and source error. [ASSUMED] |
| OBS-04, RPT-01–02 | Overlapping source IDs, numeric sorting, malformed/oversized IDs, >20 references, omission counts independent of cuts, hostile text, exact byte limit, minimal overflow error, unknown version/codes and stable shape. [VERIFIED: .planning/REQUIREMENTS.md; .planning/phases/202-evidence-model-and-contract/202-CONTEXT.md] |

## Security Domain

Relevant controls: validate the finite contract and allowlist every emitted field; avoid creating atoms from untrusted input, include no arbitrary backend/queue strings in errors or report, and exercise read-only paths with mutation-detecting fakes. [VERIFIED: .planning/REQUIREMENTS.md; lib/scrypath/oban/inspect.ex:39-41,207-220] Authentication, storage permissions and host logging remain deployment responsibilities; keyed external acceptance must establish actual grants, not infer them from mocks. [VERIFIED: .planning/REQUIREMENTS.md] No new cryptography is required by this phase. [ASSUMED]

## Environment Availability

Elixir and Mix shims exist, but `elixir --version` returned “No version is set for command elixir”; choose an already installed compatible toolchain for execution before relying on commands. [VERIFIED: local command probe] No tests or live service probes were run for this research. Keyed Meilisearch availability and permission behavior remain unverified. [ASSUMED]

## Assumptions Log

| Claim | Risk if wrong | Required follow-up |
|---|---|---|
| A returned target-index task can serve as positive visibility proof. | False clear if permissions can filter other relevant tasks. | Real keyed tests across supported target behavior; otherwise remain incomplete. |
| Nonnegative bounded decimal IDs and numeric ordering are suitable report representation. | Future provider ID domain may differ. | Pin limits and rejection/omission behavior in format 0.1 tests. |
| The listed keyed scenarios and no new cryptography cover this phase's proof needs. | Untested permissions or hidden implementation dependency. | Review actual deployed backend/version and read path during implementation. |

## Sources and Confidence

- HIGH: source files and phase decisions cited inline; existing code semantics and locked policy were read directly.
- MEDIUM: [Meilisearch task API](https://www.meilisearch.com/docs/reference/api/async-task-management/list-tasks) describes task listing and required scopes, but does not establish the proposed visibility witness for empty histories.
- LOW: proposed positive-witness implication and ID bounds require executable proof or an explicit conservative incomplete result.

**Research date:** 2026-12-24. **Overall confidence:** MEDIUM; source behavior is clear, but positive visibility for empty history is unresolved.
