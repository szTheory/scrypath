# Roadmap: Scrypath

## Milestones

- 🚧 **v1.52 UI quality ratchet** — Phases 205–208 (four phases; the four GATE rules are standing rules mapped to Phase 205; adopted 2026-12-28 after the grill, ADR 0003)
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

v1.52 UI quality ratchet is open. Its roadmap was written on 2026-12-28 from the [research synthesis](research/ui-automation-ratchet/SYNTHESIS.md), [ADR 0003](adr/0003-ui-quality-ratchets-not-generator.md) and the 2026-12-28 grill: deterministic ratchets with a shrink-only baseline, stories authored rather than generated, no LLM critic and no pixel baselines. Phase 205 is ready to plan.

v1.51 Agent diagnosis is archived ([audit](milestones/v1.51-MILESTONE-AUDIT.md), `tech_debt`, no blockers). Its milestone-end review was offered before the audit and the maintainer deferred the look to the post-build check-in; release PR 245 is open and behind `main`, and merging it or publishing Hex needs an explicit yes. The v1.51 review feedback, when it comes, is an input to this milestone's copy and coverage work, not a reason to reopen v1.51.

`deep-quality` is an advisory red: the known cloak and cloak_ecto cause through optional sigra, the retired sigra 1.20.0 release, and the `mdex` advisories in `scrypath_ops` ([CI ledger](reference/CI-EFFICIENCY.md) finding 36). The other three dependency graphs are clean. The audit stays fail-closed with no exception.

## v1.52 — UI quality ratchet

**Milestone goal:** Make the ScrypathOps catalog complete and honest with deterministic ratchets, then fill in the missing screens and fix the user-facing language.

The catalog fills and cleans itself by failing on gaps instead of generating stories (ADR 0003). Four phases: the copy owner and domain-language ratchet; the coverage ledger and the proof seam; the four missing screen stories and the catalog thumbnail view; then the advisory browser sweep and the lane pre-work that makes it trustworthy. Phases 205–207 are the maintainer-visible outcome and Phase 208 is the cut line.

Acceptance is numeric: all six screens storied with their required states, zero uncited screen stories, zero unjustified `render only` on screens and flows, zero in-scope copy hits, every ledger ceiling at target, and the sweep green on a recorded run count. A green catalog is not a design sign-off; the maintainer's taste judgment stays separate.

Scope is the ScrypathOps catalog plus the docs and tests it needs. No demo-storefront, website or README change, and no new runtime dependency.

## Phases

- [ ] **Phase 205: Copy Owner and Domain Language** - Every word an operator reads is a word the product owns, and an internal term cannot leak into a screen or its accessible text unnoticed.
- [ ] **Phase 206: Coverage Ledger and Proof Seam** - The catalog says, per screen, which states exist and which are gaps, and every screen story proves its own behaviour instead of citing a test.
- [ ] **Phase 207: Missing Screens and the Thumbnail Sheet** - An operator can review every ScrypathOps screen in the catalog, and read the whole catalog job by job as a thumbnail sheet.
- [ ] **Phase 208: Browser Sweep and Lane Honesty** - The catalog's rendered quality is checked by a browser sweep the maintainer can trust, running in a lane that is honest about what it proves.

## Phase Details

### Standing rules

The four GATE requirements map to Phase 205 for traceability and apply throughout the milestone.

- **Scope (GATE-01).** Scope is the ScrypathOps catalog and the docs and tests it needs. No demo-storefront, website or README change, and no new runtime dependency. Each phase has a five-plan cap; ask before exceeding seven plans in the milestone.
- **Ratchets earn their cost (GATE-02).** Every ratchet ships with a planted failure and a deletion condition. If the copy owner or the coverage ratchet becomes red tape or over-engineering, shrink or drop it and record why. Baselines and ceilings change only with recorded maintainer acceptance.
- **Green-main release train (GATE-03).** Local mirrors of the required lanes run before pushing, hosted checks are green on the PR head, and green PRs are squash-merged. A release or a visible-UI sign-off still needs the maintainer.
- **Milestone-end review (GATE-04).** Offer the maintainer the review on the refreshed storybook before audit and archival, and record the feedback.

### Phase 205: Copy Owner and Domain Language

**Goal**: Every word an operator reads in ScrypathOps is a word the product owns, and an internal term cannot leak into a screen or its accessible text without turning the build red.
**Depends on**: Nothing (first phase)
**Requirements**: COPY-01, COPY-02, COPY-03, COPY-04, GATE-01, GATE-02, GATE-03, GATE-04
**Success Criteria** (what must be TRUE):

