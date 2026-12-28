---
phase: "203"
slug: shared-adapters-and-ops-parity
status: approved
shadcn_initialized: false
preset: none
created: "2026-12-24"
---

# Phase 203 — UI Design Contract

The approved Search health screen and Control room remain the operator's entry points. This phase changes the evidence behind their existing verdicts and progress line; it adds no screen, design tokens, copy system, or repair action. Sources: `203-CONTEXT.md`, `202-CONTRACT.md`, OPS-01, existing components and brand playbook.

## Design System

| Property | Value |
|---|---|
| Tool | Existing first-party Phoenix components and CSS tokens; no shadcn |
| Preset | Not applicable |
| Component library | `ScrypathOpsWeb.OpsUi` and `ScrypathOpsWeb.Components.SearchHealth` |
| Icon library | Existing Heroicons where already used; do not introduce new icons |
| Font | Hanken Grotesk; Sometype Mono for identities and timestamps, with existing local fallbacks |

## Component Inventory

Enumerated by `rg -o '^  def ops_[a-zA-Z0-9_!?]+' scrypath_ops/lib/scrypath_ops_web/components/ops_ui.ex | sort -u | wc -l` — 53 components — scrypath_ops@0.1.0 — 2026-12-24.

Cross-check: `rg --files scrypath_ops/lib/scrypath_ops_web/components -g '*.ex' | wc -l` finds 7 component module files; module files and public component functions are different units, so their counts are not comparable. Version comes from `scrypath_ops/mix.exs`. The table is non-exhaustive; inspect the existing module before using other functions.

| Component | Location | Use |
|---|---|---|
| `health_verdict`, `health_schema_row`, `screen` | `scrypath_ops/lib/scrypath_ops_web/components/search_health.ex` | Existing verdict, row and screen |
| `ops_condition`, `ops_sync_status` | `scrypath_ops/lib/scrypath_ops_web/components/ops_ui.ex` | Source condition and row status words |
| `ops_slash_bar`, `ops_time` | Same | Progress markers and source-local check times |
| `ops_refresh_control`, `ops_config_empty`, `ops_verdict` | Same | Refresh, setup guidance and fleet verdict |

## Spacing Scale

The scope is the evidence text within the existing row. Use 4px for adjacent labels, 8px for related controls, 16px between row groups and 24px between sections. Reuse the existing responsive card and progress layout. Page and form layout are outside this contract.

## Typography

Apply the existing type roles only to the changed text and its immediate heading.

| Role | Size | Weight | Line height |
|---|---|---|---|
| Source label | 12px | 600 | Existing token |
| Evidence and condition text | 14px | 400 | 1.5 |
| Schema heading | 16px | 600 | 1.3 |

## Visual hierarchy

The per-schema progress line anchors the row. The verdict leads, then the operator reads the affected source and follows the existing recovery link.

## Color

Use existing semantic tokens, never color alone for status. Light: page `#F8F4F2`, panel `#FFFFFF`, ink `#1E1220`, accent Plum `#7B2D6B`; dark: page `#160E19`, panel `#201624`, ink `#F4EDF3`, accent Orchid `#D58BC4`. Use the existing brand composition in place of a 60/30/10 split. The existing brand composition is approximately 60% page, 22% panel, 9% ink, 5% accent and 4% hairline, not a literal 60/30/10 split. Accent is reserved for existing links, focus rings, current navigation, the progress marker and the primary button. Existing failed and retrying semantic colors support status words, not new decorative elements. Preserve tested theme contrast pairs.

## Copywriting Contract

Use sentence case and the existing glossary and copy rules. Do not call the screen a surface.

| Element | Copy or rule |
|---|---|
| Primary action | Existing refresh control, accessible name `Refresh search health`; failed work keeps `Review failed sync work`. |
| Empty setup | Reuse existing `ops_config_empty` no-schemas and missing-backend guidance; direct the operator to configure schemas or backend. |
| Source missing | Existing `Not checked` or `Not observed` condition, with a source-specific explanation such as `Could not read the Oban queue.` or `Could not connect to the search backend.` Do not print raw errors. |
| Empty history without visibility proof | Explain `Meilisearch task history could not be verified.` and direct the operator to check access; it is not a clear result. |
| Relevant cut | State the affected source and category and that the shown count is at least the observed count. Success-only truncation is disclosed separately and does not alone prevent Clear. |
| Unused queue | `Queue not used`; this is distinct from an unread required queue. |
| Failed refresh | Preserve existing `Search health refresh incomplete.` and source-local retained-check timestamp. Never present retained Clear as current; preserve previously observed Failed as historical, labeled evidence. |
| Destructive confirmation | None added. Existing recovery links and their own confirmation flows remain unchanged. |

