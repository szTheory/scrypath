# 199 discuss G: adversarial review of notes A to F

2026-11-30. Re-ran the scope- and risk-changing claims with my own scripts (session scratchpad `g/`, run with
`MIX_ENV=test mix run --no-start`, a real SQLite repo, keyed Meilisearch 1.15.2). All `p199g-` indexes deleted.

## 1. Recommendation

Three plans, one PR, about 3 of the 5-plan cap (milestone total about 6 of 7). Ship every success criterion plus
leads 2 to 5, the atom/string drift fix and (on a yes) the primary key and fresh-install reindex fixes. Defer B-06
(unmodeled `settings:` passthrough), keyed root compose (F-13) and the extra screen copy. Ask the maintainer five
yes/no questions (section 7). Confidence 0.8. What would change it: a no to the operator fields (criterion 5 then
cannot be met for library callers; re-ask scope), or the plans overlapping more than estimated (run serially, still 3).

## 2. Verification (my runs)

| Claim | Verdict | What I ran and saw |
|---|---|---|
| Promotion right after a normal managed reindex puts older data live | CONFIRMED | `g1_reindex.exs` B, fresh name: reconcile `task_state: :completed, cutover: :not_started`, `PromotionEligibility` `:eligible`; the swap made live `["OLD 1", "OLD 99 (deleted in DB)"]` (a deleted row came back) |
| Promotion during a running reindex: reindex returns ok with old data live | CONFIRMED | `g1c_midbuild.exs` (backfill wrapper, settings on live): mid-build `:eligible`; swap succeeded; `reindex` returned `{:ok, cutover: true, documents: 2}`, live = OLD rows |
| Second managed reindex fails | CONFIRMED | `index_already_exists`, also with `cutover?: false` |
| Reindex with no live index fails and stays stuck | CONFIRMED | `index_not_found`; `<live>__reindex` left; rerun `index_already_exists` |
| `createdAt` moves with a swap (basis of E-03) | CONFIRMED | `g6_created.exs`: both timestamps swapped with the documents |
| Silent collapse: `document_id: :slug` plus one `*_id` field | CONFIRMED | `g2_pk.exs`: index key inferred as `tenant_id`; two records, one document left; each sync `{:ok, status: :completed}` |
| Multiple `*id` fields break the first sync | CONFIRMED | `id`+`tenant_id` and `id`+`paid` (boolean): `index_primary_key_multiple_candidates_found` |
| Always sending `primaryKey` is safe for existing indexes | PARTLY: safe when the index key equals `document_id` | Same key: succeeds (empty or not). Different key: fails `index_primary_key_already_exists`, **even on an empty index**. Keyless empty index: accepts it. Such indexes already delete by the wrong key, so the break is loud, not new loss; needs an upgrade note |
| Golden path fails as written | CONFIRMED | `g4_golden.exs` evaluates the guide's own fences: config has no key (401 `missing_authorization_header`); compile diagnostic `Post.changeset/2 is undefined`; `publish_post` raises `UndefinedFunctionError`; search fence 400 `invalid_search_filter` |
| `reindex/2` and `backfill/2` ignore `config :scrypath, :defaults` | CONFIRMED | with full app defaults: both raise `required :backend option not found`; `sync_status/2` works |
| Unmodeled schema `settings:` keys dropped | CONFIRMED | `"pagination"` not applied (server `1000`); applied (`77`) with `settings_merge: :deep` |
| Atom `ranking_rules` fail managed reindex | CONFIRMED, worse | `{:error, {:settings_drift, [{"rankingRules", [:words, ...], ["words", ...]}]}}`, and the run leaves `__reindex` behind, which then blocks every later reindex |
| `sortable:` never sent; stop-word order drifts | CONFIRMED | `g5_sortable.exs`: server `sortableAttributes []`; `verify_applied` drift on reversed `stopWords` |
| Leads 3 (retry by id), 4 (diff names a missing task), 5 (reindex offered while pending) | NOT CHECKED by me | E's runs only |

**New finding (RAN).** Reconcile's `task_state` for the fixed `<live>__reindex` name is "any failed task ever listed
under that uid". Meilisearch keeps task history after an index is deleted, and swaps move history between names. On a
reused prefix a clean, successful reindex read `task_state: :failed` and eligibility `{:blocked, :failed_work}`, from
the `index_already_exists` failures of earlier runs. So the state is sticky and depends on history, not the current
index. Planner rule for E-03/E-06: count only tasks enqueued at or after the `createdAt` of the index that now holds
the name (history and `createdAt` move together, so this holds across swaps). The same read gives E-03 its timestamp.

