# Phase 205: Copy Owner and Domain Language - Research

**Researched:** 2026-12-28
**Domain:** ScrypathOps rendered-copy enforcement (Elixir/Phoenix LiveView, ExUnit, Phoenix Storybook)
**Confidence:** HIGH on code facts; MEDIUM on the avoid-rule scoping design

<user_constraints>
## User Constraints (from CONTEXT.md)

### Locked Decisions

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

### Claude's Discretion

None recorded. CONTEXT.md delegates implementation choices to the planner and researcher within the locked decisions above.

### Deferred Ideas (OUT OF SCOPE)

- New product words without maintainer approval.
- The coverage ledger, proof seam, screen stories and browser sweep (Phases 206–208).
- Any change outside `scrypath_ops` and the tests/docs it needs (GATE-01).
</user_constraints>

<phase_requirements>
## Phase Requirements

| ID | Description | Research Support |
|----|-------------|------------------|
| COPY-01 | A single `ScrypathOps.Copy` owner maps every internal status/domain value to user-facing words and raises on an unmapped value; an independent golden table pins the mapping. | The duplicated private tables are enumerated with file:line (OpsUi, Posture, SearchHealth, RecoveryView, Document, SyncDriftLive, reskin test). The golden-table pattern and strict-raise shape are specified. |
| COPY-02 | Every `_Avoid_` line is scanned over rendered text and `aria-label`/`title`/`placeholder`/`alt`/`value` in every story variation and registered surface; today's hits are baselined shrink-only. | The existing matcher (`evaluate_surface/3`) and both render passes are identified; the `LazyHTML.to_tree/1` token walk, attribute allowlist, exclusions and anti-vacuity guard are specified. The contextual-word problem and sidecar/delegation model are documented. |
| COPY-03 | `copy_rules.json` keeps only structural rules; a test proves the owner and the rules cover each other with no word owned twice or unowned. | The exact rows to remove vs keep, the surface-registry breakage, the exempt-path interaction, and the forbidden-entry-only ownership check are documented. |
| COPY-04 | All in-scope copy defects are fixed; the baseline records zero in-scope hits at close; the owner starts from existing words. | The concrete defect list is verified: `·` separator in ~12 places, "synced" in Help, module-name `inspect(@mod)` leaks, `inspect(reason)` flashes, `inspect(document_id)`, `inspect` in result values, and "page" copy in the command palette. |
| GATE-01 | Scope is ScrypathOps plus the tests/docs it needs; no demo-storefront/website/README change; no new runtime dependency. | No package install is needed; `LazyHTML`, `Jason` and `PhoenixStorybook` are already present. The only cross-tree edits are test assertions if the `·` change reaches e2e. |
| GATE-02 | Each ratchet ships with a planted failure and a deletion condition. | The existing planted-failure style (pure helpers, control-then-plant, concatenated strings) is cited; deletion conditions for the owner and the scan are specified. |
| GATE-03 | Local mirrors run before pushing; hosted checks are green on the PR head; green PRs squash-merge. | The canonical local mirror is `mix verify.ops_ui`; the focused file commands and the `ops-ui` CI job are cited. No new job. |
| GATE-04 | Offer the milestone-end review before audit/archival and record the feedback. | Process requirement; not automated. |
</phase_requirements>

## Project Constraints (from AGENTS.md)

No `CLAUDE.md` exists at the repo root or under `.claude/`; `AGENTS.md` carries the standing maintainer instructions. The planner must honor these while planning and executing:

- Speak plainly; end with outcome, what is blocked and the next action. No emojis.
- Zero human UAT: verification must be executable tests or exact-SHA hosted evidence.
- Value over procedure: a gate that stops earning its cost is shrunk or dropped with the reason recorded; never weaken what a check proves.
- Pre-push confidence: run each required lane's local mirror on the exact commit before pushing; record what could not be run and why.
- No new git worktrees; work in the main checkout on the phase branch.
- No maintainer account name or absolute home paths in committed files, commits or PR text.
- Keep dependency trees small and flat; prefer a copy-paste over a new dependency.
- Run cheap consistency checks before the long suite; look for CI speed/cost wins on every run.
- Docker: task-scoped names/labels; clean up owned containers, images, networks and build cache.

## Summary

The repo already has almost every mechanism this phase needs. `scrypath_ops/test/support/copy_rules.ex` is a pure matcher with `evaluate_surface/3`, `check_surface/4`, `scan_source/3` and `normalise/1`; `copy_rules_contract_test.exs` renders 31 registered surfaces and runs planted failures through the same helpers; `catalog_contract_test.exs` already renders every story variation once in `setup_all` and runs the global copy rows over the story markup. The phase should extend these, not build a second scanner or a second render pass.

The missing piece is one canon. Status and domain words are duplicated across at least seven private tables: `OpsUi.sync_status_shape/1`, `Posture.row_status/1`, `SearchHealth.queue_detail/1` and `source_name/1`, `RecoveryView.label/1`, `RecoveryView.Document.title/1`, `SyncDriftLive.sync_mode_label/1`, plus the reskin test's own `@status_words`/`@condition_words` map. `ScrypathOps.Copy` should absorb those closed sets and raise on anything unmapped. Dynamic adopter data (`FailedSync.humanize_key/1`, `ResultUi.field_label/1`) is not a closed set and must not go through a raising function.

The rendered scan is the hard part, not because HTML is hard but because the glossary's `_Avoid_` lines mix global phrases ("Last success", "Retry sent", "All good") with contextual bare words ("job", "task", "page", "section", "accepted", "queued", "Pending", "Searchable") whose legitimate use is everywhere. A naive global ban flags "queue job 991", "Meilisearch task", "Results per page", "For example" and "Document freshness". The recommendation is a small committed `avoid_rules.json` sidecar, one rule per `_Avoid_` entry with its qualifier as `allowed_in` or a `delegated` reason, plus a coverage test that proves every glossary line has a rule or a recorded delegation. That is the anti-drift check the milestone asks for and the only way to satisfy "every line" without red tape.

