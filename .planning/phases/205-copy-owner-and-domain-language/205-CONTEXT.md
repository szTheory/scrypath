# Phase 205: Copy Owner and Domain Language — context

Prepared from the 2026-12-28 grill (the discussion already happened; these decisions are locked for the planner). Sources: [research synthesis](../research/ui-automation-ratchet/SYNTHESIS.md), [ADR 0003](../adr/0003-ui-quality-ratchets-not-generator.md), [milestone context](../MILESTONE-CONTEXT.md).

**Goal:** Every word an operator reads in ScrypathOps is a word the product owns, and an internal term cannot leak into a screen or its accessible text without turning the build red.

**Requirements:** COPY-01..04; GATE-01..04 apply throughout.

## Locked decisions

1. **Owner shape.** A pure `ScrypathOps.Copy` module under `scrypath_ops/lib/scrypath_ops/`. It maps an internal value (atom or tuple) to the user-facing word and raises `ArgumentError` with the offending value on anything unmapped. No I/O, no config reads, no process. Strict functions raise; there is no silent fallback.
2. **Owner scope.** Only words the product already uses: the status and screen words already present in `copy_rules.json` and `GLOSSARY.md` (Clear, Pending, Queued, Retrying, Failed, Accepted, Last succeeded, Searchable, Control room, and the screen labels the rules already pin). No new taxonomy and no invented vocabulary. The maintainer's guardrail: if the owner grows into ceremony, shrink it and record why.
3. **Golden table.** A table written independently of the owner (a literal map in the test, not derived from `Copy`) pins every mapping. Changing the owner without the table fails; changing the table without the owner fails.
4. **Authority split.** `copy_rules.json` keeps only structural rules: forbidden phrases, casing, required text per surface. Status words the owner now owns are removed from the rules, and a coverage test proves the two cover each other — no status word owned twice, none left unowned. This is the anti-drift check the corpus and the siblings both demand.
5. **Rendered scan.** Extend the existing rendered-text scan to walk the rendered HTML tokens of every story variation and every registered surface, covering text nodes plus `aria-label`, `title`, `placeholder`, `alt` and `value`, and applying every `_Avoid_` line from `GLOSSARY.md`. Class names, imports and code blocks are not copy and must not be counted. The `copy_rules.json` `not_covered` list shrinks to what genuinely cannot be scanned (JavaScript strings, non-English), each with a reason.
6. **Baseline and ceilings.** A committed JSON baseline lists today's hits with reasons. The check fails on a hit not in the baseline and on a baseline entry that no longer hits (so the list can only shrink), and pinned ceilings can only be lowered in the commit that closes an entry. COPY-04 requires all in-scope copy defects fixed in this phase, so the baseline should be empty at close; if a hit is genuinely out of scope, it carries a reason and a revisit condition.
7. **Strictness.** New hits hard-fail from day one. Waivers are baseline entries with a written reason and a revisit condition, added only by the maintainer.
8. **Glossary pass.** The owner will expose user-facing words not yet in `GLOSSARY.md` (receipt states, retained/partial history, next try). Propose each as a decision list in the phase artifact with a definition and avoid list; do not add them silently. If the maintainer has not answered by execution, the phase proceeds with the existing words and the proposals are carried forward.
9. **Planted failures and deletion condition.** Every new check fails on a planted break through the same code path as the gate (a bad mapping, a hit added to a rendered surface, a stale baseline entry, an unowned status word). The owner and the scan ship with a written deletion condition; if they cost more than they catch, they are shrunk or dropped with the reason recorded (GATE-02).
10. **Lanes.** The checks run in the required `ops-ui` lane; local mirrors run before pushing (GATE-03). No new CI job for this phase.

## Research questions for the planner

- How `copy_rules.ex` evaluates surfaces today, and which functions can be reused for a token walk (avoid a second scanner).
- Where status words are rendered from internal atoms or `String.replace("_", " ")` today; that is the leak surface the owner closes.
- How the catalog render pass exposes HTML (`render_to_string`) and whether attribute text survives it.
- The exact `not_covered` gaps in `copy_rules.json` and which can be closed cheaply.

## Out of scope for this phase

- New product words without maintainer approval.
- The coverage ledger, proof seam, screen stories and browser sweep (Phases 206–208).
- Any change outside `scrypath_ops` and the tests/docs it needs (GATE-01).

## Rulings on the research's open questions (2026-12-28)

1. **Scoped avoid rules, not a global ban.** A literal global regex over every `_Avoid_` line would flag legitimate copy ("queue job 991", "Meilisearch task", "Results per page", "For example", "Document freshness") and reproduce the red tape the maintainer warned about. Use a small reviewed `avoid_rules.json` sidecar with `allowed_in` and `delegated` entries, plus a coverage test proving every `GLOSSARY.md` avoid line is either enforced or explicitly delegated with a reason. A global ban is rejected.
2. **Fix the `·` separator now.** It is a real copy defect in about a dozen rendered places; the bounded cascade into templates, one story fixture and the ExUnit assertions is accepted.
3. **Story-metadata avoid lines are delegated to Phase 206** (STORY-04's authoring brief) rather than scanned here.
4. **The owner owns `Searchable`, `Queued`, `Accepted` and `Last succeeded` through `term/1`.** Required entries in `copy_rules.json` remain presence checks; forbidden entries describe ownership.
5. **Dynamic adopter keys stay out of scope.** `FailedSync.humanize_key/1` and `ResultUi.field_label/1` keep their current behaviour; the product-owned `inspect` leaks are fixed and the dynamic-key follow-up is recorded.
6. **Test-file edits are allowed where a copy change requires them** (E2E specs and fixtures are tests, not storefront product code); GATE-01 forbids product-surface changes outside ScrypathOps, not the tests that prove them.
