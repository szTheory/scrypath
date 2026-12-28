# Roadmap: Scrypath

## Milestones

- ✅ **v1.51 Agent diagnosis** — Phases 202–204 (7 plans, 17 requirements accounted for; one read-only versioned diagnosis shared by Mix, a release-callable function and the Ops screens; shipped to `main` via PRs #244, #246, #247, #248; `tech_debt`; the milestone-end review was deferred by the maintainer to the post-build check-in) — [archive](milestones/v1.51-ROADMAP.md)
- ✅ **v1.50 Adopter-ready** — Phases 199, 199.1, 200 and 201 (10 plans, 22 requirements, Hex 0.4.0 through 0.4.2, 2026-12-24, verification override) — [archive](milestones/v1.50-ROADMAP.md)
- ✅ **v1.49 Catalog foundation** — Phases 195–197 (3 phases, 13 plans, 20 of 23 requirements; Phase 198 and SCALE-01 to SCALE-03 cut by the maintainer; shipped to `main` via PRs #171, #174, #177 and review PRs #180 to #186 plus the closeout; `tech_debt`; not released to Hex) — [archive](milestones/v1.49-ROADMAP.md)
- ✅ **v1.48 Discovery and onboarding** — Phases 192–193 (2 phases, 6 plans, 13 of 16 requirements; Phase 194 and SITE-07 to SITE-09 cut at the entry-point checkpoint; shipped to `main` 2026-11-21 via PRs #160, #163, #164; `tech_debt`; Hex 0.3.20 carries Phase 192, the Phase 193 regroup waits for the next release) — [archive](milestones/v1.48-ROADMAP.md)
- ✅ **v1.47 Brand completion** — Phases 188.1, 189–191 (4 phases, 8 plans, 18 of 18 requirements; shipped to `main` 2026-11-20 via PRs #149, #152, #153, #154; `tech_debt`; not released to Hex; website deployed) — [archive](milestones/v1.47-ROADMAP.md)
- ✅ **v1.46 Brand foundation and re-skin** — Phases 186–188 (3 phases, 16 plans, 27 of 29 requirements; shipped to `main` 2026-11-19 via PRs #137, #138, #139, #143; `tech_debt`; not released to Hex; Phases 189 and 190 landed in v1.47) — [archive](milestones/v1.46-ROADMAP.md)
- ✅ **v1.45 Foundation and CI** — Phases 182–185 (archived locally 2026-11-01; qualified `tech_debt` closeout; final-source acceptance external; merge/publication separate) — [archive](milestones/v1.45-ROADMAP.md)
- ✅ **v1.44 Sync correctness** — Phases 178–181 (4 phases, 17 plans, 45 tasks; archived locally 2026-10-26; `tech_debt` carried forward; PR #122 merge/publication pending) — [archive](milestones/v1.44-ROADMAP.md)
- ✅ **v1.43 ScrypathOps UI refinement** — Phases 173–177 (5 phases, 21 plans; archived 2026-10-25; first shipped in `scrypath` 0.3.16) — [archive](milestones/v1.43-ROADMAP.md)
- ✅ **v1.42 ScrypathOps operator/admin UI** — Phase 172 (1 phase, 8 plans; archived2026-10-04) — [archive](milestones/v1.42-ROADMAP.md)
- ✅ **v1.41 Readiness Gate Follow-Through** — Phases 168–171 (4 phases, 19 plans; archived 2026-10-02; `tech_debt` accepted; original Phase 170 decision remains NOT READY at its cutoff; later separate readiness assessment is READY) — [archive](milestones/v1.41-ROADMAP.md)
- ✅ **v1.40 Readiness Evidence Closure** — Phases 165–167 (archived locally 2026-09-27; no Hex release; assessment remains NOT READY) — [archive](milestones/v1.40-ROADMAP.md)
- ✅ **v1.39 Pre-Operator UI Quality Readiness Ratchet** — Phases 162–164 (archived locally 2026-09-26) — [archive](milestones/v1.39-ROADMAP.md)
- ✅ **v1.38 Packaged Adopter Proof** — Phases 160–161 (shipped 2026-09-25; `scrypath 0.3.13`) — [archive](milestones/v1.38-ROADMAP.md)
- ✅ **v1.37 Code Quality Ratchet** — Phases 148–159 (shipped 2026-08-26) — [archive](milestones/v1.37-ROADMAP.md)
- ✅ **v1.36 Dependency Security Remediation** — Phases 144–147 (shipped 2026-08-25) — [archive](milestones/v1.36-ROADMAP.md)
- ✅ **v1.35 Brand System & Logo Identity** — Phases 137–143 (shipped 2026-06-24) — [archive](milestones/v1.35-ROADMAP.md)
- ✅ **v1.34 Both-Themes Perfection — Dark Signature + AA Gate** — Phases 128–136 (shipped 2026-06-29) — [archive](milestones/v1.34-ROADMAP.md)

## Current Posture

v1.51 Agent diagnosis is archived ([audit](milestones/v1.51-MILESTONE-AUDIT.md), `tech_debt`, no blockers). Its milestone-end review was offered before the audit and the maintainer deferred the look to the post-build check-in; release PR 245 is open and behind `main`, and merging it or publishing Hex needs an explicit yes.

The next milestone is **v1.52 UI quality ratchet** (the former catalog-breadth slot), adopted 2026-12-28 after a grill: deterministic ratchets with a shrink-only baseline, stories authored rather than generated, no LLM critic and no pixel baselines. See [ADR 0003](adr/0003-ui-quality-ratchets-not-generator.md), the [research synthesis](research/ui-automation-ratchet/SYNTHESIS.md) and the [rolling roadmap](reference/ROLLING-ROADMAP.md). Open it with `/gsd-new-milestone`.

`deep-quality` is an advisory red: the known cloak and cloak_ecto cause through optional sigra, the retired sigra 1.20.0 release, and the `mdex` advisories in `scrypath_ops` ([CI ledger](reference/CI-EFFICIENCY.md) finding 36). The other three dependency graphs are clean. The audit stays fail-closed with no exception.

## Next Milestone

**v1.52 UI quality ratchet** — copy owner and domain-language scan; coverage ledger and proof seam; the four missing screen stories in job order; an optional advisory browser sweep. Requirements and phases are written when the milestone opens. The v1.51 research pack holds the shape and the evidence.
