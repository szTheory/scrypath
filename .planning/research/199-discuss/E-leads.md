# 199 discuss, area E: the five leads (PATH-06) and adjacent defects

2026-11-30. Run against the disposable keyed Meilisearch 1.15.2 with uncommitted scratch scripts; scratch indexes deleted.

## 1. Recommendation

**All five leads are real. Fix leads 2 to 5 in Phase 199 with failing-first tests. Hand lead 1 to the maintainer
(its fix deletes an index) with a yes/no question, and correct the guides meanwhile.** Ask to add two unlisted
defects to scope: upsert sends no `primaryKey` (can silently drop records), and managed reindex cannot succeed on
a fresh install. Both fixes are small and non-destructive.

Confidence: lead results 0.95; lead 3 to 5 fixes 0.9; lead 2 guard 0.75 (rests on `createdAt` travelling with a
swap, observed on 1.15.2 but not documented). A live test going red on that, or a documented screen rollback, would
change lead 2 to "read the swap tasks" (more code, blind to index-scoped keys).

## 2. Decisions

- **E-01 "Small" (fix now) means all of:** (a) at most 50 changed non-test code lines in at most 4 source files
  per defect; (b) no new or changed public function, option, CLI switch, public struct field or return/error shape
  (internal functions are fine; making an existing value truthful is fine with an upgrade note); (c) one obviously
  right behavior, no product choice; (d) adds no path that deletes, swaps or overwrites index data (withholding or
  blocking one counts as safe); (e) deterministic failing-first test, unit or keyed server; (f) fits the plan cap.
  Anything else goes to the maintainer. An unlisted defect also needs a scope yes, however small.
- **E-02 Lead 1, second managed reindex: reproduced, hand over.** Run 2 returns
  `{:task_failed, ...index_already_exists}` because `<live>__reindex` survives the swap holding the old data. Any
  failed run (for example settings drift) leaves it too. Fails E-01(d). Recommended to the maintainer: after the
  swap task succeeds, delete the swapped-out index inside `Reindex.run`, best effort (a failed delete logs a
  warning and keeps `{:ok, ...}`), no new option, `cutover?: false` untouched; pair it with E-08's identity check
  before the swap. Never delete a leftover at the **start** of a run: `index_already_exists` is today the only
  thing stopping two concurrent rebuilds. Now, without approval: fix `guides/drift-recovery.md:132` ("call
  `reindex/2` again" always fails) to say check `<live>__reindex`, then delete it yourself before rerunning.
- **E-03 Lead 2, second promotion: reproduced, fix now (plan together with E-06).** The real
  `PromotionEligibility` returns `:eligible` right after a normal `Scrypath.reindex/2` cutover and after a
  screen-style promotion; the next swap puts old data, including a deleted row, back live. Cause: swaps never
  appear under `indexUids`, so `cutover` is always `:not_started`. Fix: in `reconcile.ex`, when the target has
  task history, read both indexes (new internal `Client.get_index`). Target `createdAt` not later than live's:
  `cutover: :completed`. Target 404: `observed?: false`. Other read error or missing timestamp: `observed?: false`
  (fail closed). Live 404: leave as is. `PromotionEligibility` blocks `:completed` with an internal reason
  `:prepared_index_not_newer`. Screen copy: reason "prepare a new index first; this one is not newer than the live
  index"; progress line for `:completed` "This index holds the previous data. Promoting it would put that data
  back." (area A/F may polish). Help (`help_live.ex:164`): add "Promote only after your reindex call has
  returned." `Scrypath.Meilisearch.swap_indexes/2` stays a raw swap; calling it twice swaps back. Upgrade note:
  the screen no longer swaps back; the key used for reconcile needs `indexes.get` or promotion is hidden.
- **E-04 Lead 3, retry by id ignores source: reproduced, fix now.** With a Meilisearch task and an Oban job both
  numbered 429, the report says `retry(ids=429)` and `--action retry --id 429` answers "does not expose a retry
  action"; `retry_sync_work` returns `:not_retryable`. Nothing wrong gets retried (backend rows are never
  retryable), but the job cannot be retried from the CLI. Fix in `find_failed_work!/2` (`operator_task.ex:107`):
  among id matches take the single retryable row; none retryable: first match as today; two retryable: raise naming
  the sources. No `--source` switch. The screen already matches on source (read only,
  `failed_sync_live.ex:461`). Becomes user-visible in adopter apps once area C reads the queue.
