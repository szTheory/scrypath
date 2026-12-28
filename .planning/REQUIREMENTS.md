# Requirements: Scrypath v1.52 UI quality ratchet

**Defined:** 2026-12-28
**Core Value:** Make search indexing feel native to Ecto and ergonomic for Phoenix teams without hiding the operational realities of keeping search in sync.

Source: the [research synthesis](research/ui-automation-ratchet/SYNTHESIS.md), [ADR 0003](adr/0003-ui-quality-ratchets-not-generator.md) and the 2026-12-28 grill.

## v1 Requirements

### Copy owner and domain language

- [ ] **COPY-01**: A single `ScrypathOps.Copy` owner maps every internal status and domain value to user-facing words and raises on an unmapped value. A golden table written independently of the owner pins the mapping, so changing the owner still goes red.
- [ ] **COPY-02**: Every `_Avoid_` line in `GLOSSARY.md` is scanned over rendered text and `aria-label`, `title`, `placeholder`, `alt` and `value` in every story variation and registered surface. Today's hits are baselined and the list can only shrink.
- [ ] **COPY-03**: `copy_rules.json` keeps only structural rules (forbidden phrases, casing, required text), and a test proves the owner and the rules cover each other: no status word is owned twice or left unowned.
- [ ] **COPY-04**: All in-scope copy defects the scan finds are fixed in this milestone, and the baseline records zero in-scope hits at close. The copy owner starts from the words the product already uses, not a new taxonomy.

### Coverage ledger

- [ ] **COVER-01**: Every screen story declares the closed state set (populated, empty, setup-missing, loading, error, partial, disabled, stale, long-content, mobile) with a variation or a reasoned waiver. A committed JSON ledger lists gaps and waivers, and pinned ceilings can only shrink in the commit that closes an entry.
- [ ] **COVER-02**: Every screen story cites an existing `JOB-*`. Orphan jobs and uncited screens are reported, and a job without a flow carries a deferral with a revisit condition.
- [ ] **COVER-03**: Component exemptions shrink to genuinely internal components. Every user-visible primitive and pattern has a story.
- [ ] **COVER-04**: Loading variations exist only where the LiveView has a real async loading state, with a reasoned exemption elsewhere. Every screen has one phone story showing its densest realistic state.
- [ ] **COVER-05**: A `Frames.phone()` frame renders the phone stories at a phone viewport, and the catalog shows them beside the laptop frame.

### Proof seam

- [ ] **PROOF-01**: One central `ScrypathOps.Catalog.Proof`, keyed by story path and scenario id, supplies the assertions. Screens and flows assert against the scenario's own `expect`; areas assert structure; patterns and primitives are exempt.
- [ ] **PROOF-02**: Every assertion list is evaluated against the static story render and against a mounted LiveView test for the same scenario, and the expected values come from the scenario, never from the story's own builder.
- [ ] **PROOF-03**: `render only` is rejected for screens and flows except from a closed reason list (hook-only, no fixture). The provenance substring check is replaced by the executed assertion.
- [ ] **PROOF-04**: Anti-vacuity: a missing assertion fails, a tautological assertion fails, a non-discriminating assertion fails, and each rule has a planted failure run through the same code path as the gate.

### Screen stories

- [ ] **STORY-01**: Failed sync is proven end to end first: its states, its assertions and the mounted seam, before any other screen is authored.
- [ ] **STORY-02**: Search health stories cover its states and the mounted seam, including partial history and an unreadable source.
- [ ] **STORY-03**: Control room, Sync and index, Search with saved searches, and Help each get screen stories with their required states.
- [ ] **STORY-04**: A one-page `STORY-AUTHORING.md` brief defines naming, states, fixture use, proof requirements and the prohibitions (no invented language, no fixture the story configured itself, no placeholder text), and AGENTS.md links it.

### Catalog thumbnail view

- [ ] **VIEW-01**: A catalog view stacks jobs vertically, one after another. Within a job its flow steps wrap across rows, each step led by its name with a mini thumbnail and a brief description below it. The step names are the structure.
- [ ] **VIEW-02**: Thumbnails are small live renders of the story variations from the same scenarios, so the view is deterministic and needs no screenshot store.

