# Feedback patterns — delegated research note (2026-12-28)

Researcher's output, lightly condensed. Sources: `.planning/UI-FEEDBACK.md` (134 distinct IDs), the ten UI result/reference notes, the storybook-catalog research notes, `201-milestone-end-review.md`, `203-delivery.md`, `ui-quality-engine/OWNER-INTENT.md` and `RECOMMENDATIONS.md`, `AGENTS.md`, and the session memories. Counts are the researcher's judgment (±2); the ranking is stable.

## Taxonomy (one primary category per item, of 134)

| # | Category | Count | Examples |
|---|---|---|---|
| A | Domain language, jargon, internal-term leak | 21 | CONTENT-19 (`upsert`, `oban`, `validation` as pills); CONTENT-26 ("Query inputs ready to save" from `capture_preview_ok`); UI-60 (`reason_class_label/1` "only replaces underscores in internal class atoms") |
| B | Model confusion — "the user had to ask what X means" | 20 | CONTENT-42 ("some Oban job failed, then I look at the details and retry that job in Oban?"); CONTENT-06 (what is a playbook?); CONTENT-22 (is Oban the only sync path?); CONTENT-18 (are job numbers primary keys?); UX-10 (what is Sync and drift for?) |
| E | Hierarchy, structure, IA, wrong component | 21 | UI-11 (nested cards, "systemic problem"); UI-22 (Signal/Value tables for single facts); UX-11 (saved searches belong in Search); UX-12 (failed sync should default to all schemas); UI-63 (facts hidden behind "Job details") |
| C | Repetition, verbosity, low-value content | 18 | UI-10 ("Operator workspace" above every title); UI-16 (empty state repeats summary, hero, refresh, five zero badges); CONTENT-25 ("displaying every program branch"); UI-52 (duplicate Refresh) |
| G | Cosmetic / visual / alignment / rendered colour | 15 | UI-25 (time-zone caret spacing, "keeps recurring"); UI-32 (indented opening brace in `pre`); UI-05/UI-07 (brown cast despite cool tokens); UI-48 (Pending has no icon); UI-55 (title/body misaligned) |
| D | Inconsistent shared treatment | 11 | UI-51 (`ops_status` tan vs `ops_verdict` neutral); UI-39 (radio list vs checkbox list); UI-20 (separate timestamp formatter); UI-37 (`Results per schema` vs `Page size` are one field); UI-24 (inline feedback bypasses `OpsToast`) |
| J | Interaction, validation, control behaviour | 8 | UI-38 (no inline validation on blur); UX-05 (why click to load a read-only comparison?); UI-58 (button only scrolls); UI-59 (unnecessary Refresh list); UI-49 (Help fragment target not in view) |
| K | Meta / process / architecture | 7 | AUTO-01 (automated passes, avoid patch-by-patch churn); AUTO-05 ("examples, not a comprehensive audit"); UX-01 ("progress feels like churn"); ARCH-01 (files vs DB) |
| F | Misleading state semantics | 6 | UI-13 ("cannot turn into reassuring zeros"); UI-02 (blank Categories facet); CONTENT-15 (`dominant reason: unknown` at zero); UI-41 (zero-result needs a real empty state) |
| I | Workflow and evidence integrity | 4 | AUTO-03 (wrong worktree / unmerged work); AUTO-04 (Playwright cleanup deleted review captures); AUTO-02 ("mock could report pass") |
| H | Data realism | 3 | DATA-01 ("Success time not observed" from fixtures?); DATA-02 (unrealistic scenarios); DATA-03 (demo data lacks breadth/depth) |

Later storybook-era rows (~34 more: PAUSE-2 12 maintainer rows + 1 audit finding, PAUSE-1 2 rows + 8 agent-found copy defects, 201 review N15/N31/N32, FEEDBACK-SESSION F1–F9) keep the same shape, shifted toward G ("telltale sign of AI slop", "weird black bg back") and A (plural grammar, `:receipt_unavailable` shown as copy, gap before a period).

