# Fablebook ideas — delegated research note (2026-12-28)

Researcher's output, lightly condensed. Source: `~/projects/fablebook` (v0.19 in progress). Fablebook is the closest sibling in intent — a Phoenix UI catalog treated as the executable spec of the product — and has already turned most of it into code and tests.

**The single most important finding: Fablebook's "automation" is a ratchet plus citation/coverage enforcement, not a code generator.** It fills and cleans the catalog by *failing* on gaps, duplicates and forbidden words, with baselines that may only shrink. There is no shipped generator: `lib/mix/tasks` has only `compile.fablebook.ex` and `fablebook.bundle.ex`; `gen.screens`/`gen.story` are planned (CORE-13, `FABLEBOOK-SEED.md`) but not built.

## Strongest adoptable ideas

### 1. Canon as one Markdown file per entry, strict frontmatter, status + provenance

Every domain artifact is a file under `design/{brand,product}/` — `kind: term|persona|job|twin|rule|section|journey|voice|tone`, with `id`, `status: confirmed|assumed|proposal`, `owner`, `reviewed: YYYY-MM-DD`. Id equals the filename. The parser is own code (no YAML dep), line-oriented, one-level maps/lists, failing with file/line/key/value/fix.

Files: `lib/fablebook/canon/entry.ex`; `hosts/operator/design/product/jobs/job-dispatcher.md`; `hosts/operator/design/provenance.json` (pins `source{repo,tag,commit}` plus per-file `sha256`).

Adaptation: add `design/` to Scrypath's ops app with `kind: term|persona|job|journey` for the search domain; write one small parser (~150 lines, property-tested) that fails with file/line/fix; reuse the existing `JOB-*` ids rather than inventing a second vocabulary.

### 2. The glossary-to-check pipeline (executable "avoid" words)

A term carries `avoid: [order, package, load]` and `avoid_exceptions`; voice entries carry `Say: … / Not this: "…"` pairs. A test renders every scenario, tokenizes the markup, extracts text nodes plus `aria-label title placeholder alt value`, NFC-normalizes, lowercases, and fails on any avoid word or "Not this" phrase with a word-boundary regex, scoped per section. The test explicitly guards the vacuous case: "a surface that renders zero strings passes vacuously and says so."

Files: `hosts/operator/test/canon_copy_test.exs`; `design/brand/glossary/shipment.md`; `design/brand/voice/voice.md`.

Adaptation: port the scan almost verbatim over Scrypath stories; seed the avoid list from real corrections (job/task/run misuse, connector vs adapter, playbook, surface). Start advisory, then ratchet.

### 3. Two ratchets: state-coverage and avoided-word

From fablebook's reconciled quality manual: "A state-coverage ratchet. Every Screen declares loading, failure, empty and a phone width, or records a reasoned waiver." and "An avoided-word lint. … fail when a file gains one. Baseline today's hits so the list can only shrink."

Files: `.planning/references/STORYBOOK-QUALITY-MANUAL.md`; roadmap Phase 34. This file is a direct reconciliation of the same manual Scrypath was handed (`~/Documents/storybok-automation-process-ui-generic-prompt.txt`) and is the best single reference to read next.

### 4. Scenario citations: persona + job required on Screen/Area, existence-checked

A scenario declares `persona:`, `job:`, `twin:`, `state:`. Shape is checked at compile time; existence at catalog build. A Screen/Area scenario with no persona+job **errors** once the canon has a persona (warns before; waivable per scenario only). Coverage reports orphan personas and uncovered jobs.

Files: `lib/fablebook/catalog.ex` (`"An Area or Screen Scenario must cite a persona and a job"`); `hosts/operator/storybook/dispatch_board.ex` (every `@scenario` carries persona and job); `test/fablebook/catalog_coverage_test.exs`.

Adaptation: every Scrypath Screen/Flow story must cite a `JOB-*` that exists; report orphan jobs and uncited screens; warn-then-error with a written-reason waiver.

### 5. Journey steps with a dead-end check

A journey is a linear list of steps, each `scenario + action + outcome`; a terminal step has no action. A test renders the step's scenario and asserts the declared `action` is an interactive element (`button, a, [role="button"]`) whose accessible name equals the declared action. A second test proves the check "cannot pass vacuously."

Files: `hosts/operator/test/journey_action_test.exs`; `design/product/journeys/dispatcher-recovery.md`.

Adaptation: model Scrypath's flows as journey files; run the dead-end test over the rendered story. It keeps the step's *action* honest without contradicting AGENTS.md's rule that flow notes describe intent, not UI anatomy.

### 6. Closed state-class set + coverage matrix

A fixed list (`happy empty one many boundary loading error denied stale long intl huge`, plus domain extras). Each story declares which classes apply; coverage is a scenario, a reasoned waiver, or a gap, reported per section.

Files: `lib/fablebook/story.ex` (`@state_classes`); `lib/fablebook/catalog.ex` (`coverage/2`, `gaps`); GLOSSARY: "Each story set against each state class, showing for every pair a scenario, a waiver or a gap."

Adaptation: pick Scrypath's own closed set (`happy empty one many loading error denied stale long intl` plus `sync-failed reindexing partial-index unreadable`); generate the matrix in CI; feed it into the ratchet baseline.

### 7. Realistic fixtures with format helpers, and a no-placeholder rule

Fixtures are DB-free and shared by scenarios/tests/seeds. A `Records` module formats raw values the way the fictional org writes them (`display_window` → "Today, 14:00 to 16:00 CET"; `display_weight(1280)` → "1,280 kg"), deterministically. Owner direction forbids placeholder scaffolding and demands cross-screen consistency.

