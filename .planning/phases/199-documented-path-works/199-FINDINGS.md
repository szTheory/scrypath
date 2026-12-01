# Phase 199 findings

Defects looked at in Phase 199, what happened to each, and what was left for later. Red runs, commits and
commands are in [199-REPRO.md](199-REPRO.md). Reproduction runs made during discussion are in
[the discuss notes](../../research/199-discuss/); only a row in the record counts as a failing test.

## Leads and unlisted defects

| ID | Defect | Reproduced? | How | Disposition | Red test and fix commits |
|---|---|---|---|---|---|
| L1 | A second managed reindex fails with `index_already_exists` | in discussion ([E-02](../../research/199-discuss/E-leads.md), [G](../../research/199-discuss/G-adversarial-review.md)) | ran | planned in 199-04 | none yet |
| L2 | The screen offers to promote an index that holds older data | in discussion (E-03, G) | ran | planned in 199-04 | none yet |
| L3 | Retry by id picks the first row and ignores its source | yes, in 199-02 | ran | fixed in 199-02 | `test/scrypath/mix_tasks/operator_tasks_test.exs`: red `9fcb5b0354`, fix `4e86f1ab5a` |
| L4 | The settings drift message names `mix scrypath.reindex`, which does not exist | yes, in 199-01 | ran | fixed in 199-01 | `test/release/mix_task_reference_contract_test.exs`: red `e1d824696f`, fix `ba57746d21` |
| L5 | Reconcile offers reindex while a reindex is pending | in discussion (E-06) | ran | planned in 199-04 | none yet |
| U1 | Upserts send no primary key, so a first sync can fail or two records can collapse into one | in discussion (E-07, G) | ran | planned in 199-04 | none yet |
| U2 | A first managed reindex with no live index fails and leaves the target behind | in discussion (E-08a, G) | ran | planned in 199-04 | none yet |

## Found while executing 199-01

| ID | Defect | Reproduced? | How | Disposition | Why not fixed |
|---|---|---|---|---|---|
| N1 | The "`release eval` example" in `guides/relevance-tuning.md` starts the whole host application (`Application.ensure_all_started(:my_app)`), which also starts its queue consumers. The golden path now says not to do that. | not run | read | recorded | Unlisted defect: [D-42](199-CONTEXT.md) requires a scope yes before fixing. Revisit with the Phase 201 documentation fixes. |

## Found while executing 199-02

| ID | Defect | Reproduced? | How | Disposition | Why not fixed |
|---|---|---|---|---|---|
| N2 | Sync and index calls a prepared index ready for promotion while the Oban queue was not read: `ScrypathOps.PromotionEligibility` takes the empty queue lists as no pending work, and the screen can say "Current checks are clear for this schema and index pair." The same happened before 199-02, when the library called the unread queue observed and empty. | yes | ran: `evaluate/1` on a context whose queue has `observed?: false` returned `:eligible` on `9544c48250` | fixed in 199-04 (D-54): `{:blocked, :oban_queue_not_observed}`; red `a3a687ad71`, rows 04-35 and 04-36 | Fixed. See "What the block stops" below. |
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
- Screen copy: "Check that ScrypathOps can read the Oban queue; pending and failed sync jobs are unknown." The
  plan's wording said "queued and failed"; the copy rule and glossary reserve "queued" for one update and say
  "pending" for a count over a schema.