- **E-05 Lead 4, missing task name: reproduced, fix now.** Replace the last line of the drift table with: "To apply
  the declared settings to the live index, call `Scrypath.Meilisearch.apply_settings/3` and wait for its task; see
  guides/drift-recovery.md." (match area A's guide wording; do not recommend reindex while lead 1 is open).
- **E-06 Lead 5, reindex offered while pending: reproduced, fix now.** Applying the offered action fails
  `index_already_exists`, and that failed task then reads `task_state: :failed`, so the screen blocks the
  legitimate build with `:failed_work`. The offer can never succeed. Fix in `recommended_actions/4`: pending task
  state or pending cutover: no repair action; `:completed`: fall through to the failed-work/backfill branch
  (otherwise E-03 makes "reindex" recommended forever). `:reindex` is then never offered; update
  `guides/operator-mix-tasks.md:72`, whose `--action reindex` example cannot work.
- **E-07 Unlisted, primary key: reproduced; recommend adding to 199.** Send `?primaryKey=<document_id>` on every
  upsert (`client.ex:57`, about 3 lines). Today a first sync fails for any projected field ending in `id`
  (`tenant_id`, `author_id`, `uuid`, even `paid`), or when `document_id` ends otherwise. Worse: `document_id:
  :slug` plus `tenant_id` makes `tenant_id` the key, two records collapse into one, and inline sync returns
  `status: :completed, document_count: 2`. `guides/multitenancy.md:142` has the failing shape; backfill uses the
  same call (read); the examples' index setup creates indexes with `:id`, hiding it (read). Upgrade note: an index whose primary key differs
  from `document_id` now rejects writes (`index_primary_key_already_exists`, even when empty); rebuild it.
- **E-08 Unlisted, first managed reindex and mid-build promotion.** (a) With no live index the swap fails
  `index_not_found`, leaves the partner, and the rerun fails `index_already_exists`: recommend adding to 199. When
  `cutover?: true` and `get_index(live)` is 404, create an empty live index with the same key and wait, **before
  creating the target**; other read errors proceed as today; `index_already_exists` from the create counts as
  present. Searches return empty, not an error, during that first build. (b) Mid-build, the screen is `:eligible`;
  promoting then lets `reindex/2` swap back and return `{:ok, cutover: true}` with old data live. Hand over: the
  full cure needs a build-complete marker (design). Small partial cure, needs a new error shape so goes with E-02:
  remember the target's `createdAt` and refuse to swap if it changed. A failed backfill probably leaves a newer,
  partial, eligible target too (inferred, not run).
- **E-09 Unlisted, typo tolerance: reproduces; area B owns semantics.** `%{enabled: true}` alone, `one_typo` alone,
  and unsorted `disable_on_words` each fail reindex verification (then lead 1 blocks the retry). Also: the
  documented keyword form (`relevance-tuning.md:14`) raises `Protocol.UndefinedError` at encode
  (`wire.ex:101`), and a string-keyed synonyms map is rejected by validation (`options/settings.ex:32`).
- **E-10 Findings note** `.planning/phases/199-documented-path-works/199-FINDINGS.md`: (1) table `ID | defect |
  reproduced? | how (ran / read) | disposition (fixed / handed over / dropped / out of scope) | red test and fix
  commits`; leads 1 to 5 as `L1..L5`, unlisted as `U1..`; (2) per handed item: what the adopter sees, reproduction,
  which E-01 clause failed, recommendation, one yes/no question, the workaround until then; (3) maintainer answers,
  dated; (4) ruled out or not run, so it is not re-litigated; (5) revisit triggers (Meilisearch version bump).

### Failing-first tests

