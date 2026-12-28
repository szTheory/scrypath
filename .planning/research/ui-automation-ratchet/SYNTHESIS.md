# Automated UI quality ratchet — synthesis (2026-12-28)

Prepared upstream for the maintainer ahead of a grill-with-docs session. This is a research note with recommendations, not a phase plan and not an approved milestone.

Inputs: five delegated research notes in this directory (feedback patterns, sibling-project lessons, fablebook ideas, manual-to-repo gap, story-proof design), the manual at `~/Documents/storybok-automation-process-ui-generic-prompt.txt`, the repo's own feedback corpus, and the maintainer's standing instructions in `AGENTS.md`.

Confidence tags are per conclusion. File references inside the evidence notes are the delegated researchers'; the facts below that I re-checked myself are marked (verified).

---

## 1. The problem, stated plainly

Three things are true at once (verified):

- The storybook has **19 stories across six tiers, and only 2 of the 6 screens have one** (`search_health`, `failed_sync`). Control room, Sync and index, Search (with saved searches) and Help have no screen story at all.
- The maintainer's UI feedback is **not random**. Across 134 recorded items, about 80 fall into four clusters: domain language / internal-term leaks (21), model confusion — "what does this even mean" (20), hierarchy / wrong component (21), and repetition / verbosity (18). A fifth cluster, inconsistent shared treatments (11), is equally machine-checkable.

The second point is the opportunity. If the maintainer keeps finding the same four kinds of defect, those four kinds are machine-checkable, and the review time currently spent on them is the time that should go to taste.

The third fact shapes the design (verified, from the sibling research): every sibling project that tried to automate taste — an LLM critic, screenshot matrices, a second gallery, a giant state sweep — **measured it, found the signal not worth the cost, and deleted it**. What survived in all four is the cheap, deterministic layer: ExUnit contracts over rendered HTML and story source, one owner for copy, shrink-only coverage ratchets, and a planted failure proving every detector can fail.

---

## 2. What the evidence converges on

### 2.1 The feedback clusters and their cheapest catches