## Interaction and Evidence Contract

1. One independent observation per schema feeds the shared verdict and both Search health and Control room; do not infer a source result from its sibling. Order row urgency Failed, Retrying, Pending, unverified, Clear. A known problem wins even when the other source is missing, and its gap is also readable in the same row or verdict. Preserve the failed-work recovery link when known failed work exists.
2. Clear requires complete relevant lists and positively verified required visibility. Missing, unread, errored or visibility-unverified required evidence without observed work is unverified, never Clear or a zero count. A queue unused by inline/manual mode is not missing evidence. Missing counts stay unknown; cuts mark known counts as lower bounds. An empty backend history alone is not proof of visibility. Success-only cuts and omitted details are distinct from relevant cuts.
3. Keep the Queue → Meilisearch → Last succeeded progress line, source labels, marker semantics and established row hierarchy. Failed, retrying or pending evidence remains attributed to its source; missing evidence gets a readable condition, not a filled marker suggesting success. Do not imply task success proves document visibility. Continue bounded fleet scanning, stable urgency ordering and existing recovery routes.
4. On a partial refresh show current source observations alongside explicitly dated retained source-local observations where available. Never redatetime retained data or use it to manufacture a current Clear. With no prior source observation say `No successful observation recorded.` Control room keeps its existing partial/retained notice and affected scope; Search health and Control room must agree on current evidence, with retained information clearly distinguished.
5. The interface is read-only apart from the existing refresh and navigation. Preserve keyboard access, focus indication, accessible names, headings and ordered-list semantics. Status, lower bounds and evidence gaps must be understandable without color. At 390px and 1280px in light and dark themes, allow long identifiers and evidence text to wrap or use existing accessible overflow treatment; no clipped status, progress text, controls or recovery links. Preserve the full identity in the accessible text.

## UI Considerations

Applicable state considerations resolved: 8 covered; verification obligations are listed below.

| Category | Element(s) | Status | Resolution / Reason |
|---|---|---|---|
| empty | Schema list and source history | ✅ covered | Existing configuration guidance; ambiguous empty history is unverified per copy contract. |
| loading | Refresh control | ✅ covered | Keep existing disabled/in-flight behavior and accessible name; retain existing observations without representing them as current. |
| error | Source reads and refresh | ✅ covered | Show source-specific fixed explanation, retained timestamp if present and existing refresh path. |
| populated | Verdict and schema rows | ✅ covered | Shared verdict and independent source observations appear in existing hierarchy. |
| partial | Source progress and fleet | ✅ covered | Known problem and sibling gap appear together; unknown is not zero, relevant cuts are lower bounds. |
| overflow | Schema list and progress | ✅ covered | Existing layout reflows at narrow widths; content and actions remain accessible. |
| zero-one-many | Schema list and counts | ✅ covered | Setup state for zero schemas; one or many rows ordered by urgency then module; singular/plural copy follows count. |
| long-text | Identifiers and source explanation | ✅ covered | Wrap or use existing accessible overflow treatment without losing full identity or hiding actions. |

## Automated Verification Obligations

Use deterministic fixtures and a frozen clock, without live services. Compare report outcome and rendered Search health and Control room for the same evidence: backend failure with observed queue work and the reverse; failed/retrying/pending precedence; unavailable sources; empty unverified history; unused queue; relevant and success-only cuts; mixed fleets. Assert source gap text, lower-bound counts, recovery link and ordering, and absence of false Clear. Exercise failed refresh with and without retained observations; timestamps belong to their original source and Failed remains labeled historical. Cover keyboard operation, accessible names, textual status, both themes, 390px and 1280px, long names, no clipping and navigation to the existing recovery flow. Add held-out fixtures not used to implement the mappings, and mutation controls that demonstrate false Clear or hidden gaps fail. Update affected static storybook variations to use the same collector and fictional fixtures; static stories do not prove mounted behavior. Keep existing matched image/copy comparisons and held-out obligations applicable to affected views; subjective rendered critique is nonblocking and does not constitute aesthetic approval. Passing automated checks do not establish design quality.

## Registry Safety

Not applicable: no shadcn or third-party registry blocks are introduced.

## Checker Sign-Off

- [x] Dimension 1 Copywriting: PASS
- [x] Dimension 2 Visuals: PASS
- [x] Dimension 3 Color: PASS
- [x] Dimension 4 Typography: PASS
- [x] Dimension 5 Spacing: PASS
- [x] Dimension 6 Registry Safety: PASS
- [x] Dimension 7 Inventory Provenance: PASS

**Approval:** UI checker passed on 2026-12-24.
