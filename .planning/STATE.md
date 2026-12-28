---
gsd_state_version: "1.0"
milestone: v1.52
milestone_name: UI quality ratchet
status: planning
last_updated: "2026-12-28T21:30:00.000Z"
last_activity: 2026-12-28
progress:
  total_phases: 4
  completed_phases: 0
  total_plans: 0
  completed_plans: 0
  percent: 0
---

# Project State

## Project Reference

See [PROJECT](PROJECT.md), updated 2026-12-28.

**Core value:** Make search indexing feel native to Ecto and ergonomic for Phoenix teams without hiding the operational realities of keeping search in sync.
**Current focus:** v1.52 UI quality ratchet — Phase 205 Copy Owner and Domain Language.

## Current Position

Phase: 205 of 208 (Copy Owner and Domain Language)
Plan: — of TBD
Status: Ready to plan
Last activity: 2026-12-28 — Roadmap written; 25 of 25 requirements mapped across Phases 205–208.

Progress: [░░░░░░░░░░] 0%

## Performance Metrics

**Plans by milestone:** v1.46: 16 · v1.47: 8 · v1.48: 6 · v1.49: 13 · v1.50: 10 · v1.51: 7. Per-plan durations live in the milestone archives.
**v1.52:** no plan executed yet.

## Accumulated Context

### Decisions

Full decision log lives in PROJECT.md Key Decisions. Recent decisions affecting this work:

- v1.52 roadmap (2026-12-28): 205 copy owner and domain language (COPY-01..04, GATE-01..04 standing), 206 coverage ledger and proof seam (COVER-01..05, PROOF-01..04, STORY-01, STORY-02, STORY-04), 207 the four missing screen stories and the catalog thumbnail view (STORY-03, VIEW-01, VIEW-02), 208 browser sweep and lane pre-work (SWEEP-01, SWEEP-02). Cut line after 207; 208 is the rendered-quality backstop.
- ADR 0003: UI quality is enforced by ratchets with a shrink-only baseline, not a generator or a scored critic. Stories are authored against one shared brief.
- Maintainer guardrail (2026-12-28): the copy owner and coverage ratchet must earn real value; if either becomes red tape or over-engineering, shrink or drop it and record why.
- Milestone acceptance is numeric: six screens storied with required states, zero uncited screen stories, zero unjustified render-only on screens and flows, zero in-scope copy hits, ceilings at target, sweep green on a recorded run count. A green catalog is not a design sign-off.
- Each phase has a five-plan cap; ask before exceeding seven plans in the milestone. Every ratchet ships with a planted failure and a deletion condition; baselines change only with recorded maintainer acceptance.
- The catalog thumbnail view (maintainer, 2026-12-28, clarified across three messages): jobs stack vertically one after another, never side by side; within a job the flow steps wrap across rows, each step led by its name with a mini thumbnail and a brief description below it.
- Storybook is the UI review surface (127.0.0.1:4003, `CATALOG_PORT` may deviate and the deviation is recorded); the 4002 preview stays the mounted-behaviour surface.
- v1.51 milestone-end review was deferred by the maintainer to the post-build check-in; FLOW-04 is partial, not skipped. Its feedback, when it comes, feeds this milestone's copy and coverage work.

### Pending Todos

- v1.51 release PR 245 is open and behind `main`; merging it or publishing Hex needs the maintainer's explicit yes.
- sigra 1.20.0 is retired upstream in favor of `~> 1.5.0`; moving to it is a downgrade that does not remove the cloak advisories, so it is not taken yet.
- Handed to the maintainer and not started: F2, D2, F3 and the review items in the v1.49 audit (F1, F4 and F5 went into v1.50).

### Blockers/Concerns

None blocking. Standing conditions (not blockers):

- `deep-quality` is an advisory red: cloak and cloak_ecto through optional sigra, the retired sigra 1.20.0 release, and ten `mdex` advisories in `scrypath_ops` ([CI ledger](reference/CI-EFFICIENCY.md) finding 36). The other three dependency graphs are clean; the audit stays fail-closed.
- The retained UI preview (`.planning/UI-PREVIEW.json`) records pre-squash commits; refresh it to current `main` before any rendered ops evidence that uses it. v1.52 reads the storybook by default.
- Unrelated dirty `.planning/config.json` and `.planning/state.json` edits stay out of owned commits.
- `ecommerce-mounted (required)` is marginal against its 900 s budget ([CI ledger](reference/CI-EFFICIENCY.md) findings 34 and 37).
- v1.51 audit debt: a newly dead `Posture.queue_unused?/1`, older dead helpers, and a fixed-timing CLI test that times out on slow machines.

## Deferred Items

| Category | Item | Status | Deferred At | Milestone |
|----------|------|--------|-------------|-----------|
| verification_gaps | Archived Phase 124 owner gate | human_needed; prior acknowledgment retained | 2026-10-26 | v1.44 |
| deferred_items | Archived Phase 173 shell-contract note | deferred; prior acknowledgment retained | 2026-10-26 | v1.44 |
| verification_gaps | Archived Phase 199 human_needed | human_needed; prior maintainer-approved override retained | 2026-12-28 | v1.51 |

Three phase-freshness overrides (182–184) and four v1.49 overrides (195–197 freshness, 198 not run) remain as recorded; no report status was rewritten. The Phase 199 override was approved on 2026-12-24.

## Session Continuity

Last session: 2026-12-28
Stopped at: v1.52 roadmap written; Phase 205 ready to plan
Resume file: None

## Operator Next Steps

- Next: `/gsd-discuss-phase 205` once the roadmap is approved.
