# UI quality is enforced by ratchets, not a generator or a scored critic

The ScrypathOps catalog's completeness and language are enforced by deterministic checks with a baseline that can only shrink. Stories are authored, by an agent or the maintainer, against one shared brief. Nothing generates story modules from the route or component tree, and no model scores the UI.

The checks are a copy owner (status and domain words, raising on an unmapped value) with every glossary avoid line scanned over rendered text and attribute text; a coverage ledger (screens, required states, job citations, component exemptions) with pinned ceilings; a proof seam keyed by scenario id and evaluated against both the static render and a mounted LiveView test; and two cheap structure rules. Each check ships with a planted failure and a deletion condition.

Why not the alternatives: 134 recorded feedback items cluster in four machine-checkable classes (domain language, model confusion, hierarchy, repetition), so enforcement pays. Every sibling project measured the expensive alternatives and deleted them — threadline removed a 14k-line LLM critic after it returned VOID, mailglass stopped a 54-plan verification loop that closed no requirement, and all four kept screenshot baselines out of CI. Fablebook, the closest sibling in intent, has no story generator: it fills its catalog by failing on gaps, duplicates and forbidden words.

Trade-offs accepted: authoring a story costs more than generating one, so the ratchet reports gaps rather than pretending to fill them; the copy owner can become ceremony if it grows beyond the words the product already uses, so it starts from the existing glossary and rules and is dropped or shrunk if it stops earning its cost; baselines need a recorded maintainer acceptance and never auto-update.

Consequences: the v1.52 slot is redefined as this ratchet; each ratchet must state when it should be deleted; and the milestone's acceptance is numeric (all six screens storied with required states, zero uncited screen stories, zero unjustified render-only proofs, zero in-scope copy hits, ceilings at target, the browser sweep green on a recorded run count).
