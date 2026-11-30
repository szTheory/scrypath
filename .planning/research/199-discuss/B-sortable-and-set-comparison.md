# B: `sortable:` reaches Meilisearch, and settings comparison (PATH-03)

Researched 2026-11-30 against the worktree (equal to `origin/main`) and a keyed Meilisearch 1.15.2.

## 1. Recommendation

Union the declared `sortable:` fields into the resolved `sortable_attributes`, the same way
`filterable:` already works. In `compute_drift/2`, treat atoms and strings as equal and compare only
the settings Meilisearch itself stores as sets. Also stop dropping unmodeled schema `settings:` keys
(a new finding, B-06; one maintainer yes). No new public API or dependency.

Confidence: B-01 0.85, B-04 0.95, B-06 0.75. B-01 would change if the maintainer reads "an explicit
`settings:` value is kept" as "sent exactly as written, nothing added". B-06 would move to a
follow-up if a patch release must not send anything an app was not already sending apart from
`sortableAttributes`.

## 2. Decisions

- **B-01 Precedence.** First merge schema `settings:` with runtime `settings:` as today
  (`settings_merge: :replace | :deep`, runtime wins). Then, if the schema's `sortable:` is non-empty,
  set `sortable_attributes` to: the explicit entries unchanged and in their order, followed by each
  declared name not already present (compare as strings; append strings). This is the roadmap's
  "explicit value is kept": every explicit entry is in the payload. Invariant: every field
  `Scrypath.search/3` accepts in `sort:` is sortable on the server.
- **B-02 Edge cases.** All four key spellings (`sortable_attributes`, `"sortable_attributes"`,
  `sortableAttributes`, `"sortableAttributes"`) already canonicalize to one atom; union after that.
  `[]` or `nil` with declared fields yields the declared list (to make a field unsortable, remove it
  from `sortable:`). `["*"]` is kept and declared names are appended (server accepts it). Explicit
  duplicates are left alone. If `sortable:` is empty, do nothing: no key when none was given (so a
  hand-set server value survives), and an explicit value, including `[]`, goes through verbatim.
  Stringify only atoms and binaries when matching, so an odd entry reaches the server and fails there.
- **B-03 Where.** A private `merge_declared_sortable_attributes/2` in `Settings.resolve/2`, beside
  the filterable merge, reading `Scrypath.Schema.Metadata.sortable/1`. Every consumer then agrees.
  `apply_settings/3` and `reindex/2` accept runtime `settings:`; `index_contract_drift/2` rejects it
  (`Config.resolve!` raises on unknown options) and `settings.diff` cannot pass it. Unchanged.
- **B-04 Comparison.** In `compute_drift/2`:
  - Normalize **both** sides with a small recursive function: atoms other than `nil`, `true`, `false`
    become strings, map keys become strings, lists recurse, everything else passes. Not a Jason round
    trip (a keyword list raises). Report the key as a string.
  - Compare as sets (`MapSet` equality, only when both sides are lists): `sortableAttributes`,
    `stopWords`, `separatorTokens`, `nonSeparatorTokens`, `dictionary`. The server types all five as
    `BTreeSet`; the last three cost one list entry and matter once B-06 sends them.
  - Everything else stays exact and ordered: `rankingRules`, `searchableAttributes`,
    `displayedAttributes`, `filterableAttributes` (strings and granular objects), `synonyms` (key
    order already irrelevant, value lists returned verbatim), `distinctAttribute`.
- **B-05 Contract drift.** `compare_sortable` takes its declared set from the resolved wire
  (`declared_wire["sortableAttributes"]`), so an explicit extra entry is not reported as
  "only applied". Make the same change in `compare_filterable` (same defect, read in code, not
  prototyped), using the existing `filterable_applied_names/1` on the declared wire list.
- **B-06 Unmodeled keys (needs a yes; recommend yes).** Under the default `:replace` merge, every
  schema `settings:` key Scrypath does not model is dropped, because the override's empty
  `__unrecognized__` bucket replaces the schema's. This includes `pagination`, `separatorTokens`,
  `embedders`, `one_way: true` for synonyms, and the atom spellings `stopWords:`/`rankingRules:`.
  Fix: in `:replace` mode merge the two buckets key by key (runtime wins). In the same commit,
  `Wire.translate/1` must also strip `*_strict?` keys from that bucket (atom or string); without that,
  every schema using `ranking_rules_strict?: false` gets a 400. Do not camelize or filter other keys:
  a wrong key should fail loudly with Meilisearch's message. If the answer is no: still ship the
  strip (it fixes `:deep` today), document the drop, and let no guide claim the passthrough works.