**Primary recommendation:** Build `ScrypathOps.Copy` for the closed status/domain sets, extend `CopyRules` with a `LazyHTML` block-scoped token walk over text plus `aria-label`/`title`/`placeholder`/`alt`/accessible `value`, drive it from a reviewed avoid-rule sidecar, baseline today's real hits (the `·` separator, "synced", module-name `inspect` leaks, `inspect(reason)` flashes), and take the baseline to zero. Prove every gate with a planted failure in the existing `ops-ui` lane. No new CI job, no new runtime dependency.

## Architectural Responsibility Map

| Capability | Primary Tier | Secondary Tier | Rationale |
|------------|-------------|----------------|-----------|
| Canonical status/domain word mapping | Library (`ScrypathOps.Copy`) | — | Pure, no I/O, strict; the single source the data layer and components call. |
| Status derivation | Library (`Posture`, `RecoveryView`, `RecoveryView.Document`) | — | Data layer returns atoms, not words; the view maps through `Copy`. |
| Word rendering | Web components / LiveViews | — | `OpsUi`, `SearchHealth`, `Recovery`, `SyncDriftLive`, `Nav`, `Layouts` call `Copy`. |
| Rendered-token extraction | Test support (`CopyRules`) | — | One tokenizer used by both the surface scan and the story scan. |
| Avoid-rule derivation | Test support + `ScrypathOps.Catalog.Glossary` | `GLOSSARY.md` | Parse the glossary once; keep the machine form in a reviewed sidecar. |
| Story variation render | Test (`catalog_contract_test` `setup_all`) | Phoenix Storybook iframe route | Reuse the existing single pass; do not add a second renderer. |
| Registered surface render | Test (`CopySurfaces`) | LiveViewTest / `SyncDriftLive.render/1` | Existing fixture states; includes unreachable states. |
| Hit baseline | Committed JSON (`copy_hit_baseline.json`) | — | Shrink-only ledger; empty at close. |
| Enforcement | ExUnit in the required `ops-ui` lane | GitHub Actions | `mix verify.ops_ui`; no new job. |

## Standard Stack

### Core

| Library | Version | Purpose | Why Standard |
|---------|---------|---------|--------------|
| Elixir | support floor 1.17, target 1.19 | Language | Repo support contract; CI uses 1.19.0/OTP 28.1. |
| OTP | 26 floor, 28 target | Runtime | Repo support contract. |
| ExUnit | stdlib | Tests | Every contract in this repo is ExUnit; no new framework. |
| Phoenix.LiveViewTest | 1.1.34 | Renders stories and surfaces | Already the render path in both contract tests. |
| LazyHTML | 0.1.14 (`only: :test`) | HTML tree/token extraction | Already a test dep; `to_tree/1`, `text/1`, `attribute/2` are the verified API. |
| Jason | already present | JSON baseline/sidecar decode | `CopyRules.load!/0` already uses it. |
| PhoenixStorybook | 1.5.0 (`only: [:dev, :test]`) | Story manifest and iframe render | Existing catalog. |
| PostgreSQL | 16 | Ecto sandbox for ops tests | `ops-ui` job service; local 5432 or compose 5434. |

### Supporting

| Library | Version | Purpose | When to Use |
|---------|---------|---------|-------------|
| `ScrypathOps.Catalog.Glossary` | in-repo (`catalog/lib`, compiled in test) | Parses `GLOSSARY.md` entries and `_Avoid_:` text | Reuse for the avoid-rule coverage test; do not write a second glossary parser. |
| `ScrypathOps.Test.CopyRules` | in-repo | Matching, surface checks, source scans | Extend with `avoid_rules/1`, `tokens/2`, `baseline` helpers. |
| `ScrypathOps.Test.CopySurfaces` | in-repo | 31 registered surface renders + anchors | Reuse for the surface half of COPY-02. |
| `ScrypathOps.Catalog.RenderAll` | in-repo | `{path, variation_id}` targets and iframe URLs | Reuse in the catalog contract's existing render pass. |

### Alternatives Considered

| Instead of | Could Use | Tradeoff |
|------------|-----------|----------|
| `LazyHTML.to_tree/1` | Regex over raw HTML | A regex cannot distinguish text from class names, ids, `data-*`, script payloads or code blocks. This is the documented false-positive source. |
| Existing `CopyRules` matcher | A new scanner module | Duplicates `normalise/1`, `compile/1`, `forbidden_hits/3`, `allowed_in` and the planted-failure calibration. |
| Reviewed `avoid_rules.json` sidecar | Mechanical split of every `_Avoid_` line into a global regex | Flags "queue job", "Meilisearch task", "Results per page", "For example", "Document freshness" and every `accepted` on the index-swap screen. |
| Existing `catalog_contract_test` render pass | A new render harness | The pass already renders every variation once; a second pass doubles the lane time for no coverage gain. |

**Installation:** none. This phase adds no package. `LazyHTML`, `Jason` and `PhoenixStorybook` are already declared in `scrypath_ops/mix.exs:61-66`.

**Version verification:** `scrypath_ops/mix.lock` pins `lazy_html 0.1.14`, `phoenix_live_view 1.1.34`, `phoenix_storybook 1.5.0`; `mix.exs:43-45` compiles `catalog/lib` in test, so `ScrypathOps.Catalog.Glossary` is available to the test suite. `[VERIFIED: scrypath_ops/mix.lock:28,46,48; scrypath_ops/mix.exs:43-45]`

## Package Legitimacy Audit

No external package is installed in this phase. The package-legitimacy gate is not applicable. `[VERIFIED: scrypath_ops/mix.exs:50-70]` shows no dependency change is needed; GATE-01 forbids a new runtime dependency.

## Architecture Patterns

### System Architecture Diagram

```
GLOSSARY.md ──parse──> Catalog.Glossary ──> avoid_rules.json (reviewed sidecar)
copy_rules.json (structural) ──> CopyRules.validate/2 ──> coverage test <──> ScrypathOps.Copy
                                                              │
Story modules ──PhoenixStorybook──> iframe route ──live/2──> HTML ──┐
CopySurfaces ──LiveViewTest / render/1──> HTML ──────────────────────┤
                                                                    ▼
                                                       CopyRules.tokens/2
                                      (text nodes + aria-label/title/placeholder/alt/value,
                                       skipping script/style/code/pre/template/comments)
                                                                    │
                                                                    ▼
                                              avoid rules + internal-term rules
                                                                    │
                                                                    ▼
                                              hits ──compare──> copy_hit_baseline.json
                                                                    │
                                              new hit / stale entry / ceiling ──> RED
```

