# Phase 199 findings

Defects looked at in Phase 199, what happened to each, and what was left for later. Red runs, commits and
commands are in [199-REPRO.md](199-REPRO.md). Reproduction runs made during discussion are in
[the discuss notes](../../research/199-discuss/); only a row in the record counts as a failing test.

## Leads and unlisted defects

| ID | Defect | Reproduced? | How | Disposition | Red test and fix commits |
|---|---|---|---|---|---|
| L1 | A second managed reindex fails with `index_already_exists` | yes, in discussion ([E-02](../../research/199-discuss/E-leads.md), [G](../../research/199-discuss/G-adversarial-review.md)) and in 199-04 | ran | fixed in 199-04 (D-04, D-39, D-52): an older leftover is removed through a claim | `test/scrypath/reindex_test.exs`, `reindex_live_test.exs`: red `a3a687ad71` (race rows red against `a5a979d415`), fix `cdc9e2e76b` |
| L2 | The screen offers to promote an index that holds older data | yes, in discussion (E-03, G) and in 199-04 | ran | fixed in 199-04 (D-34): reconcile compares creation times, the screen blocks | `reconcile_test.exs`, `reindex_live_test.exs`, `promotion_eligibility_test.exs`: red `a3a687ad71`, fix `46b8dfed66` |
| L3 | Retry by id picks the first row and ignores its source | yes, in 199-02 | ran | fixed in 199-02 | `test/scrypath/mix_tasks/operator_tasks_test.exs`: red `9fcb5b0354`, fix `4e86f1ab5a` |
| L4 | The settings drift message names `mix scrypath.reindex`, which does not exist | yes, in 199-01 | ran | fixed in 199-01 | `test/release/mix_task_reference_contract_test.exs`: red `e1d824696f`, fix `ba57746d21` |
| L5 | Reconcile offers reindex while a reindex is pending | yes, in discussion (E-06) and in 199-04 | ran | fixed in 199-04 (D-36): a reindex is never recommended | `reconcile_test.exs`, `operator_tasks_test.exs`: red `a3a687ad71`, fix `46b8dfed66` |
| U1 | Upserts send no primary key, so a first sync can fail or two records can collapse into one | yes, in discussion (E-07, G) and in 199-04 | ran | fixed in 199-04 (D-40) | `meilisearch_test.exs`, `reindex_live_test.exs`: red `a3a687ad71`, fix `ac02c81036` |
| U2 | A first managed reindex with no live index fails and leaves the target behind | yes, in discussion (E-08a, G) and in 199-04 | ran | fixed in 199-04 (D-41) | `reindex_test.exs`, `reindex_live_test.exs`: red `a3a687ad71`, fix `ac02c81036` |
| D-35 | A clean rebuild on a reused target name reads `task_state: :failed` from older task history | yes, in 199-04 | ran | fixed in 199-04 (D-35): only tasks queued since the index was created count | `reconcile_test.exs`, `reindex_live_test.exs`: red `a3a687ad71`, fix `46b8dfed66` |

## Found while executing 199-01

| ID | Defect | Reproduced? | How | Disposition | Why not fixed |
|---|---|---|---|---|---|
| N1 | The "`release eval` example" in `guides/relevance-tuning.md` starts the whole host application (`Application.ensure_all_started(:my_app)`), which also starts its queue consumers. The golden path now says not to do that. | not run | read | recorded | Unlisted defect: [D-42](199-CONTEXT.md) requires a scope yes before fixing. Revisit with the Phase 201 documentation fixes. |

## Found while executing 199-02

| ID | Defect | Reproduced? | How | Disposition | Why not fixed |
|---|---|---|---|---|---|
| N2 | Sync and index calls a prepared index ready for promotion while the Oban queue was not read: `ScrypathOps.PromotionEligibility` takes the empty queue lists as no pending work, and the screen can say "Current checks are clear for this schema and index pair." The same happened before 199-02, when the library called the unread queue observed and empty. | yes | ran: `evaluate/1` on a context whose queue has `observed?: false` returned `:eligible` on `9544c48250` | fixed in 199-04 (D-54): `{:blocked, :oban_queue_not_observed}`; red `a3a687ad71`, rows 04-35 and 04-36. Narrowed for an unsupported Oban engine (D-55): red `080aa16fa5`, fix `343ab47d74`, rows 04-39 to 04-43 | Fixed. See "What the block stops" below. |
| N3 | An unread queue goes unmentioned beside other results. On Failed sync, a schema with failed Meilisearch tasks lists them and counts them with no note that jobs were not read; only a schema with no rows says so. Sync and index shows its unread-queue sentence only when it has no other sync activity to list. | not run | read: a schema with rows loads as `{:ok, rows}`, so no panel or note renders for it | recorded | D-33 scopes the Failed sync change to the no-rows case; a note beside rows needs the view to carry per-schema queue state. Revisit at the milestone-end review. |