1. A status or domain value with no `ScrypathOps.Copy` mapping raises, and a golden table written independently of the owner goes red when the mapping changes.
2. Every `_Avoid_` line in `GLOSSARY.md` is scanned over rendered text and over `aria-label`, `title`, `placeholder`, `alt` and `value` in every story variation and registered surface; today's hits are baselined in a committed list that can only shrink.
3. A test proves the structural rules left in `copy_rules.json` and the Copy owner cover each other: no status word is owned twice or left unowned.
4. All in-scope copy defects the scan finds are fixed, the baseline records zero in-scope hits at close, and the owner's vocabulary comes from the words the product already uses rather than a new taxonomy.
5. Each new check fails on a planted break through the same code path as the gate and carries a recorded deletion condition; the local mirrors of the required lanes pass before the push and the hosted checks are green on the PR head.

**Plans**: TBD
**UI hint**: yes

### Phase 206: Coverage Ledger and Proof Seam

**Goal**: The catalog says, per screen, which states exist and which are gaps, and every screen story proves its own behaviour instead of citing a test.
**Depends on**: Phase 205
**Requirements**: COVER-01, COVER-02, COVER-03, COVER-04, COVER-05, PROOF-01, PROOF-02, PROOF-03, PROOF-04, STORY-01, STORY-02, STORY-04
**Success Criteria** (what must be TRUE):

1. Every screen story declares the closed state set with a variation or a reasoned waiver; a committed JSON ledger lists gaps and waivers, and its pinned ceilings can only shrink in the commit that closes an entry.
2. Every screen story cites an existing `JOB-*`; orphan jobs and uncited screens are reported, a job without a flow carries a deferral with a revisit condition, and component exemptions shrink to genuinely internal components with a story for every user-visible primitive and pattern.
3. Loading variations exist only where the LiveView has a real async loading state, with a reasoned exemption elsewhere; every screen has one phone story showing its densest realistic state, and a `Frames.phone()` frame renders them at a phone viewport beside the laptop frame.
4. One central `ScrypathOps.Catalog.Proof` keyed by story path and scenario id supplies the assertions; every assertion list is evaluated against the static story render and against a mounted LiveView test for the same scenario, expected values come from the scenario rather than the story's builder, and `render only` is rejected for screens and flows except from a closed reason list.
5. Missing, tautological and non-discriminating assertions each fail through the same code path as the gate; Failed sync is proven end to end first and Search health follows with partial history and an unreadable source before any other screen is authored; the one-page `STORY-AUTHORING.md` brief defines naming, states, fixture use, proof requirements and the prohibitions, and AGENTS.md links it.

**Plans**: TBD
**UI hint**: yes

### Phase 207: Missing Screens and the Thumbnail Sheet

**Goal**: An operator can review every ScrypathOps screen in the catalog, and read the whole catalog job by job as a thumbnail sheet.
**Depends on**: Phase 206
**Requirements**: STORY-03, VIEW-01, VIEW-02
**Success Criteria** (what must be TRUE):

1. Control room, Sync and index, Search with saved searches, and Help each get screen stories with their required states, a cited `JOB-*`, and executed proof in both the static and the mounted pass, so all six screens are storied.
2. A catalog view stacks jobs vertically, one after another, never side by side in columns; within a job its flow steps wrap across rows, each step led by its name with a mini thumbnail and a brief description below it.
3. Thumbnails are small live renders of the story variations from the same scenarios, so the view is deterministic and needs no screenshot store.
4. The catalog's numeric conditions hold for the screens: zero uncited screen stories, zero unjustified `render only` on screens and flows, zero in-scope copy hits, and every ledger ceiling at target.

**Plans**: TBD
**UI hint**: yes

### Phase 208: Browser Sweep and Lane Honesty

**Goal**: The catalog's rendered quality is checked by a browser sweep the maintainer can trust, running in a lane that is honest about what it proves.
**Depends on**: Phase 207
**Requirements**: SWEEP-01, SWEEP-02
**Success Criteria** (what must be TRUE):

1. The advisory browser lane is honest before the sweep joins it: each failure that went unnoticed for seven of eight nightlies is triaged and fixed or deleted with a named replacement, the vacuous `harness.spec.ts` assertion is gone, and the outcome is recorded in the CI ledger.
2. A DB-free Playwright sweep over the story manifest checks console and page errors, overflow, axe WCAG 2.2 AA, target sizes, 200% text, computed tokens, focus, navigation ARIA and accessible names.
3. The sweep is advisory first, promotes only on a recorded clean-run count, ships a planted failure and a deletion condition, and adds no pixel or screenshot baseline to CI.
4. The milestone's six numeric conditions are demonstrated in one recorded run, including the sweep green on its recorded count.

**Plans**: TBD
**UI hint**: yes

## Progress

**Execution Order:**
Phases execute in numeric order: 205 → 206 → 207 → 208

| Phase | Plans Complete | Status | Completed |
|-------|----------------|--------|-----------|
| 205. Copy Owner and Domain Language | 0/TBD | Not started | - |
| 206. Coverage Ledger and Proof Seam | 0/TBD | Not started | - |
| 207. Missing Screens and the Thumbnail Sheet | 0/TBD | Not started | - |
| 208. Browser Sweep and Lane Honesty | 0/TBD | Not started | - |
