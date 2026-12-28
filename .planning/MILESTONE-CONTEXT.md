# Milestone context: v1.52 UI quality ratchet

Prepared from the [automated UI ratchet synthesis](research/ui-automation-ratchet/SYNTHESIS.md) and the 2026-12-28 grill, where the maintainer accepted every recommendation and asked for autonomous execution ("dark software factory"), with one guardrail: the copy owner and coverage ratchet must earn real value or be shrunk or dropped with the reason recorded.

**Goal:** Make the ScrypathOps catalog complete and honest with deterministic ratchets, then fill in the missing screens and fix the user-facing language.

## Target features

- A copy owner and a domain-language scan over rendered text and attribute text; all in-scope copy defects fixed.
- A coverage ledger (screens, required states, job citations, component exemptions) with a shrink-only baseline and pinned ceilings.
- A proof seam keyed by scenario id, evaluated against both the static story render and a mounted LiveView test.
- Screen stories for Control room, Sync and index, Search with saved searches, and Help, with their required states and a phone story each.
- A catalog thumbnail view: jobs stacked vertically, each job's flow steps in wrapping rows, each step led by its name with a mini thumbnail and a brief description below.
- Optional: a thin advisory browser sweep (axe, overflow, console errors; no pixel baselines).

## Required states (closed set)

populated, empty, setup-missing, loading, error, partial, disabled, stale, long-content, mobile. Loading only where the LiveView really has it; otherwise a reasoned exemption.

## Settled decisions

1. Ratchet plus authored stories; no generator (ADR 0003).
2. ScrypathOps catalog only; no demo storefront, website or README changes.
3. `GLOSSARY.md` is the human source; `ScrypathOps.Copy` owns status/domain words and raises on unmapped; `copy_rules.json` keeps structural rules; a coverage test binds them.
4. Central `ScrypathOps.Catalog.Proof` keyed by story path and scenario id.
5. JSON ledger plus pinned ceilings; baseline changes need recorded maintainer acceptance.
6. Start after v1.51 is archived (done 2026-12-28).
7. Browser sweep optional, advisory, no pixels, promotion later.
8. Fix all in-scope copy defects now; baseline only coverage and structure gaps.
9. Coverage per screen; component exemptions shrink and are pruned to genuinely internal components.
10. Closed state set above.
11. One phone story per screen showing its densest state.
12. Hard-fail new violations; waivers with a reason and revisit condition, added only by the maintainer; job citation warns for one phase then errors; `render only` only for primitives and closed hook-only/no-fixture reasons.
13. Prove the seam on Failed sync first, then Search health, then the four missing screens.
14. Authoring brief at `.planning/reference/STORY-AUTHORING.md`, linked from AGENTS.md.
15. New `.planning/UI-FEEDBACK-INBOX.md` with stable ids and catalog mapping.
16. Structure: duplicate text and zero-metric decoration now; nested-panel detection, census and contrast math deferred.
17. Glossary pass proposes missing user-facing terms to the maintainer.
18. Non-gating adversarial review step (four clusters, four user lenses), no score.
19. Pre-work PR: triage the browser lane that failed 7 of 8 nightlies and remove the vacuous `harness.spec.ts` assertion.
20. Done: six numeric conditions (all six screens storied with required states; zero uncited screen stories; zero unjustified render-only on screens and flows; zero in-scope copy hits; ceilings at target; sweep green on a recorded run count).
21. Catalog thumbnail view spec (maintainer, 2026-12-28): jobs stack vertically; within a job the flow steps wrap across rows, each step led by its name with a mini thumbnail and a brief description below; thumbnails are small live renders.

## Non-goals

No story generator; no LLM critic or score; no pixel baselines in CI; no flow-prose gates; no second canon or inventory; no static Storybook export; no fixture format helpers beyond a no-placeholder lint.

## Starting point (verified)

19 stories across six tiers; 2 of 6 screens storied; 48 of 53 components and 4 of 6 routes in `@no_story`; 11 variations `render only`; provenance proof is a substring match; no loading story, no phone frame, no axe on stories, no standing visual baseline.