## Root-cause clusters

- **A:** copy authored at the template branch where the value is already internal: `_ ->` clauses, `String.replace("_", " ")` on atoms (UI-53/60/63), `inspect/1` in user slots, module names passed through. No vocabulary source in force at render time; no lint over rendered text.
- **B:** screen organised by data source, not by the user's question (UX-10's own diagnosis); copy names the object by implementation role (contract, dimension, mode atom, `queue.observed?`). Nothing requires a "what this screen is for" field.
- **C:** every state branch renders something, and defaults add chrome: heading per section, hero per empty state, badge per enum value, refresh per panel. No redundancy budget in code.
- **D:** two implementations of one concept coexist (`ops_status`/`ops_verdict`, `ops_schema_select`/`ops_checkbox_list`, page-local formatters, inline feedback vs `OpsToast`); a bespoke class bypasses the shared one (UI-25).
- **E:** accretion plus convenience: single-object facts land in two-column tables or equal-width grids (UI-22/53/63); cards nest because each concern got a wrapper (UI-11); controls sit where data lives, not where the task runs (UI-36/43, UX-11).
- **F:** a count cannot distinguish "zero because none" from "zero because not checked"; success styling applied to zero; empty reused for unavailable.
- **G:** rendered output diverges from declared tokens (translucent OKLCH; UI-05/07); template-slot whitespace preserved by `pre` (UI-32); per-component spacing replaces the shared class (UI-25).
- **H:** fixtures built for test convenience, not browsing: inline seeding, retries years ahead, no active/failed Meilisearch task scenario.
- **I:** preview mounted a different checkout; uncommitted work not transported; cleanup owned the evidence directory; legacy specs asserted a retired design; a mock judge could pass.
- **J:** validation left to the native submit bubble; controls added to satisfy a branch rather than a task; help links export to long docs.
- **K:** feedback arrives as examples; the cheap response is to fix the example.

## Cheapest catching check per cluster

| Cluster | Cheapest check | Machine? |
|---|---|---|
| A | Rendered-text lint over every variation and capture, from glossary `avoid` lists plus structural patterns (`:atom`, `snake_case`, module names, `inspect(`, `priv/` paths) | Yes |
| B | Required `purpose` + cited `JOB-*` per screen story; one render-asserted orientation line naming the object; every unit-bearing label contains the counted noun | Partly |
| C | Duplicate-text detector; zero-decoration rule; success narration absent in the zero variant | Yes |
| D | Component census + computed-style equivalence across consumers of one semantic state | Yes |
| E | Structural DOM assertions (no nested framed panel, no one-row table, no equal-width grid for one object; row-height ceiling; primary control above the fold at 390px) | Shape yes, judgment no |
| F | One variation per state with absence assertions; unavailable renders a distinct testid and unknown copy, no success tone or zero | Yes |
| G | Computed-style and text-range probes (composited colour; select end-clearance; zero leading whitespace in code blocks; title/body share x; uniform icon presence) | Yes |
| H | Fixture invariants (missing is `null`; id formats; timestamp ordering; explicit clock; no unlabelled years-ahead retries) + state-class coverage grid | Invariants yes |
| I | Preflight binding to served SHA/dirty; captures outside cleanup; a capture from a dirty tree refused; baseline change needs recorded acceptance | Yes |
| J | LiveView/browser behaviour assertions (error on blur and submit, `aria-invalid`, no same-page-jump-only control, new-tab cue) | Yes |
| K | Feedback row → catalog entry/state/viewport/theme; a second decision of the same kind without a promoted rule fails | Partly |

## Meta-patterns (quoted)