### Browser sweep

- [ ] **SWEEP-01**: A DB-free Playwright sweep over the story manifest checks console and page errors, overflow, axe WCAG 2.2 AA, target sizes, 200% text, computed tokens, focus, navigation ARIA and accessible names. It is advisory first and promotes later on a recorded clean-run count.
- [ ] **SWEEP-02**: Pre-work makes the existing advisory browser lane honest before the sweep joins it: triage the failures that went unnoticed for seven of eight nightlies, fix or delete each with a named replacement, remove the vacuous `harness.spec.ts` assertion, and record the outcome in the CI ledger.

### Standing rules

- [ ] **GATE-01**: Scope is the ScrypathOps catalog and the docs and tests it needs. No demo-storefront, website or README change, and no new runtime dependency.
- [ ] **GATE-02**: Each ratchet ships with a planted failure and a deletion condition. A ratchet that costs more than it catches is shrunk or dropped, with the reason recorded.
- [ ] **GATE-03**: Local mirrors of the required lanes run before pushing, hosted checks are green on the PR head, and green PRs are squash-merged. A release or a visible-UI sign-off still needs the maintainer.
- [ ] **GATE-04**: Offer the maintainer the milestone-end review before audit and archival, and record the feedback.

## Future Requirements

- Catalog breadth beyond the six screens (catalog SCALE work) follows this milestone if the ratchet holds.
- v1.53 announcement readiness remains next after this milestone.

## Out of Scope

| Feature | Reason |
|---------|--------|
| Story generator | Measured and killed in every sibling; the ratchet's gap report is the real auto-fill (ADR 0003) |
| LLM critic or UI score | threadline retired a 14k-line critic after it returned VOID; a non-gating adversarial review replaces it |
| Pixel/screenshot baselines in CI | All four siblings kept them local-only; the sweep checks structure, not pixels |
| Gates on flow prose | Flow notes describe operator psychology; gating them would punish the right writing |
| Static Storybook export per PR | The catalog stays local on its loopback port |
| Fixture format helpers | The shared scenario registry already carries cross-screen consistency; only a no-placeholder lint is taken |

## Traceability

| Requirement | Phase | Status |
|-------------|-------|--------|
| COPY-01 | Phase 205 | Pending |
| COPY-02 | Phase 205 | Pending |
| COPY-03 | Phase 205 | Pending |
| COPY-04 | Phase 205 | Pending |
| COVER-01 | Phase 206 | Pending |
| COVER-02 | Phase 206 | Pending |
| COVER-03 | Phase 206 | Pending |
| COVER-04 | Phase 206 | Pending |
| COVER-05 | Phase 206 | Pending |
| PROOF-01 | Phase 206 | Pending |
| PROOF-02 | Phase 206 | Pending |
| PROOF-03 | Phase 206 | Pending |
| PROOF-04 | Phase 206 | Pending |
| STORY-01 | Phase 206 | Pending |
| STORY-02 | Phase 206 | Pending |
| STORY-03 | Phase 207 | Pending |
| STORY-04 | Phase 206 | Pending |
| VIEW-01 | Phase 207 | Pending |
| VIEW-02 | Phase 207 | Pending |
| SWEEP-01 | Phase 208 | Pending |
| SWEEP-02 | Phase 208 | Pending |
| GATE-01 | Phase 205 | Pending |
| GATE-02 | Phase 205 | Pending |
| GATE-03 | Phase 205 | Pending |
| GATE-04 | Phase 205 | Pending |

GATE-01 to GATE-04 map to Phase 205 for traceability and are standing rules for every phase of the milestone (the pattern v1.51 used for its FLOW rules).

**Coverage:**
- v1 requirements: 25 total
- Mapped to phases: 25
- Unmapped: 0 ✓

---
*Requirements defined: 2026-12-28*
*Last updated: 2026-12-28 after the grill*