The owner and the glossary coverage form a second, independent loop:

```
ScrypathOps.Copy.mappings/0 ──> golden table (literal in copy_test.exs)
        │                              │
        └── status terms ──> CopyRules.status_terms(root) ──> GLOSSARY.md Status wording
```

### Recommended Project Structure

```
scrypath_ops/
├── lib/scrypath_ops/copy.ex                       # new: pure owner, strict raise
├── test/scrypath_ops/copy_test.exs                # new: golden table + coverage + planted mismatch
├── test/support/copy_rules.ex                     # extend: avoid rules, token walk, baseline helpers
├── test/support/copy_rules.json                   # structural rules; not_covered shrinks
├── test/support/avoid_rules.json                  # new: reviewed machine form of every _Avoid_ line
├── test/support/copy_hit_baseline.json            # new: shrink-only baseline (empty at close)
├── test/support/copy_surfaces.ex                  # existing surface registry (unchanged shape)
├── test/scrypath_ops_web/copy_rules_contract_test.exs   # extend: surface scan + baseline + plants
└── test/scrypath_ops_web/catalog_contract_test.exs      # extend: variation scan + baseline + plants
```

### Pattern 1: Extend the existing matcher, do not add a second one

`CopyRules.evaluate_surface/3` already normalises whitespace, applies `allowed_in` ranges and de-duplicates nested hits:

```elixir
# Source: scrypath_ops/test/support/copy_rules.ex:436-451 (verified)
def evaluate_surface(row, surface_id, html) when is_binary(html) do
  html = normalise(html)

  missing =
    for entry <- row["required"], not entry_hits?(entry, html) do
      %{kind: :required_missing, row: row["id"], surface: surface_id, text: entry["text"]}
    end

  present =
    for hit <- forbidden_hits(compile_all!(row["forbidden"]), row["allowed_in"], html) do
      %{kind: :forbidden, row: row["id"], surface: surface_id, text: hit.text}
    end

  missing ++ present
end
```

Reuse `compile/1`, `forbidden_hits/3`, `normalise/1` and `evaluate_surface/3` per token. Add a tokenizer, not a matcher.

### Pattern 2: Token walk over the `LazyHTML` tree

`LazyHTML.to_tree/1` returns `{"tag", [{"attr", "value"}], [children]}`; `CatalogChecks.dom_problems/2` already walks this shape:

```elixir
# Source: scrypath_ops/test/support/catalog_checks.ex:97-108 (verified)
def dom_problems(html, tier) do
  root =
    html |> LazyHTML.from_document() |> LazyHTML.query("[data-phx-main]") |> LazyHTML.to_tree()

  elements = elements(root)
  ...
```

The token walk should:

1. Prefer `[data-phx-main]` when present (iframe story render); otherwise use the whole document/fragment (registered surface render from `SyncDriftLive.render/1`, which has no `data-phx-main`).
2. Skip subtrees tagged `script`, `style`, `code`, `pre`, `template` and comment nodes.
3. Emit one normalised text token per block-level element (`p`, `li`, `dt`, `dd`, `h1`–`h6`, `td`, `th`, `button`, `a`, `label`, `summary`, `option`, `span` with text), including inline descendants so a phrase split across `<span>` is still found; do not emit nested blocks twice.
4. Emit attribute tokens for `aria-label`, `title`, `placeholder`, `alt`, and `value` only on `input[type=submit|button|reset]` and `button[value]`.
5. Fail on zero tokens (anti-vacuity). A surface that renders but yields no token must be RED, not a pass.

### Pattern 3: Golden table independent of the owner

The owner exposes `mappings/0` (test introspection) and strict functions (`status/1`, `condition/1`, `recovery/1`, `document/1`, `sync_mode/1`, `source/1`, `screen/1`, `term/1`). The golden table is a literal map in `copy_test.exs`, never derived from `Copy`:

```elixir
# Illustrative; values are quoted from the current private tables below.
@golden %{
  status: %{clear: "Clear", pending: "Pending", retrying: "Retrying", failed: "Failed"},
  condition: %{not_observed: "Not observed", not_checked: "Not checked",
               queue_not_used: "Queue not used", unavailable: "Unavailable"},
  recovery: %{not_checked: "Not checked", accepted: "Retry queued", ...},
  document: %{...},
  sync_mode: %{oban: "Oban background sync", inline: "Inline sync", manual: "Manual sync"},
  source: %{backend: "Meilisearch", queue: "Queue"},
  screen: %{control_room: "Control room", search_health: "Search health", ...},
  term: %{searchable: "Searchable", pending: "Pending", queued: "Queued",
          retry_queued: "Retry queued", accepted: "Accepted",
          last_succeeded: "Last succeeded", clear: "Clear"}
}
```

Three tests: every golden input maps to its golden word; the owner's key set equals the golden key set per namespace; an unmapped value raises `ArgumentError` naming the value.

### Pattern 4: Section-scoped avoid rules with a coverage test

`GLOSSARY.md` `_Avoid_:` lines mix global phrases and contextual words. `Catalog.Glossary.take_avoid/1` already extracts the line:

```elixir
# Source: scrypath_ops/catalog/lib/scrypath_ops/catalog/glossary.ex:79-84 (verified)
defp take_avoid(lines) do
  case Enum.find(lines, &String.starts_with?(&1, "_Avoid_: ")) do
    nil -> {nil, lines}
    line -> {line |> String.replace_prefix("_Avoid_: ", "") |> String.trim(), lines -- [line]}
  end
end
```

Split entries on commas **outside parentheses** (the line `job (for flow; JOB-* names the persona's job, not the story level)` contains a comma inside the qualifier). Strip the parenthetical into a `context` field. Classify by glossary section:

