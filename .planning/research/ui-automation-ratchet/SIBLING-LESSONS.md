# Sibling-project lessons — delegated research note (2026-12-28)

Researcher's output, lightly condensed. Projects: `~/projects/mailglass`, `~/projects/threadline`, `~/projects/playstead`, `~/projects/sigra`. All four converged on the same shape: cheap ExUnit contracts over rendered HTML and story source, a single copy owner, and a shrink-only coverage ratchet — and all four killed or refused the expensive parts (LLM critic, screenshot matrices, manifest sweeps) after measuring them.

## Mechanisms worth copying

### mailglass — the deepest library of ExUnit contracts

| Mechanism | Artifact |
|---|---|
| Single owner of every status word; strict functions **raise** on unmapped values | `mailglass_admin/lib/mailglass_admin/copy.ex` |
| 3-layer copy contract: golden table written independently of `Copy`; exact render equality; closed-set source scan both ways | `mailglass_admin/test/mailglass_admin/copy_contract_test.exs` |
| Banned-voice words on script-stripped rendered HTML per surface; canonical strings verbatim | `.../voice_test.exs` |
| Language page is a **projection** of `Copy.language/0`; fails on either-direction disagreement; "every word the screens render appears in the glossary"; pure comparator with named violation tuples and a "detectors have teeth" block | `.../language_page_contract_test.exs`, `reference/demo_app/storybook/language.story.exs` |
| Mutation-proven must-NOT copy prohibitions; 3 layers plus a mutation step | `.../phase182_cause_contract_test.exs`, `phase175_prohibition_contract_test.exs` |
| Storybook contract that **never loads a `.story.exs`** (dep is dev-only): parse with `Code.string_to_quoted/2`, walk the AST, require every story function to reach a closed set of production modules, match `{story_path, variation_id}` pairs both ways, pin floors | `.../storybook_structure_contract_test.exs` |
| Render smoke: every manifest row through its production entry, no story loaded, no server/browser/DB; production testids; exercised-row count pinned | `.../storybook_render_smoke_test.exs` |
| Static WCAG math over resolved token roles: book/admin pairs, slot coverage guard, designed-value guard, brand "never" rules, opacity-modified pairs | `.../contrast_contract_test.exs` |
| Fail-closed token-parity gate (v1.11 root cause: `app.css` never consumed `brandbook/tokens.css`) | `.../token_parity_test.exs` |
| Grep conformance gates: token scale, motion vocabulary, primitive drift; cwd-anchored, fails loud if the lib dir is missing | `mailglass_admin/scripts/check-conformance.sh`, CI job `conformance_gates` |
| Gap register with permanent `GAP-NN` ids, anti-churn citation contract, idempotent re-run, 36-cell baseline with anti-vacuity guard (`prior.run_id != current.run_id`) | `.planning/RATCHET-GAP-REGISTER.md` |
| 18-cell PNG audit matrix, URL-driven state, PNGs gitignored and explicitly **never** promoted to CI | `mailglass_admin/scripts/ui-audit.sh` |
| Gallery matrix as a resize loop over stable cells, not a 324-cell cartesian; per-specimen overflow invariant; one theme owner | `mailglass_admin/e2e/gallery-matrix.spec.js` |
| Axe baseline with fingerprint allow-list and explicit incomplete triage | `mailglass_admin/docs/storybook-axe-approved.json` |

### threadline — catalog discipline and the honest post-mortem