## 3. Conflict rulings

- **Settings step.** Use A-01 `Scrypath.apply_settings/2` if Q2 is yes. If no, use A-02, but call it what it is:
  it makes four internal names supported. It is not "no new API". E-05 and B-10 name whichever one ships, never
  bare `apply_settings/3` (no public wait exists).
- **Guides run live.** Run the golden path live and unrenamed apart from the declared harness. Cover the siblings
  with A-09's contract test (identical fences, zero diagnostics, fields check, link); their search code is
  controller/LiveView. Criterion 2 allows this.
- **Reindex deleting an old index.** Neither E-02 (delete right after the swap) nor unique target names. Unique names
  break `reconcile.ex:87`, `index_management.ex:15`, `fixtures/.../check.ex:643`, the screen's target lookup and the
  ecommerce e2e helpers, and old indexes pile up (Searchkick still deletes them). Safer: at the start of the next run,
  if the target exists and is **not newer than live** (the same predicate as E-03), delete it and go on; if it is
  newer, refuse as today (keeps the concurrency guard and any build under inspection). The rollback copy survives
  until the next reindex, the screen's promote-then-reindex flow also recovers, and if `createdAt` stops moving the
  check fails closed. Still destructive, so Q4.
- **`failed_sync_work/2` plain list, queue unobserved (`:oban` mode).** Always return
  `{:error, {:oban_queue_not_observed, reason}}`, not C's "only when empty". A data-dependent error passes in dev and
  crashes in prod, and a non-empty list of backend rows still implies the queue was read. The spec already allows
  `{:error, term}`. Enriched call stays ok with the `queue` map. Partial history: the plain list cannot carry a flag.
  Per-status windows (D-01) make "empty" mean "complete window", so criterion 5's "never empty from partial" holds
  there, and its "flag" is met by `reason_class_counts: true` and the Mix output. Record that reading in CONTEXT.
- **B-06 passthrough:** not in 199. PATH-03 does not need it, it changes what existing apps send (`embedders` can
  start embedding, a dead key fails deploys), and the "pagination and guard" item is deferred on the rolling roadmap.
  The synthesis line "document the `settings:` passthrough for pagination" is false today: no guide may claim it.
  Findings note, for Phase 201 or later.
- **D's per-status limit and retired error:** keep. D-04 (drop `indexSwap`) is required for it, not optional.
  Keep D-09 (hidden history is an error): it is the only guard against a false clear from a scoped key, which is the
  walk's set-up. Reading 1,000 succeeded tasks makes `truncated?` true on every busy index. Accept that, but no
  screen may show it as a warning.
- **C engine allowlist:** Basic and Lite only. Dolphin/MySQL was not run, so report it as not observed. Check
  `conf.engine`, not `Oban.Config.get_engine/1` (the latter returns Inline in `testing: :inline` and contradicts C-09).
- **C query cost:** up to nine sequential 5 s queries is a 45 s worst case, against ScrypathOps' 15 s budget. Use 2 s per
  query and a 5 s total, then `{:oban_queue_read_failed, %{code: :timeout}}`.
- **F-13 keyed root compose:** drop; record the `docker run` line in the ledger.
- **A-10 no compile warning:** agree.

## 4. Scope sorting

| Bucket | Items |
|---|---|
| Required by PATH-01..06 | A-03..A-09 guide and tests; settings step; B-01..B-05 (sortable only in B-05), B-09..B-11; C reader (C-01..C-11 trimmed: no C-12 copy); D-01..D-10, D-12, D-13 minimal; E-03 with the incarnation rule, E-04, E-05, E-06; findings note; F-01..F-12, F-14 |
| Unlisted, must ship before release point 1 | atom/string drift normalization (inside B-04; managed reindex always fails on the documented form); E-07 primary key (a walker adding `author_id` fails the first sync; `document_id:` apps lose records silently); E-08a fresh-install reindex (stuck state, cheap, non-destructive) |
| Hand to the maintainer | Lead 1 deletion (Q4); E-08b build-complete marker; reindex/backfill reading app defaults (must drop `sync_mode: :oban` from defaults or every reindex raises; take it only if cheap); B-06; B-07; E-09 |
| Drop from 199 | F-13; C-12 retry copy; D-11; C-13 beyond the two false screen statements (`search_health.ex:451`, control room "No failed sync jobs") |