| Glossary section | Scope | Examples |
|------------------|-------|----------|
| People and fixtures | Story metadata (delegated to STORY-04 / Phase 206) | persona, user, profile, example, demo, fixture page |
| Primitive/Pattern/Area/Screen/Flow | Story metadata + flow docs | surface, section, page, job |
| Screens | Rendered operator copy | Sync and drift, Playbook, saved check, federated results, merged results, hydration |
| Sync and evidence | Rendered operator copy, contextual words delegated | collection, model, Meilisearch task, task, job, contract, document check, freshness, synced, allowlist, workspace |
| Status wording | Rendered operator copy + owner coverage | Searchable, Pending, Queued, Retry queued, Accepted, Last succeeded, Clear |
| Words not to use in operator copy | Rendered operator copy | card, verdict, row, banner, panel, section, surface, Receipt, Document check, `·` |

The coverage test asserts every `_Avoid_` line has either a rule in `avoid_rules.json` or a `delegated` entry with a reason and the enforcing row; every rule/entry cites an existing glossary line; and every owner status term equals the glossary's Status wording set.

### Anti-Patterns to Avoid

- **Global bare-word bans.** `\bjob\b`, `\btask\b`, `\bpage\b`, `\bsection\b`, `\bexample\b`, `\baccepted\b`, `\bqueued\b`, `\bPending\b`, `\bSearchable\b` all flag legitimate copy in this repo. Scope them or delegate.
- **Scanning raw HTML.** Class names (`ops-sync-status__word`, `ops-section`), ids, `data-*`, LiveView session payloads and inline script text are not copy. The current raw-HTML `copy_problems/2` is safe only because its rows are narrow; the avoid scan must use the token walk.
- **A second render pass.** `catalog_contract_test.exs` already renders every variation once (`setup_all`), and `copy_rules_contract_test.exs` renders every surface. Extend them.
- **A new CI job.** GATE-01 and locked decision 10 forbid it; the required `ops-ui` lane already runs both contract files.
- **Strict owner on external data.** `FailedSync.humanize_key/1` and `ResultUi.field_label/1` receive adopter metadata keys. A raising owner would crash the page on an unknown key.

## Don't Hand-Roll

| Problem | Don't Build | Use Instead | Why |
|---------|-------------|-------------|-----|
| HTML tokenization | Regex tag stripping | `LazyHTML.from_document/1` + `to_tree/1` | Handles entities, nesting, attributes, malformed markup. |
| Phrase matching with `allowed_in` | A new regex engine | `CopyRules.evaluate_surface/3` | Already handles whitespace, nesting and allowed ranges. |
| Glossary parsing | A second Markdown parser | `ScrypathOps.Catalog.Glossary.parse/1` | Already parses sections, entries and `_Avoid_`. |
| Story rendering | A new renderer | `catalog_contract_test` `setup_all` + `RenderAll.targets/1` | One pass, both themes, proven. |
| Surface rendering | New fixtures | `CopySurfaces.render/2` | 31 states, anchors, existing stubs. |
| Baseline storage | A database or ETS | Committed JSON + Jason | Reviewable in the PR; shrink-only diff. |
| CI lane | A new job | `mix verify.ops_ui` in `ops-ui` | Required gate, path-scoped, already covers the files. |

**Key insight:** this phase is mostly deletion and consolidation. Every new mechanism should replace a duplicated table or an existing ad-hoc check, not add a parallel one.

## Common Pitfalls

### Pitfall 1: The scan counts class names and JS payloads
**What goes wrong:** A raw-HTML regex finds an avoid word in `class="ops-verdict"`, `id="posture-row-..."`, a `data-*` value or the LiveView `data-phx-session` payload.
**Why it happens:** `copy_problems/2` scans `story_markup(html)` as a string.
**How to avoid:** Token walk over the `LazyHTML` tree; only text nodes and the five copy attributes.
**Warning signs:** A hit whose "text" is a CSS class or a base64 session token.

### Pitfall 2: `value` carries machine tokens
**What goes wrong:** Scanning every `value` flags `<option value="healthy">` (the Phase 173 fixture control), hidden CSRF inputs and text-input values.
**Why it happens:** `value` is both accessible text (submit buttons) and form data.
**How to avoid:** Scan `value` only on `input[type=submit|button|reset]` and `button[value]`; record the exclusion in `not_covered`.
**Warning signs:** A hit on `healthy` in `posture_live.ex`'s fixture select.

### Pitfall 3: Naive comma splitting of `_Avoid_` lines
**What goes wrong:** `job (for flow; JOB-* names the persona's job, not the story level)` splits into `job (for flow; JOB-* names the persona's job` and `not the story level)`.
**Why it happens:** Commas inside parentheses.
**How to avoid:** A parenthesis-aware splitter; strip the parenthetical into `context`.
**Warning signs:** A rule whose text is a sentence fragment.

### Pitfall 4: Contextual bare words
**What goes wrong:** A global `\bpage\b` flags "Results per page" (pagination) and "Find a page…" (command palette). A global `\bjob\b` flags "1 job pending" (queue job). A global `\baccepted\b` flags "Index swap accepted" (legitimate Meilisearch task).
**Why it happens:** The glossary's `_Avoid_` qualifiers are the rule.
**How to avoid:** `allowed_in` phrases or `delegated` entries; the coverage test records the reason.
**Warning signs:** A baseline full of legitimate copy, or a rule that must be edited every sprint.

### Pitfall 5: The `·` separator is currently required by a rule and pinned by tests
**What goes wrong:** `copy_rules.json:349-359` requires `Retry queued · queue job \d+`, and `GLOSSARY.md:142` says the `·` separator is not used. The rendered copy uses `·` in the retry flash (`failed_sync_live.ex:354`), the recovery evidence (`recovery.ex:168-172`), the failed-row separators (`failed_sync.ex:240-264`), the Control room affected-names line (`control_room_live.ex:158`), the timestamp title (`ops_ui.ex:1375`), the "after this check" label (`ops_ui.ex:1956`), the saved-search "edited" label (`search_live.ex:2006`) and the document title (`layouts/root.html.heex:9`).
**Why it happens:** The rule and the glossary disagree; the `·` is a compact facts separator.
**How to avoid:** Decide explicitly. Recommended: fix it in this phase (sentences, definition lists or lines), update the flash row, the story fixture `storybook/flows/job_03_on_call_recovers_failed_sync.story.exs:78`, and the tests that pin the old strings (`catalog_journey_test.exs:181,214,306,373,402`; `sync_drift_live_test.exs:819`; `copy_rules_contract_test.exs:255,340,346,374,379,380`). Fallback: narrow the rule to prose and allow `·` only in a compact facts line, recorded as a maintainer decision.
**Warning signs:** The new `·` rule goes red on surfaces that were previously green, and the diff touches only separators.