- **Catalog taxonomy as a standing rule**: "User Flows → Screens → Sections → Patterns → Primitives"; "Do not create a parallel catalog registry or use static stories to simulate mounted routing, authorization, database reads, refresh, downloads, focus or mutation behavior."
- **ExUnit story contract over the real scanner**: pins folder order; requires the inventory to cover every authored story exactly by path; asserts catalog routes == scanner-discovered routes; `doc()` must be one paragraph (`refute String.contains?(caption, "\n\n")`); component variations carry no `note`; each component story bound to its production function and variation ids.
- **Journey inventory as the single registry**: `examples/threadline_phoenix/e2e/support/operator-journey-inventory.json` — one entry per route with `routeId`, `jobId`, `job`, `renderer`, `sourceRefs` (each with an asserted locator), `proofRefs` (each with an explicit limitation), `access`, and required/nonvoting rows with reasons. 86 unique story paths across six levels.
- **Language/journey convention**: six-step job reconciliation (start condition, role/authority, desired outcome, evidence/scope, flow, states/proof); "Record feedback by the confusion it reveals" with an Observed / Verified / Inference / Decision split.
- **Design-system prose a reviewer can apply**: "A screen is a folder of vignettes"; two axes (situation × data scenario); "Static previews mark themselves, silently… Controls stay enabled-looking and inert"; "No step the interface can take for you"; "No invented origin".
- **The paid critic**: `.planning/CRITIQUE.md`, `critic-scores/` (154 cells), `critic-verdict-cache/` (626 verdict files); six lenses, `min()` rollup, veto, trust gate; "unstable cells show null, never 0."
- **Review learnings as a durable table**: maintainer signal → decision/rationale → provenance link.

### playstead — the coverage ratchet and planted failures

- **Coverage manifest per mounted route**: `playstead-server/storybook/coverage.exs` + `test/playstead_web/storybook_coverage_test.exs`. Every `live` module is a catalogued row or an `uncatalogued` entry; 12 state classes from shape tags; gaps carry `source: path:line` the checker proves carries code; pinned ratchet constants `@max_gaps 10`, `@max_na_waivers 0`, `@max_uncatalogued 10` that "can only go down: lower the constant in the same commit that closes an entry"; every rule proven with an in-memory mutant.
- **Fidelity source rules as public functions over strings** (so mutants can run them): theme list, no retired CSS markers, `@raw_main_allow_list []`.
- **Five tiers, each answering one question**; 79 story files.
- **Owner feedback inbox with ids and dispositions**: `design-system/WEB.md` FB-001…FB-041, each with symptom, source-checked cause, status.
- **Dev-refresh that checks page bodies** (`--if-running`): "HTTP 200 alone is not proof, because a stale story renders its compile error inside a 200 page."
- **Cross-project ledger with a disposition requirement**: "A lesson that only sits in a document is not adopted; that has been the most common outcome of earlier cross-project notes."

### sigra — the review contract and the auth lesson

- **Milestone-end product review contract**: start the dev Storybook on loopback from the reviewed source, verify assets/seed, open it in the owner's browser, leave the tab, give the URL and cases to inspect; autonomous runs arrange it at the milestone boundary.
- **Catalog accessibility**: the catalog lives at `/storybook` with no session or role; the v1.52 review under `/admin/storybook` "redirected the owner to sign-in when opened in their regular browser."
- **Catalog review rules**: "Describe the product, not the preview"; "Never explain how the preview is built or where its data comes from."
- **Runtime lessons**: keep fixture and authorization inputs independent; "Measure the effective viewport. The catalog sidebar makes a wide parent window's embedded specimen narrow"; record the product defect that faithful rendering exposes.
- **Browser checks for the catalog itself**: theme radio `toBeChecked` + `data-psb-selected-mode`, flow step count/order/anchors, iframe count, absence assertions for chrome that should not exist.
- **Copy sweep**: "Visible catalog copy describes the product and scenario; maintainer context lives in code comments or planning notes," enforced by a prose grep gate.

## What worked (evidence)