File: `hosts/operator/lib/operator_host/records.ex`; `.planning/intent/sources/2026-12-23-10-realistic-demo-data-and-status-semantics.md`.

Owner quotes: "only ever use realistic looking data shapes data consistenc examples consistent amount/volume of sample data populated realistic distiribution etc etc and carry the scenarios through consistnetly"; "No purpose-written placeholder text in any rendered screen ('Illustrative actions', …)".

Adaptation: a fixture `Format` module (counts, durations, timestamps, document ids, index names) so every screen shows the same index/schema/job; a lint rejecting "Lorem", "Illustrative", "TBD".

### 8. Pairwise render-hash distinctness

Render all scenarios of a section, strip identity attributes, sha256 the markup, assert no two are identical. This is how "equivalence classes, not permutations" is enforced.

Files: `hosts/operator/test/dispatch_board_test.exs`; `driver_app_test.exs`.

Adaptation: same test over Scrypath stories; a duplicate state is a real finding.

## How fablebook models the four things asked about

- **Realistic data.** A `Twin` is "A realistic, fictional organization the UI serves… Its data fills scenarios so the design is tested against real-world variety." Fixtures are "Adopter-owned example data, built without a database, and shared by scenarios, tests and demo seeds." It is a fixture+scenario system, not a seed/DB system.
- **Personas/jobs.** Persona files carry `who`, `job:`, `section:`. Job files carry `flows:` — an ordered list of scenario/journey links, some `status: not-started` — so a job *is* the index of the screens that serve it. Jobs are "When…, I want…, so I can…".
- **Domain vocabulary.** One glossary file per term with `avoid`/`avoid_exceptions` and a prose definition; a voice file with `Say:`/`Not this:` pairs; "retired wording" is a term field, planned as a lint.
- **Intent.** Two layers: (a) `.planning/intent/` — add-only verbatim owner quotes with `INT-YYYYMMDD-NN` ids and precedence "Verbatim intent > ADR > REQUIREMENTS > PROJECT"; (b) a **Situation** per scenario — "The real-world circumstance a scenario depicts, stated in one line" — plus `status: confirmed|assumed|proposal` on every canon entry.
- **Storybook equivalent.** Fablebook *is* the storybook: Book = catalog, Story = one component, Scenario = one fixed state, Rendition = scenario × globals × viewport, Journey = a job end-to-end, Coverage = stories × state classes. The tier ladder answers one question each: "is this control right, do these controls do their small job, does this part hold up with real data, can this persona finish the job."

## What should NOT transfer

- The library-as-product machinery (Books/Canvas/iframe through host pipeline, signed canvas topic, zero-process packaging, prod compile guard, `mix fablebook.*`). Scrypath uses phoenix_storybook; do not rebuild fablebook.
- Multi-Book / multi-twin showcase (five fictional adopters). Scrypath needs one realistic fictional search-operations org.
- Brand/product canon layering, themes, directions, white-label guardrails, DTCG resolver, brand-tool interop — overkill unless the ops UI is re-skinned.
- The freight-logistics domain content — copy the shape, not the words.
- Fablebook's state extras `failed bulk_selected bulk_done` (console-specific).
- The GSD process scaffolding (handoffs, planning health, delivery receipts).

## Recorded lessons and footguns

- **Every new checker ships with an in-memory negative control**; "a verdict line names every not-run step."
- **Derive tests from an independent list, not from the rule under test** (v0.12: property tests only generated the shapes the rules were written for).
- **Fixtures must be deterministic** (v0.12: a random compile-time fixture draw made one lane fail only sometimes).
- **Wall-clock assertions flake; use deterministic proxies** (v0.14).
- **Rendered/HTTP success does not prove layout** (v0.11); a visual gap stays "unobserved evidence, not a pass."
- **Prove the fixture's real state before trusting a criterion** (v0.17).
- **`not-run` is never `pass`; baselines are never auto-accepted** ("A screenshot… a person has accepted as correct. It is never accepted automatically.").
- **Internal canon metadata leaks into the UI as "AI slop"** (owner: "'citing scenarios' that reads like ai slop"; `assumed`/`proposal` chips "just looks spammy"). State provenance once per section, never per row.
- **Placeholder scaffolding is banned.**
- **Naming smell test:** "a sidebar label long enough to truncate is a naming smell; shorten it."
- **Two hand-maintained inventories always drift** — the glossary must be the single source.

## Ranked shortlist for Scrypath

1. Avoided-word ratchet over rendered text + attribute text, baselined to shrink. (High)
2. State-coverage ratchet: every screen declares the required states or a reasoned waiver, gaps baselined. (Medium — doctrine proven, fablebook's own ratchet not yet shipped; Scrypath can build it now.)
3. Canon-as-Markdown single source (terms/personas/jobs/journeys with status+reviewed, rendered into a Docs area). Prerequisite for 1, 2, 4.
4. Citation enforcement (screen/area story must cite an existing `JOB-*`; orphan and uncited reports).
5. Journey dead-end + copy-drift check.
6. Pairwise render-hash distinctness.
7. Realistic fixtures + no-placeholder lint + format helpers.
8. Verification doctrine (negative control per rule; `not-run` ≠ pass; baselines human-accepted only).

Deliberately lower: a story generator (fablebook has none; the ratchet's gap report is the real "auto-fill"), and the multi-twin/brand-canon apparatus.

One-line takeaway: copy fablebook's *checks and ratchets*, not its library. The loop it codifies: "user's job → shared words → screen states → stories with assertions → bugs found → fix with the story as proof → a rule in CI so that kind of mistake cannot return."