### Pitfall 6: Removing status rows breaks the surface registry
**What goes wrong:** `CopyRules.validate/2` reports `surface X is registered but no row uses it` for `control_room.healthy`, `posture.default` and `sync_drift.reconcile_error_retained` once the definition-only rows are removed.
**Why it happens:** `cross_row_errors/2` requires every registered surface to be named by a row (`copy_rules.ex:341-344`).
**How to avoid:** Keep required-only structural rows for those surfaces, or relax `unused_errors` because the avoid scan now covers every surface. Recommended: keep a small required-only row per orphaned surface; the coverage test checks forbidden entries for double ownership, so required entries may name the owner word.
**Warning signs:** A validation error listing a surface that the avoid scan already covers.

### Pitfall 7: The owner module is inside the source scan
**What goes wrong:** The `searchable-observation-only` row forbids `Searchable(?! fields)` across `scrypath_ops/lib/**`; the owner's `term(:searchable) => "Searchable"` matches it and the source scan goes red.
**Why it happens:** The owner is canon data, but the source scan cannot tell a map value from rendered copy.
**How to avoid:** Add `scrypath_ops/lib/scrypath_ops/copy.ex` to `copy_rules.json` `exempt_paths`, with the golden table + coverage test as its check. Also exempt `avoid_rules.json` and `copy_hit_baseline.json` (they contain the avoid words by design).
**Warning signs:** The first run of `copy_rules_contract_test.exs` fails on the owner's own map.

### Pitfall 8: Story reference/welcome pages quote the glossary
**What goes wrong:** The avoid scan flags every word on `/reference/domain_language` and `/reference/user_flows` (they render the glossary), and on `/welcome` (catalog documentation uses "page", "row", "job").
**Why it happens:** These are page stories, not operator screens.
**How to avoid:** Reuse the existing `@reference_pages` exclusion (`catalog_contract_test.exs:36`) and add `/welcome` for the avoid scan, with a recorded reason. The existing copy rows already skip reference pages (`:403-411`).
**Warning signs:** A baseline dominated by glossary pages.

### Pitfall 9: Phrase split across inline elements
**What goes wrong:** `<span>Retry</span> <span>queued</span>` is not found by a per-text-node scan.
**Why it happens:** Text nodes are separate.
**How to avoid:** Emit block-scoped text tokens that include inline descendants; dedupe hits. Do not concatenate the whole page (that lets a phrase span unrelated blocks).
**Warning signs:** A planted phrase split across spans passes.

### Pitfall 10: Internal terms that are not `_Avoid_` words
**What goes wrong:** The avoid scan passes while `inspect(@mod)` renders `ScrypathOps.Test.OpsPostA` in a `title`, `aria-label`, inline code and a paragraph (`search_health.ex:94,103,133,258`), and `inspect(reason)` renders Elixir terms in flashes (`sync_drift_live.ex:194,1095,1163`; `recovery.ex:158`).
**Why it happens:** These are not in the glossary's Avoid lists.
**How to avoid:** Add an internal-term token check over the same tokens, reusing `CatalogChecks.code_name_problems/1` (`catalog_checks.ex:297`) and extending it with `:[a-z_]+`, `%{`, `#Function<`, `Elixir.` and `ScrypathOps.` patterns. Run it over text and attributes.
**Warning signs:** A story render contains `ScrypathOps.` or `:timeout` and the copy gate is green.

## Code Examples

### Token walk skeleton

```elixir
# Source: LazyHTML 0.1.14 docs (deps/lazy_html/lib/lazy_html.ex:230-235, 550, 584);
# pattern from scrypath_ops/test/support/catalog_checks.ex:97-108 (verified).
@skip_tags ~w(script style code pre template)
@copy_attrs ~w(aria-label title placeholder alt)

def tokens(html, scope \\ :main) do
  doc = LazyHTML.from_document(html)

  root =
    case scope do
      :main -> LazyHTML.query(doc, "[data-phx-main]")
      :document -> doc
    end

  root
  |> LazyHTML.to_tree(skip_whitespace_nodes: true)
  |> walk([])
  |> Enum.reject(&(&1.text |> String.trim() == ""))
  |> case do
    [] -> raise "copy scan found no tokens in a rendered surface"
    tokens -> tokens
  end
end

defp walk({tag, _attrs, _children}, acc) when tag in @skip_tags, do: acc

defp walk({_tag, attrs, children}, acc) do
  attr_tokens =
    for {name, value} <- attrs,
        name in @copy_attrs,
        value != "",
        do: %{kind: :attribute, name: name, text: value}

  text_tokens =
    children
    |> Enum.filter(&is_binary/1)
    |> Enum.map(&%{kind: :text, name: nil, text: &1})

  Enum.reduce(children, acc ++ attr_tokens ++ text_tokens, fn
    child, acc when is_binary(child) -> acc
    child, acc -> walk(child, acc)
  end)
end

defp walk({:comment, _}, acc), do: acc
defp walk(_other, acc), do: acc
```

The skeleton above is illustrative; the planner must add block-scoped text extraction and the `value`-on-submit-only rule. The API calls are verified.

### Shrink-only baseline comparison

```elixir
# Illustrative. A hit identity ignores theme (copy does not vary by theme) and dedupes.
def baseline_problems(current_hits, baseline) do
  current = MapSet.new(current_hits, &identity/1)
  accepted = MapSet.new(baseline["hits"], &identity/1)

  new_hits = Enum.reject(current_hits, &MapSet.member?(accepted, identity(&1)))
  stale = Enum.reject(baseline["hits"], &MapSet.member?(current, identity(&1)))

  Enum.map(new_hits, &{:new_hit, &1}) ++ Enum.map(stale, &{:stale_baseline_entry, &1})
end
```