### N2: for the maintainer

- What the operator sees: promotion offered as ready while nothing is known about queued or failed jobs, for
  example where ScrypathOps runs without a running Oban instance of the configured name.
- Severity: queued upsert and delete jobs name the live index, so they should still apply after a swap
  (reasoned from the job args, not run). The wrong part is the claim that the checks are clear.
- Recommendation: 199-04 already edits promotion eligibility; have it block with an "Oban queue was not read"
  reason when the sync mode uses the queue and it was not read.
- Question: add that block to 199-04? (yes or no)
- Answer (maintainer, 2026-11-30): yes. Recorded as D-54; fixed in 199-04.
- Narrowed (maintainer, 2026-12-01): an unsupported Oban engine warns instead of blocking. Recorded as D-55.
- Screen copy: "Check that ScrypathOps can read the Oban queue; pending and failed sync jobs are unknown." The
  plan's wording said "queued and failed"; the copy rule and glossary reserve "queued" for one update and say
  "pending" for a count over a schema.
- What the block stops (accepted cost of D-54, narrowed by D-55): with `sync_mode: :oban`, ScrypathOps cannot
  promote while the queue is unread because there is no running Oban instance of the configured name on the
  ScrypathOps node, or no Oban package. The one way to unblock such a setup is the `:oban_inspector` option,
  which ScrypathOps passes through and which counts as observed. No guide documents that option. The demo app
  configures an inspector, so it is not blocked.