- Questions the model: CONTENT-42 "The page doesn't make its model obvious"; CONTENT-06; CONTENT-12; CONTENT-18; CONTENT-22; CONTENT-23; UX-10.
- Names recurrence, wants systemic fix: UI-25 "this keeps recurring and wants deliberate spacing, not a one-off cosmetic patch"; UI-11 "this nesting is a systemic problem"; AUTO-01 "automated UI passes that find unreported problems and avoid patch-by-patch churn"; UX-08 "avoid handling just this numeric example as another one-off cut"; UI-51 "other consumers of the same notice component… rather than replacing a single class".
- Reviews the whole screen: AUTO-05 "examples, not a comprehensive audit"; UI-29 "Review the entire search-controls composition rather than remove a border in isolation"; UI-26; UX-06.
- Refuses premature removal: CONTENT-16 "explicitly does not want premature removal of useful guidance"; UI-30 "avoid treating badge removal as permission to remove truthful state handling"; UI-41/44.
- Zero human UAT: OPERATOR-UI-QUALITY "routine acceptance must not require human UAT"; RECOMMENDATIONS "machines check UI quality continuously, so the maintainer's review time goes on taste."
- Delegates decisions, keeps direction: 2026-10-22 "i leave all of this up to you follow ur recs"; the deferred catalog drew "That's a huge miss" (F2), now a standing AGENTS rule.
- Corrects vocabulary everywhere: `surface`→screen ("why are we calling 'screens' 'surfaces'… let's change that plz"); `jobs`→flows; playbook→saved search; `Time`→"Show times in".
- Flow copy from operator psychology: AGENTS 2026-12-20, each step note says intent, where they look, what they do and observe.
- Blunt, cause-first: PAUSE-2 row 3 "a telltale sign of AI slop"; row 4 "why is this weird black bg back… i dont want that!"; row 5 "i dont want u to leak PII".

## Footguns when automating (from the corpus)

1. A check that can pass without observing the artifact (AUTO-02 "mock could report pass"; delete assumed-pass paths).
2. Unreviewed or auto-updated baseline (T7: macOS `--update-snapshots=all` overwrote 57 Ubuntu baselines and compared against its own renders, "84 passed").
3. Catalog vocabulary drift (surface→screen, jobs→flows) — lint tier names, folder names, function names and copy in one change.
4. Toast vs inline feedback — one mechanism per class of message, asserted by geometry before/during/after (UI-24).
5. Clean-copy test of a stale commit (AGENTS; UI-09 "root edit was stranded outside the preview") — bind receipts to served SHA and dirty flag.
6. Geometry checks pass the defect (S9: a label wrapped 5 lines→1 while width/overflow passed; S21: clipping check measured the wrong geometry).
7. Token math is not rendered colour (PILOT-01/UI-05/07) — use settled, composited colour in a browser.
8. A test whose title overclaims (C37 `failed_sync_live_test.exs:540` says it keeps the row but never renders it; T12 parity test compares no values).
9. Coverage that measures dispositions, not tests (C34: 159 of 252 were waivers).
10. Screenshot count as a design pass (UI-BASELINE-RESULTS "validates completeness/provenance, not taste").
11. Checking the wrong route or state (203-delivery: 42 theme findings from querying the closed compact drawer).
12. A probe red because the harness is wrong (PAUSE-1: a LiveView fragment loaded with no stylesheet) — calibrate on a known-good pair first.
13. Asserting a marker instead of a value (CONTENT-26).
14. Stale assertions encoding retired design (PILOT-08; 201 review's four `ops_reskin_contract` assertions) — replace from a reviewed mapping, never restore retired UI to go green.
15. No negative control (T17: every check needs a named reject and accept case through the same code path as the gate).
16. Counting a retry as green; claiming a pass no tool or human performed.
17. Evidence deleted by test cleanup (AUTO-04) — keep captures outside `test-results/` with a cleanup regression.
18. Controls that cannot change the outcome (UI-58; PAUSE-1's Refresh where the answer is the same).

Bottom line: the defects cluster in A/B/E/C (80 of 134), and those are where render-level text/structure assertions are cheapest. F, G, D and I are the most fully machine-checkable and already partly covered; B and E need a judgment layer, best served by a required `purpose`/`situation` field plus the maintainer's own questions as a non-gating calibration set.