- **B-07 Not fixed here (hand to E or the findings note).** Partial `typo_tolerance` drift; keyword
  list `typo_tolerance` crashes apply; `disableOnWords` is rewritten by the server; faceting
  `max_values_per_facet` / sort order are never sent; a granular filterable object with partial
  `features` is filled with defaults and drifts; duplicate entries in `searchable_attributes` /
  `displayed_attributes` are deduplicated by the server and drift.
- **B-08 Other consumers.** No change needed in `apply`, `hot_apply` (explicit three keys, no
  resolve), `settings.read` (raw), `reindex` verification, reconcile, `ScrypathOps` promotion
  eligibility or the Sync / drift screen (it already de-duplicates a key reported by both a specific
  dimension and `settings`). Server recordings need no re-recording. The `phoenix_meilisearch`
  example declares `sortable:` and starts sending it; the ecommerce example declares none. In `fixtures/scrypath_fixtures/.../applied_settings.ex`, delete the
  `Map.put("sortableAttributes", ...)` workaround and its F4 comment. The settings diff message names
  a nonexistent `mix scrypath.reindex` (E's lead; point it at `Scrypath.reindex/2`).
- **B-09 Failing-first tests.** (a) captured payload for a schema with two `sortable:` fields and no
  `settings:` contains both; (b) explicit extra entry kept and declared appended, across key
  spellings, `[]`, `:replace` and `:deep`; (c) `compute_drift` ignores reversed and duplicated
  sortable and stop words and atom/string differences; **negative control:** reversed
  `rankingRules` and `searchableAttributes` still drift; (d) contract drift matches with an explicit
  extra; (e) B-06: a schema `"pagination"` key is in the wire and `*_strict?` never is; (f) keyed
  live: schema with sortables declared in non-alphabetical order plus `stop_words: ["the", "a"]`,
  apply and wait, `verify_applied` is `:ok`, contract drift all match, managed `reindex/2` with
  cutover succeeds, a sorted search returns the expected order. Planted failure: remove the merge.
- **B-10 Upgrade note.** Durable copy in the Phase 199 PR: a new section "Upgrading from 0.3.21 or
  earlier" in `guides/relevance-tuning.md` (ships in HexDocs; same pattern as
  `guides/sync-modes-and-visibility.md`). CHANGELOG copy: a human commit adding `### Upgrade notes`
  under the new version heading **on the release PR branch**, after the last Phase 199 merge, as for
  0.3.18, 0.3.20 and 0.3.21. No `[Unreleased]` section: the one added in v1.44 is stranded at
  `CHANGELOG.md:187`. Wording (drop the last bullet if B-06 is declined):

  > ### Upgrade notes
  > * **Declared `sortable:` fields are now sent to Meilisearch.** They take effect at the next
  >   settings apply (`Scrypath.Meilisearch.apply_settings/3`) or managed reindex
  >   (`Scrypath.reindex/2`); upgrading the package alone changes nothing on the server. Until then
  >   `mix scrypath.settings.diff` reports them as drift and exits 2.
  > * **An apply replaces the index's sortable attributes** with the `sortable:` fields plus any listed
  >   under `settings:`. Attributes you added directly in Meilisearch are removed. Run
  >   `mix scrypath.settings.read MyApp.Post` first and add the ones you need to `sortable:`. An index
  >   whose schema declares no sortable attributes is left alone.
  > * To stop a field being sortable, remove it from `sortable:`. An empty
  >   `settings: %{sortable_attributes: []}` does not remove declared fields.
  > * Changing sortable attributes makes Meilisearch rebuild index data. On a large index, apply at a
  >   quiet time or use a managed reindex.
  > * Drift checks now ignore order and duplicates in sortable attributes and stop words, and treat
  >   atoms and strings as equal, so a schema with `ranking_rules: [:words, ...]` no longer fails
  >   managed reindex verification. If you set `skip_settings_verification?: true` for this, remove it.
  > * **Other `settings:` keys are no longer dropped.** Keys Scrypath does not model (for example
  >   `"pagination"` or `"embedders"`) were ignored unless you used `settings_merge: :deep`. They are
  >   now sent as written. A misspelled or snake_case key makes the apply fail with Meilisearch's
  >   message naming it. Review `settings:` before your next apply; `embedders` will start embedding.

- **B-11 Docs.** `guides/relevance-tuning.md` "Verify and drift semantics": state the union rule and
  the set comparison. `sortable:` option doc (`lib/scrypath/options.ex:21`): say it is sent as
  `sortableAttributes` at apply and reindex. Guides must not tell adopters to repeat sortables under
  `settings:`.

## 3. Options weighed