- **Gates-first before a token swap.** mailglass v1.11: tightened conformance/motion gates and a fail-closed token-parity test landed before the migration; "the re-baseline literally could not regress silently." Closeout 36/36 cells, 15 improved, zero regressions.
- **Executable defect manifest.** mailglass v1.13: every one of 24 usability defects cites a guard literal (gate name / e2e title / axe ref / persona literal) asserted to physically exist, "so a renamed or deleted guard fails the manifest rather than passing vacuously."
- **Mutation teeth.** mailglass phase 182's mutation step "caught a state the first pass never rendered." playstead: "Every checker gets one planted failure; zero cases is an error."
- **Story contracts without the dev-only dep.** mailglass and playstead prove that parsing story source as text/AST gives a real required-lane contract when `phoenix_storybook` cannot load under `MIX_ENV=test`. Runs in seconds.
- **Shrink-only ratchets with pinned counts.** playstead's constants and mailglass's floors make a zero-run or an omitted cell fail rather than pass.
- **A single copy owner.** The three layers each catch what the others cannot, including a hardcoded literal that renders identically (invisible to a render-only check).
- **Owner feedback as a structured artifact.** playstead FB-001…041 and threadline's Observed/Verified/Inference/Decision split turn one-off taste notes into reusable rules.

## What was abandoned or weakened (the high-value findings)

- **The LLM UI critic — retired.** threadline v1.47 Phase 246 (DEBT-02) deleted the whole loop, "including its deterministic mechanical floor." Scale: about 14.1k lines of code and tests plus about 2.3 MB of fixtures (420 scorecard files). Its last real iteration produced VOID at N=3. Restorable from tag `archive/ui-critic-loop`.
- **The fractal-Storybook quality engine — written, then stopped.** mailglass `.planning/research/storybook-fractal/` and `ui-quality-engine/` designed L1–L5 (static → manifest sweep → screenshots → LLM judge → owner), a 5-width × 2-theme sweep, and a storybook manifest. Phase 184 ran 54 live plans of evidence closure and "closed no requirement." Governing rule now: "A second consecutive plan that changes only verification code or evidence stops the work: bring the owner a plain-language choice. No 'proof of the proof' without a failing user-visible defect."
- **"Do not start with the matrix."** mailglass METHODOLOGY: "Do not start with a coverage manifest or state grid, hash-bound screenshots, a width-by-theme matrix, a second gallery or an LLM scorer."
- **Flow-prose gates — refused.** mailglass 2026-12-21: "Flow writing is guidance, not a build check. No gates on flow prose." Only the word list and inventory are gated.
- **The second inventory — refused.** "Two hand-maintained inventories is the antipattern every source flags."
- **Screenshots out of CI.** mailglass: "Non-deterministic pixels keep this local/ad-hoc only — do NOT promote to CI." threadline: "do not silently promote the old platform-local PNG guard into CI."
- **Root-font scaling as a zoom proxy — rejected.** "Root font-size changes are a separate stress test and may not scale px-authored text at all."

## Transfers to Scrypath: adopt / adapt / skip

Scrypath already has `copy_rules.json` (with a `not_covered` honesty list), `copy_rules.ex`, `catalog_contract_test.exs` (renders every variation in light/dark, render-all, identical-variation, DOM hygiene, copy, coverage/provenance, planted tree), `catalog_checks.ex`, `design_tokens_contract_test.exs` (token *name* drift, not contrast math), and the five-tier catalog. The real gaps:

**Adopt as-is**

1. Story→production-renderer AST contract, with a closed set of production modules and `{story_path, variation_id}` matching (ids repeat across stories).
2. A single `Copy`-style owner with raise-on-missing, plus a golden table written independently.
3. Detector self-tests / mutation teeth for every rule (extend the planted tree).
4. Static contrast math over resolved token roles, with slot coverage and brand "never" rules.
5. Pinned shrink-only counts for `@no_story` and the story inventory.
6. Review-surface separation: product tokens inside the preview; catalog chrome uses catalog classes; source notes never in the visible doc.

**Adapt**

7. Coverage manifest per route/job: add `JOB-*` rows with covered / covered-without-screen / missing, and a `source: path:line` per gap.
8. Language page as a projection with a bidirectional build check (`reference/domain_language`).
9. Prohibition contracts: add the exact-string allow-list and negation guard the copy rows lack.
10. One thin browser probe over the story manifest (no console error, no overflow, theme attribute, one-click theme switch) — not the L2 sweep.
11. Owner feedback inbox with stable id + disposition so a closed row cannot silently reopen.

**Skip**