| Fix | Test sketch (fails today) | Touches `scrypath_ops/` |
| --- | --- | --- |
| E-03 | keyed live: reindex with cutover, `reconcile_sync` reports `:completed` (today `:not_started`); `cutover?: false` stays `:not_started`; unit: eligibility blocks `:completed` | yes, `mix verify.ops_ui` |
| E-04 | unit: two rows, same id, backend first; lookup returns the retryable queue row | no |
| E-05 | every `mix scrypath.*` named in `lib/`, `guides/`, `docs/` resolves with `Mix.Task.get/1` | no |
| E-06 | unit: pending target yields no `:reindex` action; completed plus failed work yields backfill | no |
| E-07 | keyed live, fresh index: tenant schema syncs; slug schema with two records keeps two documents; request test asserts the query parameter | no |
| E-08a | keyed live: first `reindex/2` with no live index returns `cutover: true` | no |

E-02, if approved: keyed live, two consecutive `reindex/2` calls both succeed and no partner index remains.

## 3. Options weighed

| Question | Chosen | Rejected and why |
| --- | --- | --- |
| Lead 1 | delete old index after swap (ask) | delete at start (removes the concurrency lock, may destroy an inspected build); timestamped names (changes reconcile and screen naming, indexes pile up); clearer error only (reindex still works once) |
| Lead 2 | compare `createdAt` | read `types=indexSwap` (documented, but hidden from index-scoped keys, paged, needs ordering rules); do nothing (data goes backwards) |
| Lead 5 | stop offering | keep and relabel (action still fails and poisons history) |
| Primary key | always send it | create the index first (extra calls, settings-first indexes still keyless); document only (silent loss stays) |

Comparables: Searchkick uses timestamped names plus an alias, deletes unaliased indices by default (`retain:
false`) and checks the new index UUID before promoting (the model for E-08b). meilisearch-rails `reindex!` writes
into the live index and always sets the primary key; Scout does the same and passes the key on `addDocuments`;
neither offers a swap. Meilisearch's own post says delete the old index or keep it to swap back.

## 4. Evidence

- RAN `MIX_ENV=test mix run --no-start E/reindex.exs`: fresh install `index_not_found` then `index_already_exists`;
  after one good run the partner holds `OLD row 1, OLD deleted row 99`; run 2 `index_already_exists` (also with
  `cutover?: false`); a new `target_index` or manual delete unblocks; eligibility `:eligible`, next swap made old
  data live. Listing partner tasks showed no `indexSwap`.
- RAN `E/promote.exs`: eligible after promotion, second swap live = old data; deleted partner still `observed?:
  true`; pending target offers `[:reindex]`, applying fails, then `task_state: :failed`, `{:blocked, :failed_work}`.
- RAN `E/race.exs` (repo blocks on page 2): mid-build `:eligible`; swapped; `reindex` returned `{:ok, documents:
  2, cutover: true}`; live `OLD row 1, NEW row 2, OLD row 3`.
- RAN `E/retry.exs` (real failed task, fake inspector with the same id): outputs in E-04.
- RAN `mix help scrypath.reindex`: "could not be found"; `E/diff.exs` printed the line and exited 2.
- RAN `E/pk.exs`, `settings_first.sh`: error codes in E-07; with the parameter, same key succeeds, keyless index
  accepts it, different key fails; settings-first creates `primaryKey: null`, then the first add still fails.
- RAN `created.sh`: `createdAt` moved with the documents on both of two swaps; a settings write changed only
  `updatedAt`. `DateTime.from_iso8601/1` parses the nanosecond strings.
- RAN `E/typo.exs`, `E/val.exs`: E-09.
- Not run: the LiveView itself (called its eligibility module; `swap_live` at `sync_drift_live.ex:1139` read),
  a real Oban queue, restricted API keys, dump/restore, other Meilisearch versions.
- CODE `lib/scrypath/reindex.ex:29,41,58,161`; `operator/reconcile.ex:174-243`; `cli/operator_task.ex:107`;
  `mix/tasks/scrypath.settings.diff.ex:124`; `scrypath_ops/lib/scrypath_ops/promotion_eligibility.ex:55,124`;
  `test/scrypath/live_meilisearch_verification_test.exs:102,111` (only `cutover?: false` is tested live).