The baseline entry must carry `surface`, `variation`, `rule`, `token`, `attribute`, `text`, `reason` and `revisit`. The check fails on a new hit, a stale entry and a count above the pinned ceiling. At close the `hits` list is `[]`.

### Planted failure pattern (copy the existing style)

```elixir
# Source: scrypath_ops/test/scrypath_ops_web/catalog_contract_test.exs:714-753 (verified).
test "copy_problems/2 reports a planted phrase with its row, and ignores clean markup" do
  rows = CatalogChecks.copy_rows(CopyRules.load!())

  # Control: the same markup without the phrase is clean.
  assert CatalogChecks.copy_problems("<p>Control room</p>", rows) == []

  casing = "Control " <> "Room"

  assert CatalogChecks.copy_problems("<p>#{casing}</p>", rows) ==
           [{:copy, "control-room-casing", casing}]
end
```

The new tests follow the same shape: control first, plant second, build planted forbidden strings by concatenation so the test file never spells a phrase a row forbids.

## State of the Art

| Old Approach | Current Approach | When Changed | Impact |
|--------------|------------------|--------------|--------|
| Blanket glossary regex bans | Per-rule scopes + `allowed_in` phrases | Sibling evidence (mailglass/playstead) | A bare `retr` ban hit "Retry details"; exact strings and scopes are the working form. |
| String-matching copy rows only | Owner + golden table + rendered token scan | This phase | One canon; the rules and the owner cover each other. |
| LLM critic / screenshot matrix as UI gate | Deterministic ExUnit ratchets with planted failures | ADR 0003, 2026-12-28 | Every sibling measured the expensive alternatives and deleted them. |

**Deprecated/outdated:**
- The `copy_rules.json` `not_covered` entries for attribute text and lower-case "healthy" become obsolete once the rendered token scan lands; the list shrinks to genuine gaps.
- The `reskin_component_contract_test.exs` `@status_words` and `@condition_words` literals become rendering expectations, not a second canon; a cross-check test binds them to `Copy`.

## Assumptions Log

| # | Claim | Section | Risk if Wrong |
|---|-------|---------|---------------|
| A1 | Contextual `_Avoid_` words may be scoped or delegated rather than globally banned, with the coverage test proving every line is accounted for. | Architecture Patterns 4 | The literal "every `_Avoid_` line is scanned" reading is not met; the planner may need a maintainer ruling. |
| A2 | The `·` separator rule is in scope and should be fixed in this phase, including the tests and story fixture that pin it. | Common Pitfalls 5 | Scope creep and a UI layout change; the fallback is to allow `·` only in compact facts lines. |
| A3 | The copy scan runs once per variation in the light theme; copy does not vary by theme. | Validation Architecture | A theme-specific label is missed (low risk; theme toggle labels are the same in both). |
| A4 | The owner covers closed internal sets only; dynamic adopter metadata keys stay out of the strict mapping. | Summary / Pitfalls 10 | An internal metadata key still leaks; the plan records it as a follow-up. |
| A5 | E2E/demo test files may be edited where a copy change requires it (tests, not storefront code), despite GATE-01. | Validation Architecture | GATE-01 interpretation; the planner should state the distinction in the plan. |
| A6 | The owner module, `avoid_rules.json` and `copy_hit_baseline.json` are exempt from the `copy_rules.json` source scan. | Pitfalls 7 | A forbidden phrase in the owner goes unscanned; the golden table and coverage test cover it. |
| A7 | The baseline is empty at close; a genuinely out-of-scope hit needs a maintainer-approved waiver entry with a reason and revisit condition. | Summary | COPY-04's "zero in-scope hits" is met by declaring a hit out of scope. |

## Open Questions

1. **Contextual `_Avoid_` words: global ban or scoped rule?**
   - What we know: a global ban on job/task/page/section/example/accepted/queued/Pending/Searchable flags legitimate copy in this repo today.
   - What's unclear: whether the success criterion's "every `_Avoid_` line is scanned" requires a literal global regex or accepts a scoped/delegated rule proven by a coverage test.
   - Recommendation: scoped/delegated with the coverage test; if the maintainer wants the literal reading, the baseline will carry the false positives and the phase will become red tape (the exact failure the guardrail warns about).

2. **The `·` separator: fix now or record for a later pass?**
   - What we know: `GLOSSARY.md:142` says it is not used; the rendered copy uses it in ~12 places and tests pin it.
   - What's unclear: whether the maintainer values the compact facts line over the glossary rule.
   - Recommendation: fix now; the cascade is bounded to templates, one story fixture and the ExUnit assertions listed in Pitfall 5. Fallback: allow `·` only in the compact evidence line and record the exception.

3. **Story-metadata `_Avoid_` lines (persona, example, demo, story levels): scan now or delegate?**
   - What we know: these words are catalog navigation, not operator copy; the flow-doc container-word check already covers part of it.
   - What's unclear: whether the phase should rename story names like "Schema card" / "Health verdict" / "Failed row".
   - Recommendation: delegate to STORY-04 / Phase 206's authoring brief and record the delegation in the avoid coverage test; the rendered-copy scan stays focused.

4. **Does the owner own `Searchable`/`Queued`/`Accepted`/`Last succeeded` as `term/1`, or do they stay as required text in `copy_rules.json`?**
   - What we know: the coverage test needs a single set of status terms; the glossary's Status wording has seven.
   - What's unclear: whether required-only rows that name an owner word count as "owned twice".
   - Recommendation: owner owns the seven as `term/1`; the coverage test checks forbidden entries for double ownership and treats required entries as presence checks. This keeps the surface registry intact.

5. **Dynamic metadata keys (`humanize_key/1`, `field_label/1`): strict owner or out of scope?**
   - What we know: these are adopter-defined keys; a raising owner would crash on an unknown key.
   - What's unclear: whether the maintainer considers a raw metadata key an internal-term leak worth fixing now.
   - Recommendation: out of scope for the strict owner; fix the product-owned `inspect` leaks and record the dynamic keys as a follow-up.

## Environment Availability