| Question | Option | Verdict |
|---|---|---|
| Explicit vs declared | Union (chosen) | Matches `filterable:`; search can never accept a sort the server rejects |
| | Explicit list wins verbatim | Matches the other `settings:` keys, but a partial list recreates the `invalid_search_sort` bug and permanent contract drift |
| Hand-set server values | Overwrite when declared (chosen) | Declarative; reindex already drops them today |
| | Read the server and union | Never converges, removal impossible, adds a read before every write. Rejected |
| Comparison | Named set keys (chosen) | Mirrors the server's types |
| | Sort every list | meilisearch-rails does this; it cannot see a ranking-rule or searchable reorder |
| | Sort and de-duplicate before sending | Rewrites the payload; atoms still need work |

Comparable libraries: meilisearch-rails compares all arrays as sorted strings (copy the string
normalization, not the blanket sort). Laravel Scout appends its own `__soft_deleted` to the user's
filterable list (union precedent) and its sync command overwrites only the keys it sends. Searchkick
deep-merges custom settings over generated ones and applies them to a fresh index on full reindex.
Django normalizes `unique_together` shapes before diffing (normalize first, then compare).

## 4. Evidence

Scripts are in the session scratchpad under `B/` (`probe.py`, `repro.exs`, `passthrough.exs`,
`strict.exs`, `proto/`). All `p199B-` indexes were deleted.

- RAN `python3 -I B/probe.py` (PATCH, wait, GET per setting):
  - sorted and de-duplicated: `sortableAttributes` (`["b","a","b","B","_z","Z"]` returns
    `["B","Z","_z","a","b"]`), `stopWords` (case kept), `separatorTokens`, `nonSeparatorTokens`,
    `dictionary`, `typoTolerance.disableOnWords` (also lowercased and accent-stripped:
    `"Éclair"` returns `"eclair"`), `typoTolerance.disableOnAttributes`;
  - returned as sent: `filterableAttributes` (order and duplicates, strings and objects),
    `rankingRules` (order and duplicates), `synonyms` values, `localizedAttributes`;
  - ordered but de-duplicated: `searchableAttributes`, `displayedAttributes` (`["*","z"]` becomes
    `["*"]`);
  - filled with defaults: partial `typoTolerance`, `faceting`, granular filterable `features`;
  - `sortableAttributes`: `["*"]` and `["*","title"]` accepted; `null` and `[]` both yield `[]`.
- RAN `MIX_ENV=test mix run --no-start B/repro.exs` on current code:
  - schema with `sortable: [:title, :inserted_at]`: wire has no `sortableAttributes`; server `[]`;
    contract drift "only declared" for both;
  - two sortables and stop words in reverse order: `verify_applied` drifts on both keys, contract
    drift shows false "only applied", `Scrypath.reindex/2` returns `{:error, {:settings_drift, ...}}`;
  - atom `ranking_rules` (the documented default list) and atom `distinct_attribute`: managed reindex
    **always** fails verification; atom attribute lists drift too;
  - `typo_tolerance: [enabled: true]` raises `Protocol.UndefinedError` in apply; `%{enabled: false}`
    drifts; faceting `max_values_per_facet: 200` is permanent faceting drift;
  - a hand-set `sortableAttributes: ["hand_set"]` survives apply today; replacing the list makes
    `sort=hand_set` return 400 `invalid_search_sort`; sorting on a declared field no document has
    returns 200.
- RAN `B/passthrough.exs`: schema `"pagination"`, `"separatorTokens"`, `one_way: true`, `:stopWords`
  are absent from the default wire and present under `:deep`; an explicit `sortable_attributes: []`
  override is sent as `[]`.
- RAN `B/strict.exs` (live): under `:deep`, `ranking_rules_strict?: false` and snake_case
  `proximity_precision` each get an immediate HTTP 400 `bad_request` naming the key; `"pagination"`
  applies. Under `:replace` all three tasks succeed because the unmodeled key is never sent.
- RAN prototype (patched copies in `B/proto/`, `lib/` untouched), 23 root test files:
  baseline 415 tests, 0 failures. First attempt (normalizing only the declared side with Jason):
  8 failures, from stubs that echo atoms back and from the keyword list. With B-04 as written plus
  B-01, B-05 (sortable only) and B-06: 415 tests, 0 failures. Live rerun: sortable, stop-word and
  atom schemas verify `:ok` and show no contract drift; reindex passes verification, then stops in
  backfill only because the script used a nonexistent repo. Full cutover and `scrypath_ops` tests
  were not run.
- CODE merge and comparison: `lib/scrypath/meilisearch/settings.ex:15`, `:29`, `:37`, `:425`;
  bucket merge and strip: `lib/scrypath/meilisearch/settings/wire.ex:27`, `:49`, `:89`.
- CODE contract drift reads declared metadata only: `lib/scrypath/operator/index_contract_drift.ex:85`,
  `:103`. Stubs that echo declared settings as applied:
  `test/scrypath/meilisearch/settings_test.exs:473`.