- What the block stops (accepted cost of D-54, now concrete): with `sync_mode: :oban`, ScrypathOps cannot
  promote while the queue is unread, which is permanent on an engine Scrypath reports as unsupported (anything
  but `Oban.Engines.Basic` or `Oban.Engines.Lite`, so Oban Pro's engine and MySQL) and on a node that runs
  ScrypathOps without a running Oban instance of the configured name. The one way to unblock such a setup is
  the `:oban_inspector` option, which ScrypathOps passes through and which counts as observed. No guide
  documents that option. Not tried against Oban Pro or MySQL. The demo app configures an inspector, so it is not
  blocked.
- Revisit trigger: an adopter on one of those setups reports a blocked promote button, or Scrypath adds
  another engine to the ones it reads.

## Found while executing 199-03

| ID | Defect | Reproduced? | How | Disposition | Why not fixed |
|---|---|---|---|---|---|
| N4 | An API key limited to exact index names makes `reconcile_sync/2` return `{:task_history_not_visible, %{index_uid: "<index>__reindex"}}` once that name has task history. Reconcile reads the prepared index's history too, and the key cannot see it. Before 199-03 the same call returned ok and showed no history for the prepared index. | yes | ran on `3325525887` against Meilisearch 1.15.2: with a key limited to the live index name, `reconcile_sync/2` was ok while `<name>__reindex` had never had a task and returned the error once it had one; `sync_status/2` stayed ok | documented in the operator and sync guides: the key must cover `<index>__reindex` too | Follows from D-30 as approved: a hidden history is never reported as empty. Showing only the prepared index as unobserved would be new behavior. Revisit with the 199-04 reindex work or on an adopter report. |
| N5 | Only Search health explains the hidden-history error in words. Failed sync, Sync and index and the Control room render it as the raw error tuple, as they do for other errors they have no sentence for. | yes | ran: LiveView tests assert each screen renders without crashing, and that Failed sync and Sync and index show `task_history_not_visible`; read for the Control room's evidence line | recorded | D-33 covers screens that would become false or crash. Revisit at the milestone-end review. |

## Deferred ideas (not fixed in Phase 199)

| Item | Evidence | Revisit trigger |
|---|---|---|
| **Open data hazard:** promoting during a running reindex puts old data live while `reindex/2` returns success. The age rule (D-34) does not block it; the full fix needs a build-complete marker (design). | [G, section 2](../../research/199-discuss/G-adversarial-review.md), run with a keyed server; [E-08b](../../research/199-discuss/E-leads.md) | The next change to promotion or reindex that can add a build-complete marker, or any report of old data after a promotion |
| `reindex/2` and `backfill/2` ignore `config :scrypath, :defaults` (a fix must drop `sync_mode: :oban` from the defaults for reindex) | [F, section 4](../../research/199-discuss/F-proof-slicing-release.md); G, section 2 | The Phase 200 walk hits it, or the next change to reindex or backfill options. The golden path says today that backfill does not read the defaults |
| Unrecognized schema `settings:` keys (for example `pagination`, `embedders`) are dropped by default, so the pagination passthrough claimed in the preparation notes is false. No guide may claim it. | [B-06](../../research/199-discuss/B-sortable-and-set-comparison.md); G, section 2 | Before Phase 201 writes about pagination or embedders |
| Typo tolerance and similar: partial maps and unsorted `disable_on_words` fail verification; the keyword form crashes apply; string-keyed synonyms are rejected; faceting value settings are never sent; partial granular filterables and duplicate searchable or displayed entries drift | [B-07](../../research/199-discuss/B-sortable-and-set-comparison.md); [E-09](../../research/199-discuss/E-leads.md) | The next settings change, or the first adopter report |
| Retry prints success when Oban inserts nothing; retrying a delete removes ids even if the rows exist again; `scrypath.retry` drops `--task-history-limit` | [C, queue observation](../../research/199-discuss/C-oban-queue-observation.md); [Dn-11](../../research/199-discuss/D-long-task-history.md) | The next change to retry |
| `guides/meilisearch-concepts.md` does not compile; `guides/multitenancy.md` filters a field it does not project | [A, sections 4 and 7](../../research/199-discuss/A-guide-path-and-settings-step.md) | Phase 201 documentation fixes |
| ScrypathOps screens show a cut list's count without `+` (needs more than 1,000 failed or pending tasks) | [D, long task history](../../research/199-discuss/D-long-task-history.md) | The next change to those counts, or a report from an index that busy |
| No compile warning for filterable or sortable fields outside `fields:` | [A-10](../../research/199-discuss/A-guide-path-and-settings-step.md) | The Phase 200 walk or an adopter hits it; then warn only without `search_document/1` and exempt `document_id`, `tenant_field` and dotted names |
| F3 (swap tasks invisible), F2 (error text bounds), D2 (receipts), already outside the phases | [v1.49 audit](../../milestones/v1.49-MILESTONE-AUDIT.md) | The maintainer opens them |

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