| Dependency | Required By | Available | Version | Fallback |
|------------|------------|-----------|---------|----------|
| Elixir / OTP | Ops suite | ✓ | 1.19.x / OTP 28 installed (default shell is 1.20.4/OTP 29) | Set `ASDF_ELIXIR_VERSION=1.19.5-otp-28` and `ASDF_ERLANG_VERSION=28.5` before `mix`. |
| PostgreSQL | Ops suite | ✓ | 5432 accepting; compose 5434 not running | `PGPORT=5432` for local; `docker compose up -d postgres` for 5434. |
| Docker | Optional compose Postgres; mounted lane if copy changes reach e2e | ✓ | available | Not needed for the focused ExUnit runs. |
| git | `CopyRules.tracked_paths/2` (`git ls-files -z`) | ✓ | available | None; the scan raises if git is missing. |
| LazyHTML | Token walk | ✓ | 0.1.14 (test dep) | None; already in `mix.lock`. |
| Meilisearch | Not needed | — | — | The `ops-ui` lane does not start Meilisearch. |
| Node / Playwright | Not needed unless the `·` change reaches e2e | ✓ | repo toolchain | The mounted lane is Docker-only; run it only if e2e assertions change. |

**Missing dependencies with no fallback:** none.
**Missing dependencies with fallback:** local Elixir version and Postgres port (see above).

## Validation Architecture

> `workflow.nyquist_validation` is `true` in `.planning/config.json:19`, so this section is required.

### Test Framework

| Property | Value |
|----------|-------|
| Framework | ExUnit (Elixir 1.19 / OTP 28), `Phoenix.LiveViewTest`, `LazyHTML 0.1.14` |
| Config file | `scrypath_ops/test/test_helper.exs` (Ecto sandbox `:manual`), `scrypath_ops/config/test.exs` |
| Quick run command | `cd scrypath_ops && mix test test/scrypath_ops/copy_test.exs test/scrypath_ops_web/copy_rules_contract_test.exs test/scrypath_ops_web/catalog_contract_test.exs` |
| Full suite command | `mix verify.ops_ui` from the repo root (canonical; Postgres reachable on `PGPORT`) |
| Cheap pre-push | `scripts/ci/pre_push.sh` (format, compile, Credo, workspace clean, workflow/namespace tests, Node tests) |

### Phase Requirements → Test Map

| Req ID | Behavior | Test Type | Automated Command | File Exists? |
|--------|----------|-----------|-------------------|-------------|
| COPY-01 | Every mapping pinned by an independent golden table; an unmapped value raises with the value | unit | `cd scrypath_ops && mix test test/scrypath_ops/copy_test.exs` | ❌ Wave 0 |
| COPY-02 | Every `_Avoid_` line applied to rendered text + `aria-label`/`title`/`placeholder`/`alt`/accessible `value` in every story variation and registered surface; hits baselined shrink-only | contract | `cd scrypath_ops && mix test test/scrypath_ops_web/copy_rules_contract_test.exs test/scrypath_ops_web/catalog_contract_test.exs` | ❌ Wave 0 (extend existing files) |
| COPY-03 | `copy_rules.json` structural rules and `Copy` cover each other; no word owned twice or unowned | unit + contract | `cd scrypath_ops && mix test test/scrypath_ops/copy_test.exs test/scrypath_ops_web/copy_rules_contract_test.exs` | ❌ Wave 0 |
| COPY-04 | Baseline is empty at close; no in-scope hits; all defects fixed | contract | same as COPY-02, plus `mix verify.ops_ui` | ❌ Wave 0 |
| GATE-01 | No new runtime dependency; scope stays in `scrypath_ops` + tests/docs | build | `mix verify.ops_ui` (root boundary contract) | ✅ existing |
| GATE-02 | Each check fails on a planted break through its own code path; deletion condition recorded | unit + contract | same focused commands | ❌ Wave 0 (tests) |
| GATE-03 | Local mirrors pass before push; hosted `ops-ui` green on the PR head | process + CI | `mix verify.ops_ui` then `gh`/hosted | ✅ existing |
| GATE-04 | Milestone-end review offered and feedback recorded | process | — | ✅ existing (process) |

### Sampling Rate

- **Per task commit:** the focused file(s) for the plan slice (`copy_test.exs`, `copy_rules_contract_test.exs`, `catalog_contract_test.exs`).
- **Per wave merge:** `mix verify.ops_ui` from the root (canonical; includes the boundary contract and the isolated ops suite).
- **Phase gate:** `mix verify.ops_ui` green locally, `scripts/ci/pre_push.sh` green, hosted `ops-ui` green on the exact PR head. No new CI job.

### Wave 0 Gaps

- [ ] `scrypath_ops/lib/scrypath_ops/copy.ex` — the owner.
- [ ] `scrypath_ops/test/scrypath_ops/copy_test.exs` — golden table, strict raise, owner↔glossary↔rules coverage, planted mismatch.
- [ ] `scrypath_ops/test/support/avoid_rules.json` — reviewed machine form of every `_Avoid_` line (or an equivalent in-test literal map).
- [ ] `scrypath_ops/test/support/copy_hit_baseline.json` — shrink-only baseline, empty at close.
- [ ] Extend `scrypath_ops/test/support/copy_rules.ex` — `avoid_rules/1`, `tokens/2`, baseline comparison, internal-term check.
- [ ] Extend `scrypath_ops/test/support/copy_rules.json` — `exempt_paths` for the new files; shrink `not_covered`; remove definition-only status rows.
- [ ] Extend `scrypath_ops/test/scrypath_ops_web/copy_rules_contract_test.exs` — surface scan, baseline, planted failures.
- [ ] Extend `scrypath_ops/test/scrypath_ops_web/catalog_contract_test.exs` — variation scan, baseline, planted failures, `/welcome` exclusion.
- [ ] Update `CONTRIBUTING.md` copy-table deletion trigger/churn row (no new gate; budget stays 11 of 12).
- [ ] No framework install; ExUnit, LazyHTML and Jason are present.

## Security Domain

> `security_enforcement` is not disabled in `.planning/config.json`, so this section is included.

### Applicable ASVS Categories

| ASVS Category | Applies | Standard Control |
|---------------|---------|-----------------|
| V2 Authentication | no | No auth change. |
| V3 Session Management | no | No session change. |
| V4 Access Control | no | No access-control change. |
| V5 Input Validation | no (new) | The scan reads tracked files and rendered fixture HTML, not runtime user input. The owner is fail-closed: an unmapped closed-set value raises. |
| V6 Cryptography | no | No crypto. |

