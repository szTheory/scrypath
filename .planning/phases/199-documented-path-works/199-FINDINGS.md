# Phase 199 findings

Defects looked at in Phase 199, what happened to each, and what was left for later. Red runs, commits and
commands are in [199-REPRO.md](199-REPRO.md). Reproduction runs made during discussion are in
[the discuss notes](../../research/199-discuss/); only a row in the record counts as a failing test.

## Leads and unlisted defects

| ID | Defect | Reproduced? | How | Disposition | Red test and fix commits |
|---|---|---|---|---|---|
| L1 | A second managed reindex fails with `index_already_exists` | in discussion ([E-02](../../research/199-discuss/E-leads.md), [G](../../research/199-discuss/G-adversarial-review.md)) | ran | planned in 199-04 | none yet |
| L2 | The screen offers to promote an index that holds older data | in discussion (E-03, G) | ran | planned in 199-04 | none yet |
| L3 | Retry by id picks the first row and ignores its source | in discussion (E-04) | ran | planned in 199-02 | none yet |
| L4 | The settings drift message names `mix scrypath.reindex`, which does not exist | yes, in 199-01 | ran | fixed in 199-01 | `test/release/mix_task_reference_contract_test.exs`: red `e1d824696f`, fix `ba57746d21` |
| L5 | Reconcile offers reindex while a reindex is pending | in discussion (E-06) | ran | planned in 199-04 | none yet |
| U1 | Upserts send no primary key, so a first sync can fail or two records can collapse into one | in discussion (E-07, G) | ran | planned in 199-04 | none yet |
| U2 | A first managed reindex with no live index fails and leaves the target behind | in discussion (E-08a, G) | ran | planned in 199-04 | none yet |

## Found while executing 199-01

| ID | Defect | Reproduced? | How | Disposition | Why not fixed |
|---|---|---|---|---|---|
| N1 | The "`release eval` example" in `guides/relevance-tuning.md` starts the whole host application (`Application.ensure_all_started(:my_app)`), which also starts its queue consumers. The golden path now says not to do that. | not run | read | recorded | Unlisted defect: [D-42](199-CONTEXT.md) requires a scope yes before fixing. Revisit with the Phase 201 documentation fixes. |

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