- DOC https://github.com/ankane/searchkick/blob/master/lib/searchkick/index.rb
- DOC https://github.com/meilisearch/meilisearch-rails/blob/main/lib/meilisearch-rails.rb
- DOC https://github.com/laravel/scout/blob/11.x/src/Engines/MeilisearchEngine.php
- DOC https://www.meilisearch.com/blog/zero-downtime-index-deployment/
- DOC https://www.meilisearch.com/docs/reference/api/indexes/swap-indexes (documents, primary key, settings, task history)
- DOC https://www.meilisearch.com/docs/learn/getting_started/primary_key

## 5. Footguns for the planner

- E-08a must create live **before** the target. Created just before the swap, the empty index would be "newer" and
  E-03 would offer to promote it.
- Probe with `GET` before creating. A create that fails leaves a task, and one failed task anywhere in a target's
  history keeps `task_state: :failed` (it moves between names on swap).
- Fake clients lack `get_index`: update `reconcile_test.exs`, ops `test/support/copy_stubs/{sync_drift,posture}.ex`
  and the LiveView test clients, or E-03 hides the promotion controls.
- The ecommerce swap fixture (`e2e_recovery.ex` `prepare_swap`) reuses indexes; a target surviving an earlier
  promotion is now blocked. Run the ecommerce e2e/mounted lanes.
- Tests that pin the old behavior, change them deliberately: `reconcile_test.exs:104`,
  `operator_tasks_test.exs:326`, `scrypath_settings_diff_test.exs:104`, `promotion_eligibility_test.exs` (it
  expects `cutover: :completed` to be `:eligible`).
- Area D edits the same `reconcile.ex` functions and drops `indexSwap` from the task query: fine for E-03, which
  needs only "target has history". D's fix without E-03 widens lead 2 (large histories error today, which
  incidentally blocks promotion). Land them in the same release.
- Check that adding `params:` in `upsert_documents` merges with an adopter's `req_options`.

## 6. Adversarial pass

- "`createdAt` is an accident": undocumented, so pin it in a keyed live test; failure direction on a bad read is
  blocked. A restore that resets timestamps could block a good promotion (untested); the library swap remains.
- "E-03 removes rollback": no document or screen copy offers it; the screen says searches move to the prepared
  index. E-02's delete would remove the rollback copy anyway.
- "E-03 does not make the screen safe": correct. It stops the backwards swap, not promoting an incomplete build.
  Say so in findings; never describe promotion as verified.
- "Sending the key breaks working installs": only where the index key differs from `document_id`, where deletes
  already target the wrong values unless both happen to be equal. Loud failure beats silent collapse.
- "Deleting is what everyone does, so just do it": irreversible on a shipped library; asking costs one answer.
- "An empty live index hides a failed first build": the call still returns the error.
- "Lead 5 overcorrects": no state exists in which the offered action succeeds.

## 7. Needs the maintainer

1. May `Scrypath.reindex/2` delete the old index after a successful swap, and refuse to swap if the target changed
   under it (new error value)? Recommended: **yes**; without it managed reindex works once per index. Cost: no
   swap-back copy (the database stays the source of truth), the key needs `indexes.delete`.
2. Add E-07 (primary key) and E-08a (first reindex) to Phase 199? Recommended: **yes**; both hit a new adopter,
   one loses records silently, and the Phase 200 walk would meet them.

E-08b's marker and E-09 are recorded; no answer needed unless area B escalates.

## 8. Canonical refs

`lib/scrypath/reindex.ex`, `lib/scrypath/meilisearch/{client,index_management}.ex`,
`lib/scrypath/operator/reconcile.ex`, `lib/scrypath/cli/operator_task.ex`,
`lib/mix/tasks/scrypath.{settings.diff,reconcile,retry}.ex`,
`scrypath_ops/lib/scrypath_ops/promotion_eligibility.ex`,
`scrypath_ops/lib/scrypath_ops_web/live/{sync_drift_live,failed_sync_live,help_live}.ex`,
`guides/{drift-recovery,operator-mix-tasks,multitenancy,relevance-tuning}.md`,
`.planning/research/v1.50-prep/{B-correctness,D-agent-cli}.md`