### Known Threat Patterns for this stack

| Pattern | STRIDE | Standard Mitigation |
|---------|--------|---------------------|
| Gate passes vacuously (empty token list, empty tracked-file list) | Tampering / Repudiation | `tokens/2` raises on zero tokens; `tracked_paths/2` already raises on an empty list (`copy_rules.ex:91-94`). |
| Exclusion bypass (an avoid word in a class name, code block or script) | Tampering | Token walk skips non-copy subtrees and attributes; negative-control tests prove the exclusions. |
| Baseline drift (a hit accepted silently) | Repudiation | Shrink-only baseline; a new hit fails, a stale entry fails; waivers need a reason + revisit condition. |
| Owner silent fallback (a new status renders a generic word) | Tampering | Strict raise; golden table + key-set equality; compile-time attr value lists on `ops_sync_status`/`ops_condition`. |
| Planted failure not through the gate | Repudiation | Each planted test calls the same pure helper the real test calls (existing pattern in both contract files). |

## Sources

### Primary (HIGH confidence)
- `scrypath_ops/test/support/copy_rules.ex:6-12, 46-74, 140-168, 323-467, 484-546` — matcher, glossary terms, `validate/2`, `evaluate_surface/3`, `check_surface/4`, `normalise/1`.
- `scrypath_ops/test/support/copy_rules.json:3-15, 17-360` — `exempt_paths`, `not_covered`, 18 structural rows.
- `scrypath_ops/test/support/copy_surfaces.ex:27-60` — 31 surface ids and anchors.
- `scrypath_ops/test/scrypath_ops_web/copy_rules_contract_test.exs:24-67, 69-695` — real table checks and planted-failure style.
- `scrypath_ops/test/scrypath_ops_web/catalog_contract_test.exs:36, 123-125, 390-436, 714-753, 1389-1397, 1570-1572` — single render pass, copy over every variation, planted copy problems, `story_markup/1`.
- `scrypath_ops/test/support/catalog_checks.ex:97-108, 297-335` — DOM tree walk, `code_name_problems/1`, `copy_rows/1`, `copy_problems/2`.
- `scrypath_ops/catalog/lib/scrypath_ops/catalog/glossary.ex:32-36, 60-84` — glossary parse and `take_avoid/1`.
- `scrypath_ops/lib/scrypath_ops_web/components/ops_ui.ex:570, 2000-2011` — condition words and status words.
- `scrypath_ops/lib/scrypath_ops/recovery_view.ex:217-224` — recovery labels.
- `scrypath_ops/lib/scrypath_ops/recovery_view/document.ex:67-73` — document titles.
- `scrypath_ops/lib/scrypath_ops/posture.ex:333-337` — `row_status/1`.
- `scrypath_ops/lib/scrypath_ops_web/components/search_health.ex:393-394, 409-412, 488-489, 94, 103, 133, 258` — source names, condition words, `inspect(@mod)` leaks.
- `scrypath_ops/lib/scrypath_ops_web/live/sync_drift_live.ex:1670-1673, 194, 1095, 1163` — sync mode labels and `inspect(reason)` flashes.
- `scrypath_ops/lib/scrypath_ops_web/components/failed_sync.ex:600, 382` — `humanize_key/1` and `inspect(document_id)`.
- `scrypath_ops/lib/scrypath_ops_web/components/result_ui.ex:170, 62, 145` — `field_label/1` and `inspect` leaks.
- `scrypath_ops/lib/scrypath_ops_web/components/recovery.ex:158, 168-172` — `inspect(@view.error)` and `·` evidence line.
- `scrypath_ops/lib/scrypath_ops_web/live/failed_sync_live.ex:354` — `·` retry flash.
- `scrypath_ops/lib/scrypath_ops_web/live/help_live.ex:150, 152` — "For example" and "every document synced".
- `scrypath_ops/lib/scrypath_ops_web/components/ops_ui.ex:1787-1788, 1810, 1836, 1840, 1375, 1956` — "page" copy and `·` labels.
- `scrypath_ops/lib/scrypath_ops_web/components/layouts/root.html.heex:9` — `·` document-title suffix.
- `scrypath_ops/mix.exs:43-45, 61-66, 91-107` — `catalog/lib` in test, deps, aliases.
- `.github/workflows/ci.yml:432-478` — `ops-ui-path` / `ops-ui` lane.
- `CONTRIBUTING.md:220, 245-270` — `mix verify.ops_ui` and the gate ledger (11 of 12).
- `.planning/reference/CI-EFFICIENCY.md:7-35` — local-first checklist and `ops-ui` local mirror.
- `GLOSSARY.md:9-142` — every `_Avoid_` line, Status wording, and "Words not to use in operator copy".

### Secondary (MEDIUM confidence)
- `.planning/adr/0003-ui-quality-ratchets-not-generator.md` — ratchet model, deletion conditions, no generator.
- `.planning/research/ui-automation-ratchet/SYNTHESIS.md` — R2 copy ratchet, sibling evidence, "blanket glossary regex bans" lesson.
- `.planning/research/ui-automation-ratchet/MANUAL-GAP.md` — "Every `_Avoid_` line executable: Partial"; copy coverage holes.
- `.planning/milestones/v1.47-phases/190-wording-without-the-catalog/190-RESEARCH.md:60-110` — GLOSSARY.md inside the scan, source-scope caution, planted-failure pattern.

### Tertiary (LOW confidence)
- None. This research is codebase-only; no web source was needed.

## Metadata

**Confidence breakdown:**
- Standard stack: HIGH — no new dependency; versions read from `mix.lock` and `mix.exs`.
- Architecture: MEDIUM — the owner and token walk are design recommendations; the call sites and duplicate tables are verified.
- Pitfalls: HIGH — each pitfall has a concrete file:line example in this repo.
- Avoid-rule scoping: MEDIUM — the contextual-word problem is verified; the sidecar/delegation split is a judgment call needing the planner's (or maintainer's) ruling.

**Research date:** 2026-12-28
**Valid until:** 2026-01-04 (7 days; active milestone, fast-moving `scrypath_ops` copy)