- What it no longer stops (D-55): on an engine Scrypath reports as unsupported (anything but
  `Oban.Engines.Basic` or `Oban.Engines.Lite`, so Oban Pro's engine and MySQL) promotion stays available, and
  Sync and index says the queue was not checked. The other blocks still apply, including pending and failed
  Meilisearch tasks. Pending and failed queue jobs are not seen there, so they do not block. Tested with a
  stand-in `Oban` module that reports `Oban.Engines.Dolphin`; not tried against Oban Pro or MySQL.
- Revisit trigger: an adopter reports a blocked promote button, or missing or old data after a promotion on an
  unsupported engine, or Scrypath adds another engine to the ones it reads.

## Found while executing 199-03

| ID | Defect | Reproduced? | How | Disposition | Why not fixed |
|---|---|---|---|---|---|
| N4 | An API key limited to exact index names makes `reconcile_sync/2` return `{:task_history_not_visible, %{index_uid: "<index>__reindex"}}` once that name has task history. Reconcile reads the prepared index's history too, and the key cannot see it. Before 199-03 the same call returned ok and showed no history for the prepared index. | yes | ran on `3325525887` against Meilisearch 1.15.2: with a key limited to the live index name, `reconcile_sync/2` was ok while `<name>__reindex` had never had a task and returned the error once it had one; `sync_status/2` stayed ok | documented in the operator and sync guides: the key must cover `<index>__reindex` too; since 199-04 it also needs `indexes.get` | Kept in 199-04. Follows from D-30 as approved: a hidden history is never reported as empty. Showing only the prepared index as unobserved would be new behavior. Revisit on an adopter report. |
| N5 | Only Search health explains the hidden-history error in words. Failed sync, Sync and index and the Control room render it as the raw error tuple, as they do for other errors they have no sentence for. | yes | ran: LiveView tests assert each screen renders without crashing, and that Failed sync and Sync and index show `task_history_not_visible`; read for the Control room's evidence line | recorded | D-33 covers screens that would become false or crash. Revisit at the milestone-end review. |

## Found while executing 199-04

| ID | Defect | Reproduced? | How | Disposition | Why not fixed |
|---|---|---|---|---|---|
| N6 | A key whose index list is limited (a `<live>*` pattern or exact names) cannot read an index swap task: Meilisearch accepts the swap and answers `task_not_found` for it. `reindex/2` with cutover then returns `{:error, {:http_error, 404, ...}}` although the swap ran. ScrypathOps promotion reads the same task. | yes | ran against Meilisearch 1.15.2: a pattern key and an exact-name key got HTTP 404 for their own swap task and a key with `["*"]` got 200; a `reindex/2` under a `<live>*` key holding every reindex action returned the 404 while the indexes showed the cutover done. The ScrypathOps effect was read, not run | recorded; drift recovery and the release notes say to use a key whose index list is `*` | Not introduced here: the wait on the swap task is unchanged. Maintainer (D-56, 2026-12-01): ship 0.4.0 documented, no code fix. Revisit on an adopter report, or with the next change to reindex or promotion. |
| N7 | `req_options: [params: ...]` makes every task history read raise `FunctionClauseError`, so status, failed work and reconcile crash for such a config. | yes | ran: `Client.tasks/2` with a keyword list of params raised on the 199-04 head; the function is unchanged by this plan | recorded | Unlisted and not introduced here: needs a scope yes. The document write changed in 199-04 joins the params itself and does not raise. Meilisearch rejects unknown query parameters (HTTP 400 on a write), so params only make sense behind a proxy that removes them. Revisit on an adopter report. |
| N8 | A rebuild that is refused still adds a failed creation task to the target's history. Since D-35 it counts against the index that holds the name, so a running or prepared build can read `:failed` and ScrypathOps then refuses to promote it. | no | reasoned from the code; two concurrent creates were probed during research | recorded | The failing create is the guard between two rebuilds, and the same task blocked promotion before this phase. Revisit with a build-complete marker or on a report of a blocked promotion. |
| N9 | Fresh install with `cutover?: false`: the target is built first; if an application write then creates the live index, the target reads as not newer. Reconcile reports it cut over, ScrypathOps blocks it, and the next rebuild may delete it, even while it is still building. | no | reasoned from D-39 and D-41 | recorded | Inside the approved age rule. A fix needs a build-complete marker. Revisit with that marker or on an adopter report. **Phase 199.1:** the advice is corrected: Help, the guides and the Sync and index screen now say that on a fresh install `cutover?: false` followed by `Scrypath.apply_settings/2` or a plain `Scrypath.reindex/2` creates a live index newer than the prepared one, and the next run can delete the prepared index. The code is not changed (SWAP-01, PROMO-01). |
| N10 | A claim index can be left behind, and its leftover is then never removed automatically: a crash between claim and delete; a delete whose outcome is unknown; a claim create whose wait timed out (the claim is created later and nobody releases it); a key without `indexes.delete`, whose rerun now returns the server's 403 where it used to return `index_already_exists`. | partly | ran: the 403 case live (claim left); timeout and lost delete request with the stand-in server; the crash and claim-create timeout cases are reasoned | accepted (D-52); drift recovery says how to clean up | Releasing a claim without knowing the delete finished would reopen the race. Revisit on an adopter report. |
| N11 | A raw swap (`Scrypath.Meilisearch.swap_indexes/2` or any other client) between the re-read under the claim and the delete is outside the guarantee. | no | reasoned: a delete takes no condition | accepted (D-52) | Meilisearch offers no conditional delete in the calls Scrypath makes. Revisit on a server version that does. |
| N12 | With no live index (a fresh install after `cutover?: false`), reconcile now reports the prepared index as not observed, where it used to show it observed. A key without `indexes.get` reads the same way, and its reindex neither creates a missing live index nor removes a leftover. | yes | ran: unit cases, and live with a key lacking `indexes.get` | accepted (D-34 fails closed); in the upgrade notes | The age rule needs both indexes. The live operator test now creates the live index first. |
| N13 | The help screen says promotion stays blocked while the reindex is still running. Between two backfill batches nothing is pending, and promotion is not blocked then (the open data hazard below). The added line "Promote only after your reindex call has returned." is the working advice. | no | read; the hazard itself was run during discussion | recorded | The sentence predates this phase and D-34 approved only the added line. Revisit at the milestone-end review. **Fixed for wording in Phase 199.1:** Help no longer says promotion is blocked while the reindex is running, and the 0.4.0 line is replaced by the four points before promoting. The hazard stays and is tracked by PROMO-01. |

## Found in the 199-05 rendered review

In-thread critique of the changed screens from the captures listed in [199-RELEASE.md](199-RELEASE.md) under
"Rendered review"; no independent or maintainer approval is claimed. Nothing here is fixed in Phase 199: a
defect outside the approved list needs a recorded maintainer scope yes ([D-42](199-CONTEXT.md)). "Blocks a
task" means an operator cannot finish a job on the screen. Ranked by task impact.

| ID | Defect | Impact | Blocks a task? | Evidence | Disposition and revisit |
|---|---|---|---|---|---|
| N14 | Sync and index says "Ready for promotion" and "Current checks are clear for this schema and index pair." for a newer prepared index with nothing pending, which is also how a running reindex reads between two backfill batches. The screen does not say to wait for the reindex call to return. Only Help does, and Help also says promotion stays blocked while the reindex is running. | high: older data can go live | no; it allows a harmful action | captures `test-html/sync_drift.ready`, `help.default`; the open data hazard below and N13 | recorded, not fixed. Revisit before the next change to promotion; a warning line in the notice is the smallest repair **Fixed for wording in Phase 199.1:** every promotion state shows a "Before you promote" notice (`#promotion-advice`) ahead of the button. The hazard stays and is tracked by PROMO-01. |
| N15 | With `sync_mode: :oban` where ScrypathOps cannot read the running Oban instance, "Promote target index" stays disabled. The notice says to check that ScrypathOps can read the Oban queue, but neither the screen nor a guide says how to do that where ScrypathOps runs without that instance (only the undocumented `:oban_inspector` option unblocks it). | medium: no promotion from the screen in that setup | **yes, promotion.** The block is the accepted D-54 cost; the missing way out is the gap | capture `test-html/sync_drift.promotion_blocked_queue_unread`; N2 "What the block stops" | recorded, not fixed; needs a scope yes. Revisit on an adopter report |
| N16 | After a successful promotion the screen reads like a failure: "Promotion unavailable. Prepare a new index first; this one is not newer than the live index." The paragraph above first says promotion moves searches to the prepared index, then that promoting it would put the previous data back. | medium-low: an operator may think the promotion failed | no | capture `test-html/sync_drift.promotion_blocked_not_newer`; that this state follows a successful promotion is from the 199-04 summary | recorded. Revisit at the milestone-end review |
| N17 | On an unsupported Oban engine the promote button looks the same as when the checks are clear, and the confirmation dialog does not repeat the "queue not checked" warning. | medium-low | no | captures `test-html/sync_drift.promotion_queue_not_checked` and `sync_drift.ready`; the dialog was not rendered (199-04 summary) | recorded. Revisit at the milestone-end review |
| N18 | "This key cannot read the index's task history. Refresh health to try again." A refresh cannot change what the key can see; the next step is a key that covers the index. | low: wrong next step | no | capture `test-html/posture.history_not_visible` | recorded. Revisit at the milestone-end review, with N5 |
| N19 | Failed sync with an unread queue and no rows is headed "Failed sync work could not load for ..." although Meilisearch tasks were read, and it shows the raw reason tuple. | low | no | capture `test-html/failed_sync.unread_queue` | recorded. Revisit at the milestone-end review, with N3 and N5 |
| N20 | A Search health row with an unread queue says "Not observed" four times, and in the Oban column the word runs into "Queue observations unavailable" with no punctuation (that sentence predates the phase). | low | no | capture `test-html/posture.unread_oban_queue` | recorded. Revisit at the milestone-end review |
| N21 | Sync and index says "waiting and failed jobs" for an unread queue while the promotion notice and the glossary say "pending" for a count ("No Meilisearch tasks waiting or failed" predates the phase). | low | no | captures `test-html/sync_drift.unread_oban_queue`, `sync_drift.promotion_blocked_queue_unread` | recorded. Revisit with the next copy change on that screen |
| N22 | At 390 px the separator dot between the queue and Meilisearch summaries sits alone on its own line (predates the phase). | low | no | catalog captures of `health_schema_row` and `search_health` at 390 | recorded. Revisit at the milestone-end review |
| N23 | Older copy seen while reviewing, all predating the phase: "1 Meilisearch tasks failed"; "No reindex in progress.About zero-downtime reindexing" with no space; "Task 991 The backend accepted this swap" with no punctuation. | low | no | `search_health` screen story; captures `test-html/sync_drift.caught_up`, `sync_drift.promotion_accepted` | recorded. Revisit at the milestone-end review |
| N24 | The component catalog does not serve the sidebar wordmark (`/ops/images/...` answers 404), so screen stories show an empty logo area. The test-rendered captures show the wordmark. | low: review tool only | no | screen story captures; a request to the running catalog | recorded. Revisit with the next catalog change |

## Found in the 199-05 UI-REVIEW.md route on merged main

In-thread critique of the retained preview at `88f9e4c1` (run directory and what was and was not opened are in
[199-RELEASE.md](199-RELEASE.md), "UI-REVIEW.md route on merged main"); no independent or maintainer approval
is claimed. The preview's data shows none of the promotion or unread-queue states, so these are older or
adjacent defects. None is fixed, and none has a scope yes ([D-42](199-CONTEXT.md)). None blocks an operator
task: the one that does is still N15. Ranked by task impact.

| ID | Defect | Impact | Blocks a task? | Evidence | Disposition and revisit |
|---|---|---|---|---|---|
| N26 | The storefront says "Search unavailable. Search could not be completed. Check Search health before treating this as an empty catalog." and links to Search health. In the preview the cause is that the live `ecommerce__product` index does not allow filtering on `tenant_id` (a tenant-filtered search to Meilisearch returns `invalid_search_filter`; the live filterable list is `category_id` only). Search health does not show that cause: it reports the three failed sync jobs, and the Product row's Meilisearch tasks read "Clear". Only Sync and index shows the settings difference, reached through the Control room card "Check sync and settings" or the "Next step" link on Failed sync. | medium: the pointer sends an operator to the wrong screen first | no; a detour (the right screen is two clicks away) | captures `storefront--light--1440--full`, `search-health--light--1440--full`, `sync-drift--light--1440--full` in the run `2026-12-01T19-47-07-250Z`; the direct request to the live index (read-only) | recorded. Smallest repair: point the storefront message at Sync and index, or show the settings difference on Search health. Revisit at the milestone-end review |
| N27 | The settings-difference message says "Apply the schema's settings through your app's setup or reindex workflow, then Refresh." The Help section it links to ("Check index settings") says the same. Neither names `Scrypath.apply_settings/2`, the public call Phase 199 added for this (D-03) and the one `guides/drift-recovery.md` names. | medium-low: the operator knows what is wrong but not which call fixes it | no | captures `sync-drift--light--1440--full`, `help--light--1440--full`; source `scrypath_ops/lib/scrypath_ops_web/live/sync_drift_live.ex` | recorded. Smallest repair: one sentence in the Help section naming the call. Revisit with the next copy change on that screen |
| N28 | On a short screen the page scrolls by the sticky header's height and the sidebar stops at the viewport height, leaving a strip below it. The Control room, Sync and index, Search and Manage saved searches full-page images are 964 px tall in a 900 px viewport (959 px in 844 px at 390 wide). Probable cause, not tested: the shell's `min-height: 100vh` sits below the header. | low | no | the 1440, 768 and 390 `--full.png` and `--viewport.png` image sizes of those screens | recorded; predates the phase. Revisit at the milestone-end review |
| N29 | At 390 px on Search health, a schema header puts the Meilisearch index value beside its label while the schema module value drops to its own line below its label, and the status ("Failed" or "Clear") sits on a third line apart from both. This is also where N22's lone separator dot shows in the live preview (confirmed: it sits alone on its own line in both rows). | low | no | `search-health--dark--390--full.png` | recorded; predates the phase. Revisit at the milestone-end review, with N22 |

On N23: its "No reindex in progress.About zero-downtime reindexing" (no space) does not appear in the live
preview, where the same sentence has its space. N23 was seen only in test-rendered captures, so that part may
come from the capture path and not from the screen. Not resolved here.

## Found during the 199-05 release

Recorded only. None has a scope yes and none is fixed in Phase 199.

| ID | Defect | Reproduced? | How | Disposition | Why not fixed |
|---|---|---|---|---|---|
| N25 | The last step of `mix verify.release_publish`, "versioned HexDocs availability", passes for a version that does not exist. It runs `curl -IfsS https://hexdocs.pm/scrypath/<version>`; hexdocs.pm now answers with HTTP 301 to `scrypath.hexdocs.pm`, and curl without `-L` counts that as success. The publish job, the recovery workflow and the daily published-release check call this task. The Hex package and consumer compile steps before it are unaffected. | yes | ran on 2026-12-01: for version 9.9.9 the command exited 0; with `-L` the target answered 404 and curl exited non-zero | recorded; 199-05 confirmed the 0.4.0 pages by hand with the redirect followed ([199-RELEASE.md](199-RELEASE.md)) | Unlisted and not introduced here: needs a scope yes. The repair is `-L` in the task, with a test that a missing version fails. Do it in the next change to release verification **Fixed in Phase 199.1:** the step uses `curl -fsSL`, and a hermetic test and a live probe show a missing version fails. |

## Maintainer answers

| Decision | Answer | Date |
|---|---|---|
| D-01 | New operator result fields and three error reasons; the truncation error is gone | 2026-11-30, yes |
| D-02 | The plain failed-work list errors when the Oban queue was not read | 2026-11-30, yes |
| D-03 | Public `Scrypath.apply_settings/2` | 2026-11-30, yes |
| D-04 | Reindex may delete an older leftover prepared index at the start of the next run | 2026-11-30, yes |
| D-05 | Every upsert sends the primary key; a first reindex creates the live index | 2026-11-30, yes |
| D-06 | Release point 1 is expected to be 0.4.0 | 2026-11-30, yes |
| D-51 | Four plans | 2026-11-30, yes |
| D-52 | The claim index and its three consequences | 2026-11-30, yes |
| D-53 | Five plans and the limit exceptions | 2026-11-30, yes |
| D-54 | Block promotion while the Oban queue is unread (during execution) | 2026-11-30, yes |
| D-55 | On an unsupported Oban engine, promotion stays available with a warning | 2026-12-01, yes |
| D-56 | Ship 0.4.0 with the index-limited key defect (N6) documented, no code fix | 2026-12-01, yes |

## Found in Phase 199.1

| ID | Defect | Reproduced? | How | Disposition | Why not fixed |
|---|---|---|---|---|---|
| N30 | A successful `mix scrypath.reconcile --action backfill` prints `Status: unknown` and `Reference: n/a`, because the backfill result carries no `:status` or `:metadata` for `render_action_result/2`. | yes | read, and seen in the live test's output | recorded, not fixed | D-06 allows no output change beyond the backfill command; the tests pin only "Applied action: backfill". Revisit with the next change to the Mix task output. |
| N31 | The promotion advice block on Sync and index does not say that a reindex still running is not blocked (between two backfill batches nothing is pending); only the Help screen says so. "Ready for promotion" can show during a running reindex next to advice that never mentions waiting for the call to return. Related to N14. | yes | rendered HTML of `sync_drift.promotion_ready` and `help.default` | recorded, not fixed | Copy-only phase; a fix needs a scope yes. Smallest repair: one sentence in the advice block. |
| N32 | The advice block says "prepared index" and "this index"; the button reads "Promote target index". | yes | rendered HTML of the six states | recorded, not fixed | Low impact; revisit with the next copy change on that screen. |

## Deferred ideas (not fixed in Phase 199)

| Item | Evidence | Why not fixed | Revisit trigger |
|---|---|---|---|
| **Open data hazard:** promoting during a running reindex puts old data live while `reindex/2` returns success. The age rule (D-34) does not block it; the full fix needs a build-complete marker (design). The upgrade notes and drift recovery say so since 199-05, and say to promote only after the reindex call has returned. | [G, section 2](../../research/199-discuss/G-adversarial-review.md), run with a keyed server; [E-08b](../../research/199-discuss/E-leads.md) | Needs a build-complete marker, a design change beyond the approved age rule | The next change to promotion or reindex that can add a build-complete marker, or any report of old data after a promotion |
| `reindex/2` and `backfill/2` ignore `config :scrypath, :defaults` (a fix must drop `sync_mode: :oban` from the defaults for reindex) | [F, section 4](../../research/199-discuss/F-proof-slicing-release.md); G, section 2 | Changes which options two published calls use; outside this phase | The Phase 200 walk hits it, or the next change to reindex or backfill options. The golden path says today that backfill does not read the defaults |
| Unrecognized schema `settings:` keys (for example `pagination`, `embedders`) are dropped by default, so the pagination passthrough claimed in the preparation notes is false. No guide may claim it. | [B-06](../../research/199-discuss/B-sortable-and-set-comparison.md); G, section 2 | Passing them through is new behavior; left out of this phase (B-06) | Before Phase 201 writes about pagination or embedders |
| Typo tolerance and similar: partial maps and unsorted `disable_on_words` fail verification; the keyword form crashes apply; string-keyed synonyms are rejected; faceting value settings are never sent; partial granular filterables and duplicate searchable or displayed entries drift | [B-07](../../research/199-discuss/B-sortable-and-set-comparison.md); [E-09](../../research/199-discuss/E-leads.md) | Several settings defects that exceed the small-fix limit of D-42 | The next settings change, or the first adopter report |
| Retry prints success when Oban inserts nothing; retrying a delete removes ids even if the rows exist again; `scrypath.retry` drops `--task-history-limit` | [C, queue observation](../../research/199-discuss/C-oban-queue-observation.md); [Dn-11](../../research/199-discuss/D-long-task-history.md) | Changes retry behavior and output; outside the approved leads | The next change to retry |
| `guides/meilisearch-concepts.md` does not compile; `guides/multitenancy.md` filters a field it does not project | [A, sections 4 and 7](../../research/199-discuss/A-guide-path-and-settings-step.md) | Documentation work already planned for Phase 201 | Phase 201 documentation fixes |
| ScrypathOps screens show a cut list's count without `+` (needs more than 1,000 failed or pending tasks) | [D, long task history](../../research/199-discuss/D-long-task-history.md) | Not false at the sizes seen; D-33 covers only screens that would become false or crash | The next change to those counts, or a report from an index that busy |
| No compile warning for filterable or sortable fields outside `fields:` | [A-10](../../research/199-discuss/A-guide-path-and-settings-step.md) | Decided against in D-14 | The Phase 200 walk or an adopter hits it; then warn only without `search_document/1` and exempt `document_id`, `tenant_field` and dotted names |
| F3 (swap tasks invisible), F2 (error text bounds), D2 (receipts), already outside the phases | [v1.49 audit](../../milestones/v1.49-MILESTONE-AUDIT.md) | Outside the phases by the v1.50 adoption | The maintainer opens them |
| Queued-swap detection (read unfinished `indexSwap` tasks without an index filter and report a pending cutover) and a build-complete marker, 2026-12-01 | [199-REVIEW.md](199-REVIEW.md) CR-01, CR-02, WR-01 | Phase 199.1 corrects the advice only (D-01, D-06); the code needs design (SWAP-01, PROMO-01) | SWAP-01 or PROMO-01 planned, or an adopter report |

Also reviewed and not folded: "Trim the README" matched on keywords only; 199-01 changed the README for the
schema, the config and one link.

## Ruled out or not run

- **Unverified residual risk: the web examples' runtime behavior.** The controller and LiveView fences in
  `guides/getting-started.md` and `guides/phoenix-walkthrough.md` are parsed and inspected by
  `test/release/guide_path_contract_test.exs` (published filter, newest-first sort, a missing `q`, no
  preload). They are never compiled or run inside a Phoenix app. Revisit in Phase 200, whose walk follows
  these guides.
- **No real release was built.** The release command is evaluated in a `mix run --no-start` subprocess with
  the configuration loaded and `:scrypath` not started. That proves the command shape, not a built release.
  Revisit in Phase 200.
- **Server version.** The live proofs ran against Meilisearch 1.15 only. Revisit on a version bump.
- **Oban queue read, what was not run (199-02).** Dolphin (MySQL) and Oban Pro engines are reported as not
  observed and were not tried against a server. Tests ran on Oban 2.24.2, not the 2.21 floor. The
  `:oban_not_available` reason has no runtime test; `mix verify.no_optional_deps` only proves the code
  compiles without Oban. The timeout code is proven with a server-cancelled Postgres statement and a spent
  total budget; the 2 second per-query client timeout was not provoked. Large tables were not timed here (the
  [discuss note](../../research/199-discuss/C-oban-queue-observation.md) timed a prototype on Postgres). A job
  that moves back from `retryable` to `available` between two state reads can be missed once. Revisit on an
  adopter report or an Oban major version.