- CODE screen de-duplication and "would remove it" copy:
  `scrypath_ops/lib/scrypath_ops_web/live/sync_drift_live.ex:1672`, `:1714`. Fixture workaround:
  `fixtures/scrypath_fixtures/lib/scrypath_fixtures/applied_settings.ex:65-71`.
- RAN `gh pr view 125|161|191 --json commits`: each release PR carries a hand-written changelog commit.
- DOC Meilisearch v1.15.2 source (`crates/meilisearch-types/src/settings.rs`, `struct Settings`):
  `BTreeSet` for the keys above, `Vec` for filterable and ranking rules. A newly sortable field counts
  as faceted and needs the facet level database
  (`crates/milli/src/fields_ids_map/metadata.rs:185-202`, `update/settings.rs` `facet_fids_changed`).
- DOC https://github.com/meilisearch/meilisearch/tree/v1.15.2 ,
  https://github.com/meilisearch/meilisearch-rails (`meilisearch_settings_changed?`),
  https://github.com/laravel/scout (`SyncIndexSettingsCommand`, `configureSoftDeleteFilter`),
  https://github.com/ankane/searchkick (`index_options.rb`),
  https://github.com/django/django (`db/models/options.py`, `normalize_together`).

## 5. Footguns for the planner

- B-06 without the `*_strict?` strip breaks apply and reindex for every strict opt-out.
- Existing stubs return the declared map as "applied", so they pass on broken code. New stubs must
  return server-shaped data: strings, sorted sets.
- Do not extend set comparison to `rankingRules`, `searchableAttributes`, filterable or synonyms.
- Do not send `sortableAttributes: []` when nothing is declared: it wipes hand-set values.
- Do not try to reproduce the server's `disableOnWords` normalization on the client.
- Subset comparison (a likely typo-tolerance fix) must never apply to `synonyms`: removals would hide.
- `:stopWords` plus `stop_words:` in one schema would put two equal JSON keys on the wire after B-06;
  pathological, not worth code, but do not write a test that depends on which wins.
- Release Please rewrites its branch when `main` moves; add CHANGELOG notes last.
- Touching `fixtures/` may wake the ops-ui lane; run `mix verify.ops_ui` before pushing.
- A sortable field missing from `fields:` applies cleanly and sorts nothing (area A).

## 6. Adversarial pass

- *"Union ignores my override."* Only for removal, and removal of a declared sort would break
  `search/3`. Documented in the note.
- *"The roadmap says explicit values are kept, not merged."* Its first clause ("with no explicit
  override") reads like verbatim-wins. Union satisfies both clauses by membership; tests must assert
  membership and order, and CONTEXT should record this reading.
- *"This deletes my hand-set attributes."* True for in-place apply on schemas that declare
  `sortable:`; the strongest cost. Scrypath search already rejects those undeclared sorts, but other
  clients of the index may use them. Mitigation is the note plus `settings.read`; no server merge.
- *"Set comparison hides real drift."* Not for server-side sets: order and duplicates cannot differ in
  stored state.
- *"B-06 can fail a deploy on a patch release."* Yes, for an app carrying a dead invalid key. The
  PATCH is rejected synchronously, so nothing is applied, and reindex stops before backfill and
  cutover (a leftover target index is E's second-reindex lead). `embedders` can add cost. That is why
  it is surfaced rather than slipped in.
- *"CI that runs `settings.diff` goes red after upgrade."* Correct and truthful; first bullet of the
  note.

## 7. Needs the maintainer

One yes/no: **B-06**, send unmodeled schema `settings:` keys that are silently dropped today.
Recommend yes: it is documented behavior, small, and note C's plan to document the pagination
passthrough is otherwise false. It changes what an existing app sends on its next apply.

## 8. Canonical refs

- `lib/scrypath/meilisearch/settings.ex`, `lib/scrypath/meilisearch/settings/wire.ex`
- `lib/scrypath/options/settings.ex`, `lib/scrypath/options.ex`
- `lib/scrypath/operator/index_contract_drift.ex`, `lib/scrypath/reindex.ex`
- `lib/mix/tasks/scrypath.settings.diff.ex`
- `fixtures/scrypath_fixtures/lib/scrypath_fixtures/applied_settings.ex`
- `scrypath_ops/lib/scrypath_ops_web/live/sync_drift_live.ex`
- `test/scrypath/meilisearch/settings_test.exs`, `test/scrypath/reindex_test.exs`,
  `test/scrypath/operator/index_contract_drift_test.exs`
- `guides/relevance-tuning.md`, `CHANGELOG.md`, `docs/releasing.md`
- `.planning/research/v1.50-prep/B-correctness.md`, `.planning/research/v1.50-prep/C-adopter-ready.md`