From the feedback-patterns note (counts are that researcher's judgment, ±2; the ranking is stable):

| Cluster | Count | Cheapest machine catch |
|---|---|---|
| Domain language / jargon / internal-term leak | 21 | Rendered-text lint driven by a glossary `avoid` list, over every story variation and every captured page, including `aria-label/title/placeholder/alt/value` |
| Model confusion ("what does X mean") | 20 | Required `purpose` + cited `JOB-*` per screen story, plus one render-asserted orientation line that names the object; the rest stays judgment |
| Hierarchy / wrong component | 21 | DOM-shape assertions (no nested panels, no one-row tables, no equal-width grid for a single object); primary control above the fold at 390px |
| Repetition / verbosity | 18 | Duplicate-text detector; zero-metric decoration rule; success narration absent in the zero variant |
| Inconsistent shared treatment | 11 | Component census (no bespoke select/notice/badge markup outside primitives) + computed-style equivalence across consumers |
| Cosmetic / alignment / rendered colour | 15 | Computed-style and text-range probes; settled colour, not token math |
| Interaction / validation | 8 | LiveView tests: error on blur and submit with `aria-invalid`; no control whose only effect is a same-page jump |
| Misleading state semantics | 6 | One variation per state with absence assertions: unavailable ≠ empty ≠ zero; no success tone on an unobserved value |
| Workflow / evidence integrity | 4 | Preflight binding to served SHA + dirty flag; captures outside test cleanup; baselines never auto-accepted |
| Data realism | 3 | Fixture invariants (missing is `null`, not `""`/`0`; deterministic clock) + a no-placeholder lint |
| Meta / process | 7 | Feedback row → catalog entry mapping; a second decision of the same kind without a promoted rule fails |

The four big clusters are exactly where the repo already has scaffolding: a variation-rendering contract test, a copy-rules lint, a story-equals-screen seam, and computed-style specs. The gap is not infrastructure; it is that the checks are not pointed at these questions.

### 2.2 How this maintainer gives feedback (the meta-patterns)

These are the rules the automation must encode, quoted from the corpus in the evidence note:

- **Questions the model, not the pixel.** "some Oban job failed, then I look at the details and retry that job in Oban?" — followed by "The page doesn't make its model obvious." A wording fix that leaves the model unexplained gets rejected.
- **Names the recurrence and demands the systemic fix.** "This keeps recurring and wants deliberate spacing, not a one-off cosmetic patch." "This nesting is a systemic problem." "Avoid handling just this numeric example as another one-off cut."
- **Reviews the whole screen, not the reported example.** "Examples, not a comprehensive audit, and wants a systematic pass." "Review the entire composition rather than remove a border in isolation."
- **Refuses premature removal of useful guidance.** "Explicitly does not want premature removal of useful guidance." "Avoid treating badge removal as permission to remove truthful state handling."
- **Zero human UAT; machines check, humans judge taste.** The storybook is the review surface, and a green catalog is explicitly not acceptance.
- **Delegates decisions, keeps authority on direction.** "Follow ur recs" for implementation choices; a deferred recorded decision drew "That's a huge miss."
- **Corrects vocabulary relentlessly, including the catalog's own.** `surface` → screen; playbook → saved search; flow notes describe psychology, not UI anatomy.

### 2.3 What the siblings proved (and killed)

Adopt — all cheap and ExUnit-native:

1. **A single copy owner with strict raise-on-missing**, plus a golden table written independently of it, so changing the owner still goes red (mailglass).
2. **Story source parsed as AST, not loaded**, requiring each story to reach a closed set of production modules and matching `{story_path, variation_id}` pairs both ways (mailglass, playstead — necessary because the storybook dep is dev-only).
3. **Pinned shrink-only ratchets** with constants a change may only lower in the same commit (playstead: `@max_gaps`, `@max_na_waivers`, `@max_uncatalogued`).
4. **A planted failure for every detector**, run through the same code path as the gate (all four).
5. **Static contrast math over resolved token roles**, with slot-coverage and designed-value guards (mailglass).
6. **Owner feedback as a structured inbox** with stable ids and dispositions (playstead FB-001…041).

Refuse — measured and killed:

- **The LLM UI critic.** threadline deleted ~14.1k lines + 2.3 MB fixtures; its last iteration returned VOID at N=3. mailglass: "Do not start with a matrix… an LLM scorer."
- **Screenshot baselines in CI, width×theme cartesian, a second gallery, a manifest-driven sweep.** All four kept these local-only or removed them.
- **Gates on flow prose.** mailglass owner decision: flow writing is guidance, not a build check. Scrypath's AGENTS rule (flow notes = operator psychology) would be punished by gating them.
- **Blanket glossary regex bans.** A bare `retr` ban hit "Retry details"; exact-string allow-lists and per-rule scopes are the working form.

The largest single risk they name is not a missing check: it is **verification growing faster than the product**. mailglass's 54-plan loop that closed no requirement, and threadline's critic, are the worked examples. Healthy projects ran roughly 2–4× test code to source; stalled ones 7–60×.

### 2.4 Fablebook: the ratchet is the automation

Fablebook is the closest sibling in intent (a Phoenix UI catalog as executable spec) and the key finding is that **it has no story generator**. It fills and cleans the catalog by *failing*: scenario citations must name an existing persona and job; a journey step's declared action must exist as an interactive element with that accessible name; no two scenarios of a section may render identically under an identity-stripped hash; `avoid` words are scanned over rendered text; a state-coverage ratchet requires every screen to declare loading/failure/empty/phone or a reasoned waiver, with today's gaps baselined so the list can only shrink.

That is the answer to "what would it take to auto-fill the UI": a **gap report plus enforcement**, and then agents or the maintainer author the missing stories against a shared brief. The ratchet makes the catalog complete over time; it does not pretend to author taste.

Fablebook's own lessons to carry: every checker ships with a negative control; derive the test list from an independent source (real corrections), not from the rule under test; fixtures deterministic, no wall clock; rendered/HTTP success does not prove layout; `not-run` is never `pass`; baselines are never auto-accepted; internal canon metadata must never leak into the UI as "AI slop"; two hand-maintained inventories always drift.

### 2.5 The story-proof mechanism for this stack

The recommendation from the design note, grounded in what already exists:

- Stories already carry a `provenance/0` that names a test, but the contract only greps the file for the scenario-id string. It is a citation, not a proof.
- Every variation is already rendered once per theme in the contract test's `setup_all`. That pass is free real estate.
- Fixtures already carry an independent oracle: each `ScrypathFixtures.Scenario` declares `expect: %{sync_status:, failed_sync_work:, index_contract_drift:, posture: %{state:, headline:}}`.

Design: **one assertion list per variation, keyed by scenario id, evaluated twice** — against the static story render in the existing pass, and against a mounted `LiveViewTest` for the same scenario. Expected values come from `scenario.expect`, never from the story's own builder. `render only` is rejected for area/screen/flow tiers. Three anti-vacuity checks: no assertion fails; a tautological assertion (expected value computed by the story itself) fails; a non-discriminating assertion (passes on every sibling variation) fails. Playwright stays advisory for hooks, focus and geometry, which the server cannot see.

Cost: milliseconds on the existing render pass, plus a bounded set of mounts in the required `ops-ui` lane. No browser in required CI.

### 2.6 Manual-to-repo gap: the language half is built, the coverage half is not

The full inventory is in `MANUAL-GAP.md`. The headline:

- **Already strong:** the executable glossary/copy-rule system, raw-wire fixtures with closed enums, the frozen clock, deterministic fixtures, the render-every-variation-in-both-themes contract, and story/real-screen seam equality for every story that exists. The note's verdict: "already better than most implementations of the manual."
- **Missing:** only 2 of 6 screens have screen stories; **48 of 53 `OpsUi` components and 4 of 6 routes sit in `@no_story` with a reason, and the list is never required to shrink**; no loading story anywhere; no phone frame; no per-story assertion; no axe on stories; no standing visual baseline.
- **Weaker than their names:** the provenance "Mounted" proof is a substring check (a scenario id in a comment passes) and 11 variations are `render only`; `@no_story` is an unbounded exemption; `ops_a11y_contract_test` is shell markers, not a11y; several CSS regex contracts prove declarations, not rendered output; the screenshot matrix captures without comparing; the fidelity probe is explicitly non-gating; `harness.spec.ts` still contains `expect(1 + 1).toBe(2)`; the full browser lane is advisory and failed 7 of 8 nightlies unnoticed.

The note ranks the gaps: (1) no coverage forcing function for screens, states or jobs; (2) stories cannot fail on their own behaviour and the proof is not executed; (3) the rendered-quality gate is advisory, nightly and partly one-off. That ranking matches the other four notes and drives the design below.

---

## 3. Recommended design: five ratchets and one proof seam

Each is a check with: a baseline that may only shrink, a planted failure proving it can fail, and a deletion condition (when it stops earning its cost).

| # | Ratchet | What it enforces | Where | Baseline |
|---|---|---|---|---|
| R1 | **Coverage** | Every screen story declares the required state set (loading, failure, empty, phone, plus domain states: partial history, unreadable source, retrying) or a reasoned waiver; every gap is baselined | ExUnit over the story manifest | JSON gap list, shrink-only |
| R2 | **Copy** | One `Copy` owner raises on an unmapped status; a glossary `avoid` list scans rendered text and attribute text on every variation; a golden table independent of the owner | `copy_rules.json` extended + new owner module + existing render pass | existing `copy_rules.json` + a hit baseline |
| R3 | **JTBD** | Every screen/flow story cites an existing `JOB-*`; orphan jobs and uncited screens reported; each flow step names an action that exists as an interactive element with that accessible name | Story manifest + rendered DOM | none (hard fail once adopted, warn first) |
| R4 | **Structure** | No nested panels; no duplicate normalized text in one screen; no zero-value metric rendered unless it is an exception; one component per concept (census); shared treatments resolve to the same tokens | DOM assertions + static lint | pinned counts |
| R5 | **Proof** | Every non-primitive variation has assertions keyed to `scenario.expect`; assertions discriminate across sibling variations; `render only` rejected | Existing contract pass + mounted tests | none (hard fail) |

Supporting, not separate ratchets:

- **Data realism:** fixture `Format` helpers so every screen shows the same index/schema/job; a no-placeholder lint ("Lorem", "Illustrative", "TBD"); missing is `null`, never `""`/`0`; deterministic clock.
- **Contrast math** over resolved token roles (mailglass's static contract), because the gap note confirms the current token test proves names resolve, not that rendered pairs meet AA.
- **Feedback inbox:** every maintainer feedback row maps to a catalog entry, state, viewport and theme, with a stable id and disposition.

**Not recommended:** a story generator; an LLM critic; screenshot baselines in CI; gating flow prose; a second inventory.

Two starting defects the ratchets must repair rather than inherit:

- `@no_story` is an exemption list that never has to shrink. R1 converts it to a shrink-only ledger with a count ceiling per milestone (playstead's pinned constants are the model).
- The provenance "Mounted" proof is a substring match, and 11 variations are `render only`. R5 replaces the substring with the shared assertion list and rejects `render only` for area/screen/flow tiers unless a recorded reason exists.

---

## 4. What this automates, and what stays human

| Work | Machine | Human |
|---|---|---|
| Internal words leaking into copy | R2 | — |
| A screen missing its failure/empty/phone state | R1 | — |
| A story that proves nothing | R5 | — |
| Two components doing one concept differently | R4 | — |
| A flow step pointing at a button that no longer exists | R3 | — |
| "What is this screen for?" | Required `purpose` field + cited job (R3) catches the absent case | The sentence itself, and whether the model is the right one |
| Whether a grouping is the right grouping | DOM shape catches the obvious wrong shapes | The design judgment |
| Whether it looks right | Computed style, contrast, geometry | Taste |
| Whether it is the right product | — | Only the maintainer |

The calibration set: the maintainer's own recorded questions (CONTENT-06/12/18/22/23/42, UX-10) are the best test corpus for R3's `purpose` field — if the field would have forced those answers to exist, it is the right field.

---

## 5. Milestone recommendation (for the maintainer to choose after the grill)

The adopted order after v1.51 is "v1.52 catalog breadth" (remaining screens, a second mounted journey). The evidence says that slot should become the **UI quality ratchet**, with breadth as its first beneficiary rather than its goal.

Recommended shape — four phases, cut line after the third:

1. **Copy owner and domain-language ratchet.** Canon from the existing `copy_rules.json`, `GLOSSARY.md` and the feedback corpus; the `Copy` owner with strict mapping; the rendered-text scan extended to every `_Avoid_` line and to attribute text; the golden table; the hit baseline. Fixes the largest cluster (21 items) and is self-cleaning. The gap note estimates 2–3 days for the scan extension plus 1 day for the owner.
2. **Coverage ledger and proof seam.** Shrink-only `@no_story` with a count ceiling; per-screen state declaration (loading/failure/empty/phone plus domain states) with a phone frame; `JOB-*` citation with orphan and uncited reports; the shared assertion list evaluated against both the static render and a mounted test; `render only` rejected for area/screen/flow. Gap-note estimate: 0.5–1 day for the ledger, 2–3 days for the existing stories' assertions, negligible lane time.
3. **Fill the four missing screens in job order** (Control room, Sync and index, Search with saved searches, Help), each with its required states and proof. Gap-note estimate: 1–2 weeks, 1–3 days per screen's missing states. This is the phase that answers "fill out all the UI."
4. **Optional: thin storybook browser sweep.** A DB-free Playwright pass over the story manifest — console/page errors, overflow, axe WCAG 2.2 AA, target sizes, 200% text, computed tokens, focus, nav ARIA, accessible names. Advisory first, promote after a clean record; pixel baselines only after that. Gap-note estimate 2–3 days for the sweep. Structure/contrast ratchets can ride here or wait.

Cut line after phase 3. Phases 1–3 are the maintainer-visible outcome; phase 4 is the rendered-quality backstop the gap note ranks third.

Confidence: 0.8 that this is the right next milestone content (the evidence is strong and convergent across five notes); 0.65 on the four-phase shape (phase 4 may not earn its cost now, and the grill may merge phases 1–2); 0.85 that phases 1–3 produce the maintainer-visible improvement.

What would change it: the v1.51 review feedback pointing at something else; the grill deciding the canon format differently (files vs JSON); the grill preferring the browser sweep earlier because axe on stories is the highest perceived risk; or an adopter report that reorders priorities.

House rules applied: no new dependency (the copy owner and ratchets are plain ExUnit; no YAML parser — extend `copy_rules.json` or use a tiny line parser); cheap consistency check before the long suite; every check gets a deletion condition.

---

## 6. Confirmed gaps (from the inventory)

- No single owner for status/domain words; rules exist, an owner does not.
- No rendered-attribute coverage in the copy scan (the `not_covered` list says so itself).
- No per-story assertion; provenance is a string match, and 11 variations are `render only`.
- No coverage ratchet for states or screens; `@no_story` (48 components, 4 routes) is an unbounded exemption.
- No job citation on screen stories; `JOB-*` ids exist in planning and copy, not as a required field.
- No static contrast math over resolved token pairs; the token test proves names resolve.
- No cross-variation discrimination or tautology check on any assertion.
- No loading story, no phone frame, no axe on stories, no standing visual baseline.
- The full browser lane is advisory and was red for 7 of 8 nightlies without anyone noticing.

Effort estimates from the inventory (medium confidence): 2–3 days to extend the copy scan and 1 day for the owner; 0.5–1 day for the coverage ledger; 2–3 days for assertions on the existing 16 stories; 1–2 weeks for the four missing screen stories; 2–3 days for the thin browser sweep.

---

## 7. Decisions (2026-12-28 grill — settled, maintainer accepted all recommendations)

1. **Operating model:** ratchet plus authored stories; no generator. ADR 0003 records it.
2. **Scope:** ScrypathOps catalog only. No demo-storefront, website or README changes.
3. **Canon:** `GLOSSARY.md` stays the human source; a `ScrypathOps.Copy` owner is the single source for status and domain words and raises on an unmapped value; `copy_rules.json` keeps structural rules only; a coverage test binds the two. No second canon file.
4. **Proof seam:** central `ScrypathOps.Catalog.Proof` keyed by story path and scenario id. Screens and flows assert against the scenario's `expect`; areas assert structure; patterns and primitives are exempt.
5. **Baseline:** committed JSON ledger plus pinned ceilings a change may only lower; any baseline change needs recorded maintainer acceptance.
6. **Milestone:** the v1.52 slot is redefined as this ratchet, starting after v1.51 is archived.
7. **Browser sweep:** optional last phase, advisory first, no pixel baselines, promotion decided later on a clean-run record.
8. **Cleanup depth:** fix all in-scope copy defects now; baseline only coverage and structure gaps.
9. **Coverage unit:** per screen; component exemptions shrink and are pruned to genuinely internal components, with user-visible primitives and patterns storied.
10. **State vocabulary:** the repo's own list minus `keyboard` — populated, empty, setup-missing, loading, error, partial, disabled, stale, long-content, mobile. Loading only where the LiveView really has it, otherwise a reasoned exemption.
11. **Phone:** one phone story per screen showing its densest realistic state; the sweep covers 390px.
12. **Strictness:** hard-fail new violations from day one; waivers are JSON entries with a reason and a revisit condition, added only by the maintainer; job citation warns for the first phase then errors; `render only` only for primitives and closed hook-only/no-fixture reasons.
13. **Sequencing:** prove the seam on Failed sync, then Search health, then the four missing screens.
14. **Authoring brief:** `.planning/reference/STORY-AUTHORING.md`, linked from AGENTS.md and passed in every fan-out.
15. **Feedback inbox:** a new `.planning/UI-FEEDBACK-INBOX.md` with stable ids and catalog mapping; the historical log stays untouched.
16. **Structure scope:** duplicate text and zero-metric decoration now; nested-panel detection, component census and static contrast math deferred.
17. **Glossary pass:** phase 1 proposes missing user-facing terms to the maintainer; agents never settle a product word silently.
18. **Automated critique:** a non-gating adversarial review step (four feedback clusters, four user lenses, findings to the inbox), no score, no rollup, no gate.
19. **Pre-work:** a small PR triages the browser lane that failed 7 of 8 nightlies and removes the vacuous assertion in `harness.spec.ts`.
20. **Done criteria:** all six screens storied with required states; zero uncited screen stories; zero unjustified `render only` on screens and flows; zero in-scope copy hits; ledger ceilings at target; sweep green on a recorded run count.
21. **Catalog thumbnail view (maintainer, 2026-12-28; clarified across three messages):** jobs stack one after another down the page; job sections are never side by side in columns. Within a job, its flow steps are laid out in rows that wrap, and each step carries its step name with a mini thumbnail and a very brief description below it. The step names are the organizing point of the view, not decoration. Thumbnails are small live renders of the story variations (not pixel baselines), so the view stays deterministic and needs no screenshot store.

Maintainer's guardrail (2026-12-28): the Copy owner and coverage ratchet must earn real value; if either turns into red tape or over-engineering, shrink or drop it quickly and record why. The copy owner starts from the words the product already uses, not a new taxonomy.

## 8. Status and next step

- Adopted 2026-12-28. The implementation runs as the redefined v1.52 milestone after v1.51's audit and archive.
- v1.51's milestone-end UI review is deferred at the maintainer's instruction to the post-build check-in; the audit records that the review was deferred, not performed.