**Ordering.** D-01 must not ship without E-03: today reconcile errors past 1,000 tasks, which by accident blocks
promotion. C ships with E-04, because the reader makes the id clash reachable. E-08a creates live **before** the
target. Lead 1's delete uses E-03's predicate. Drift normalization lands before any test that uses managed reindex.
All in one PR and one release.

**Plans (3).** 199-01 documented path and settings (A, B, E-05, guide tests, list guard). 199-02 operator truth (C, D,
E-04, ScrypathOps/fixture minimum). 199-03 reindex and promotion (E-03, E-06, E-07, E-08a, lead 1 per Q4, findings,
release notes), wave 2 after 02 (shared `reconcile.ex`). **Cut first if over:** the remaining ScrypathOps copy, D-09,
app-defaults fix, E-08a. Never cut a criterion item or E-03.

**Vacuous-test traps.** Stubs that echo declared settings as applied (B); fakes that ignore `statuses` (D); a fake
`oban:` module plus an inspector bypasses the reader (C: use a real Lite instance, no inspector); seed order equal to
sort order (A); new `:integration` files that no curated list runs (F-05); E-03 against fakes (`createdAt` must be
pinned live); planted mutations must first assert that the source changed.

**Upgrade behavior changes to state.** Hand-set sortables removed at the next apply; `settings.diff` exits 2 until then;
`:oban` status now queries `oban_jobs` and may say "not observed" or error; Oban's default pruner (60 s) can empty
the failed list honestly; `task_history_limit` is per status and the old error is gone; an index whose key differs from
`document_id` rejects writes; the screen no longer re-promotes; keys need `indexes.get` (and `indexes.delete` with Q4).

## 5. Footguns

- Recorded versioning recommendation (rolling roadmap): the first new public API ships as 0.4.0; the install-line
  guard goes red at a minor bump by design. Any yes to Q1/Q2 makes the version a decision (Q3).
- `__reindex` uids keep failed history across deletes; tests must use unique prefixes or they inherit failures.
- A-02's PATCH-created index has no primary key: without E-07, schemas with a second `*id` field still fail.

## 6. Adversarial pass on this review

- "Always-error on unobserved loses backend rows for plain callers": true; the enriched call has them, and the state
  is rare (release `eval`, a node without Oban).
- "Deleting at the next run's start is still deletion": yes, so it is asked, and only of an index that reconcile and
  the screen already label "previous data".
- "The incarnation rule is new scope": it is inside E-03's own read and fixes the state E-03/E-06 rely on.

## 7. Needs the maintainer (recommended answer in brackets)

1. Add fields and error reasons to the operator results (queue/backend `truncated?`, `truncated_lists`,
   `not_observed_reason`; `:oban_queue_not_observed`, `:oban_queue_read_failed`, `:task_history_not_visible`; retire
   `:task_history_truncated`)? Without them criterion 5 cannot be met for library callers. [yes]
2. Add `Scrypath.apply_settings/2` for the guide's settings step? Without it the guide blesses four internal calls. [yes]
3. If 1 or 2 is yes, ship release point 1 as 0.4.0 rather than 0.3.22? [yes, per the recorded recommendation]
4. May managed reindex delete the leftover `__reindex` index at the start of the next run, only when it is not newer
   than live? Without it, reindex works once per index and the guide says to delete it by hand. [yes]
5. Add two unlisted fixes: always send the primary key on upsert, and create the live index on a first reindex? An
   index whose key differs from `document_id` will then reject writes. [yes]

## 8. Canonical refs

`.planning/research/199-discuss/{A,B,C,D,E,F}-*.md`, `.planning/ROADMAP.md`, `.planning/REQUIREMENTS.md`,
`.planning/research/v1.50-prep/SYNTHESIS.md`, `.planning/reference/ROLLING-ROADMAP.md`,
`lib/scrypath/{reindex,backfill,options,config}.ex`, `lib/scrypath/operator/reconcile.ex`,
`lib/scrypath/meilisearch/{client,index_management}.ex`, `scrypath_ops/lib/scrypath_ops/promotion_eligibility.ex`,
`fixtures/scrypath_fixtures/lib/scrypath_fixtures/check.ex`, `release-please-config.json`