12. LLM critic / design judge (retired on evidence).
13. Hash-bound screenshot baselines, width×theme cartesian, a second gallery, a manifest-driven sweep.
14. Gates on flow prose.
15. Blanket glossary regex bans and axe-incomplete-as-failure (incomplete is a review-required finding, not a WCAG failure or an invisible pass).

## Contradictions and resolutions

| Contradiction | Resolution |
|---|---|
| mailglass's 2026-10-25 fractal engine vs its 2026-11-25 "do not start with the matrix" | Later owner direction governs; the earlier plan produced Phase 184's 54-plan loop. The cheap ExUnit layer survived. |
| threadline "inventory every route" vs "do not multiply all themes × widths × states" | Equivalence classes plus explicit per-item disposition: covered / scheduled / justified N/A / recorded debt. |
| threadline's careful critic machinery vs the critic being deleted | Machinery sound, signal not worth the cost (VOID at N=3). Deterministic guards retained. |
| threadline "controls stay inert" vs sigra interactive primitive previews | Resolved by tier: primitives may be interactive with fixture reset; screens/flows static and inert. |
| mailglass "tighten-then-re-baseline" vs "verification stays smaller than the product" | Gates-first applies to a foundational token swap, not a licence to add layers. |
| "Owner reviews screens; machine files keep truth" vs "no gates on flow prose" | Gate the machine source (word list, inventory, coverage); leave human-facing prose ungated. |

## Footguns Scrypath is at risk of repeating

1. **Verification machinery outgrowing the product.** mailglass Phase 184; playstead's measured ratio: healthy projects ~2–4× test code to source, stalled ones 7–60×. Guard: a stop rule and a "state when this check gets deleted" rule.
2. **A job name or comment is not protection.** mailglass's "REQUIRED" gate was omitted from `ci_green.needs`; 325 of 510 admin tests were omitted by a nine-file CI allowlist. Scrypath's `catalog_contract_test` comment claims a CONTRIBUTING ledger row — that mapping needs a test.
3. **Stale committed baselines passing as current green.** Fix: anti-vacuity guard (`prior.run_id != current.run_id`).
4. **Vacuous detectors.** mailglass's conformance script once "printed 'clean' while scanning zero files." Zero cases must be an error; counts pinned.
5. **A passing test fossilizing bad hierarchy** (threadline: a browser test demanded border contrast on panels that should have been flattened).
6. **Storybook copy leaking maintainer/implementation context** (sigra's whole sweep; playstead's owner rule: keep fixture/test/demo labels outside the product surface, including previews).
7. **Domain language describing the UI, not the job** (playstead FB inbox: "Showing 0 pending request cards", "a durable import batch", "the worker", raw ISO timestamps; mailglass maps internal to user language: "Tenant … Operators see it as an account").
8. **Storybook theme/canvas footguns**: `color_mode_class` not applied to `:page` stories; sandbox overriding fonts; sidebar narrowing the effective viewport; a nested element re-declaring the theme attribute; a story rendering its compile error inside HTTP 200.
9. **Dev-only dep means story modules cannot load in test** — parse source text/AST.
10. **Connected-only testing hides the defect the owner sees** (sigra: the Clear state passed connected, then reproduced the owner's symptom with the iframe bundle blocked).
11. **First real CI run surfaces deferred browser regressions** (mailglass v1.14: 7 operator-browser-gate regressions after phases deferred browser re-shoots).
12. **Review surface behind auth** (sigra's `/admin/storybook` sent the owner to sign-in). Scrypath's catalog is loopback and session-free — keep it and assert it.
13. **Bare forbidden-word regexes over-ban** ("retr" hit "Retry details"). Extend per-rule scope and allow-lists.
14. **LLM score instability poisoning a rollup** — if any model judgment is ever added, keep it advisory and outside the rollup.

Bottom line: the mechanisms worth copying are cheap and ExUnit-native — a single copy owner with a golden table, AST-based story→production contracts, mutation teeth, pinned shrink-only counts, static contrast math with slot coverage. The mechanisms to refuse are the ones every sibling measured and killed. The largest risk is verification growing faster than the operator UI.
