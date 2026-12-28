---
phase: 199-documented-path-works
verified: 2026-12-24T15:54:49Z
status: human_needed
score: 43/43 must-haves verified
covered_files: [".planning/phases/199-documented-path-works/199-01-PLAN.md", ".planning/phases/199-documented-path-works/199-01-SUMMARY.md", ".planning/phases/199-documented-path-works/199-02-PLAN.md", ".planning/phases/199-documented-path-works/199-02-SUMMARY.md", ".planning/phases/199-documented-path-works/199-03-PLAN.md", ".planning/phases/199-documented-path-works/199-03-SUMMARY.md", ".planning/phases/199-documented-path-works/199-04-PLAN.md", ".planning/phases/199-documented-path-works/199-04-SUMMARY.md", ".planning/phases/199-documented-path-works/199-05-PLAN.md", ".planning/phases/199-documented-path-works/199-05-SUMMARY.md", "CHANGELOG.md", "README.md", "dev/mix/tasks/verify.meilisearch_smoke.ex", "dev/mix/tasks/verify.postgres.ex", "fixtures/scrypath_fixtures/lib/scrypath_fixtures/applied_settings.ex", "fixtures/scrypath_fixtures/lib/scrypath_fixtures/fake_meilisearch_client.ex", "fixtures/scrypath_fixtures/lib/scrypath_fixtures/logistify.ex", "fixtures/scrypath_fixtures/lib/scrypath_fixtures/scenarios.ex", "guides/drift-recovery.md", "guides/getting-started.md", "guides/golden-path.md", "guides/multitenancy.md", "guides/operator-mix-tasks.md", "guides/outside-adopter-intake.md", "guides/phoenix-contexts.md", "guides/phoenix-walkthrough.md", "guides/relevance-tuning.md", "guides/support-and-compatibility.md", "guides/sync-modes-and-visibility.md", "lib/mix/tasks/scrypath.failed.ex", "lib/mix/tasks/scrypath.reconcile.ex", "lib/mix/tasks/scrypath.retry.ex", "lib/mix/tasks/scrypath.settings.diff.ex", "lib/mix/tasks/scrypath.status.ex", "lib/scrypath.ex", "lib/scrypath/cli/operator_task.ex", "lib/scrypath/config.ex", "lib/scrypath/meilisearch.ex", "lib/scrypath/meilisearch/client.ex", "lib/scrypath/meilisearch/index_management.ex", "lib/scrypath/meilisearch/settings.ex", "lib/scrypath/meilisearch/tasks.ex", "lib/scrypath/oban/inspect.ex", "lib/scrypath/operator.ex", "lib/scrypath/operator/failed_sync_work_inspection.ex", "lib/scrypath/operator/failed_work.ex", "lib/scrypath/operator/failed_work/retrieval.ex", "lib/scrypath/operator/index_contract_drift.ex", "lib/scrypath/operator/reconcile.ex", "lib/scrypath/operator/status.ex", "lib/scrypath/options.ex", "lib/scrypath/reindex.ex", "scrypath_ops/lib/scrypath_ops/posture.ex", "scrypath_ops/lib/scrypath_ops/promotion_eligibility.ex", "scrypath_ops/lib/scrypath_ops_web/components/failed_sync.ex", "scrypath_ops/lib/scrypath_ops_web/components/search_health.ex", "scrypath_ops/lib/scrypath_ops_web/live/control_room_live.ex", "scrypath_ops/lib/scrypath_ops_web/live/failed_sync_live.ex", "scrypath_ops/lib/scrypath_ops_web/live/help_live.ex", "scrypath_ops/lib/scrypath_ops_web/live/sync_drift_live.ex", "test/release/guide_harness_contract_test.exs", "test/release/guide_path_contract_test.exs", "test/scrypath/guide_path_live_test.exs", "test/scrypath/live_operator_verification_test.exs", "test/scrypath/oban/inspect_postgres_test.exs", "test/scrypath/oban/inspect_test.exs", "test/scrypath/reindex_live_test.exs"]
covered_digest: "v4:sha256:2de4922b15088e4e79842077b800e8fa44ef787b12e24103e9c3ea3430034c4c"
verified_at_commit: 895b3550e2945cd4ead280b790fdd97a0868f204
reverified: 2026-12-24
behavior_unverified: 0
overrides_applied: 0
re_verification:
  previous_status: gaps_found
  previous_score: 42/43
  gaps_closed:
    - "199-05 preview route on merged main (ui:preflight then ui:review ran at 88f9e4c1)"
  gaps_remaining: []
  regressions: []
human_verification:
  - test: "Review the guide harness prohibition (PATH-02)."
    expected: "No guide code injection beyond the closed harness list."
    why_human: "Test-tier prohibition lacks wired enforcement evidence in its declaration."
  - test: "Review the undeclared sortable setting prohibition (PATH-03)."
    expected: "No sortableAttributes key when none is declared or explicitly set."
    why_human: "Test-tier prohibition lacks wired enforcement evidence in its declaration."
  - test: "Review the unread Oban queue prohibition (PATH-04)."
    expected: "An unread queue is not reported as an observed empty queue or plain failed list."
    why_human: "Test-tier prohibition lacks wired enforcement evidence in its declaration."
  - test: "Review queue result and error privacy (PATH-04)."
    expected: "Results and errors omit the prohibited URL, snapshot, stack and exception details."
    why_human: "Test-tier prohibition lacks wired enforcement evidence in its declaration."
  - test: "Review the truncated task history prohibition (PATH-05)."
    expected: "An empty list from a cut window is named in truncated_lists."
    why_human: "Test-tier prohibition lacks wired enforcement evidence in its declaration."
  - test: "Review the scoped-key hidden history prohibition (PATH-05)."
    expected: "Hidden history is not reported as empty and clear."
    why_human: "Test-tier prohibition lacks wired enforcement evidence in its declaration."
  - test: "Review the reindex deletion prohibition (PATH-08)."
    expected: "Only the permitted older default leftover can be deleted, and none when live was absent."
    why_human: "Test-tier prohibition lacks wired enforcement evidence in its declaration."
  - test: "Review the prepared-index promotion prohibition (PATH-06)."
    expected: "The operator screen does not offer promotion of a prepared index that is not newer."
    why_human: "Test-tier prohibition lacks wired enforcement evidence in its declaration."
  - test: "Review the recorded release authorization (FLOW-01)."
    expected: "The maintainer explicitly approved the release before publication."
    why_human: "Test-tier prohibition lacks wired enforcement evidence; the previous report cites an attestation."
audit_acknowledged:
  milestone: v1.51
  at: 2026-12-28
  status: human_needed
---

# Phase 199: Documented path works - Verification Report

## Refresh 2026-12-24

**Current status: human_needed.** The historical report below is retained as evidence of the original verification, not as the current verdict. The nine test-tier prohibitions listed in frontmatter are marked unresolved in the plans and do not carry wired enforcement evidence. Under the current fail-closed prohibition rule they are flagged `unverified-prohibition — human review recommended`; historical test results and the release attestation do not silently make the declarations green. The 43/43 score below is the historical observable-truth score, not a resolution of these nine prohibitions.

Since the 2026-12-09 verification, the covered changes are the changelog; six guides; documentation in `lib/scrypath.ex`; and the posture, failed-sync, search-health and help screen files. The indexing, task history, queue inspection, reindex and reconcile implementation files in the covered set are unchanged. The guide changes add result, ordering and configuration explanations; the screen changes replace the health signal groups with a progress line and retain explicit unread-queue handling. The previous live and release evidence remains historical; no live service was run for this refresh.

Focused checks were attempted for the guide search fence (`test/release/guide_path_contract_test.exs:43`), unread queue display (`scrypath_ops/test/scrypath_ops_web/live/posture_live_test.exs:428`), and partial failed-work display (`scrypath_ops/test/scrypath_ops_web/live/failed_sync_live_test.exs:109`). The first invocation could not choose an Elixir version; with an installed Elixir and OTP selected, cold dependency compilation exceeded the ten-second spot-check limit, so all three were stopped without a test result. They are not reported as passing. Existing screen tests assert the unread and partial cases, but this refresh did not execute them. No live verification was attempted.

### Additional evidence from the closeout

A clean build using Elixir 1.19.0 and OTP 28.5 passed 284 focused tests. The initial shared build failed to load Ecto. The isolated run covered the following negative cases.

- PATH-02: `test/release/guide_harness_contract_test.exs` checks the closed list and rejects injected keys, options, calls and changesets.
- PATH-03: `test/scrypath/meilisearch/settings_test.exs` checks omission of the undeclared sortable key.
- PATH-04: `test/scrypath/oban/inspect_test.exs` checks absent instances, failed reads and safe args, including redaction of passwords, snapshots, stack frames and exception details.
- PATH-05: `test/scrypath/operator/status_test.exs` checks cut pending and failed lists. `test/scrypath/meilisearch/tasks_test.exs` rejects hidden history on the first and later pages.
- PATH-08: `test/scrypath/reindex_test.exs` checks newer, unreadable, custom and missing-live cases.
- PATH-06: the earlier Ops evidence covers `scrypath_ops/test/scrypath_ops/promotion_eligibility_test.exs` and the disabled promotion control in `sync_drift_live_test.exs`.
- FLOW-01: the maintainer's reply is recorded in `199-RELEASE.md` before the merge. The approval is a human attestation.

The plans lack OpenGSD check descriptors and independently executed failure fixtures. These results supplement the report without changing the gate verdict.

The current verdict flags the nine plan prohibitions, not a demonstrated regression. The unchanged original historical findings and limitations follow.

**Phase Goal:** An adopter who follows the golden path, `getting-started.md` or `phoenix-walkthrough.md` against a keyed Meilisearch gets a working filtered and sorted search, and Scrypath's status, failed-work and reconcile calls tell the truth about the Oban queue and about long task histories.
**Verified:** 2026-12-01T19:33:00Z
**Status:** passed
**Re-verification:** Yes, after the preview route was run and the maintainer decided the review findings

## Verdict

The goal is achieved in code and in the published package. All 7 roadmap success criteria and all 8 PATH requirements hold, checked against the code at the repository head (identical to `origin/main` and to the 0.4.0 release commit outside `.planning/`), against a keyed production-mode Meilisearch 1.15 that this verification started itself, and against the real 0.4.0 package from Hex.

The status is `passed`: no must-have is failed and nothing automatable is left. The last open item, the PATH-02 harness-closure prohibition, now has a test (`test/release/guide_harness_contract_test.exs`, commits 0a769c12 and 159ff25e). The gap from the first report (the preview route) is closed by evidence.

The code review's critical findings are real. I reproduced all three. None makes a roadmap criterion or requirement fail as it is recorded, but two put older or partial data live through ScrypathOps, and the published text does not warn about them. The maintainer has since routed them (see Re-verification).

## Goal Achievement

### Observable Truths

Sources: the 7 roadmap success criteria (R1 to R7), then the plan `must_haves` grouped by decision (plans 01 to 05). The decisions D-54 to D-56 made during execution amend plans 04 and 05 and are applied.

| # | Truth | Status | Evidence |
|---|-------|--------|----------|
| 1 | R1: each defect has a test that fails on current code, committed before its fix, run against a keyed server where it touches one | VERIFIED | I extracted each red commit (`e1d82469`, `9fcb5b03`, `9d8c20ae`, `a3a687ad`, plus `a5a979d4` for the race) and reran its tests against my keyed server. Counts match 199-REPRO.md exactly: 239 tests / 56 failures, 87 / 47, 108 / 29, 123 / 32. Failures are adopter-visible (HTTP 401, `changeset/2 undefined`, `task_history_truncated`, `index_already_exists`). Every red commit is an ancestor of its fix commit and of the PR head `ac21717a`, which GitHub keeps as `refs/pull/200/head`. Red commits are test-only plus the curated-list entries. Guards and absent features are labeled and not counted. |
| 2 | R2: live keyed test runs the golden path as written; siblings covered; planted failure fails it | VERIFIED | `test/scrypath/guide_path_live_test.exs` passed 10/10 on my server (ordered ids `[4, 1, 2]`, one draft excluded; settings step removed gives HTTP 400 `invalid_search_filter`; `:status` out of fields gives zero hits; `:inserted_at` out gives wrong order; scoped key with the 8 documented actions works). Siblings: `test/release/guide_path_contract_test.exs` passed, and I mutated three sibling guides in a scratch copy (drop `:inserted_at`, drop the settings link, sort by id): each made the contract fail. |
| 3 | R3: declared `sortable:` sent, explicit kept, set-aware drift, upgrade note | VERIFIED | `settings.ex` `merge_declared_sortable_attributes`, `compute_drift` with the five set keys; `settings_test` and live "server-ordered settings" pass. I confirmed the server really reorders `sortableAttributes` and `stopWords` but keeps `filterableAttributes` order, which is why only the five keys are sets. Upgrade note: `guides/relevance-tuning.md` "Upgrading from 0.3.21 or earlier" (next apply or reindex, explicit entries kept). |
| 4 | R4: discarded upsert job returned with no inspector; no running instance gives not observed; explicit inspector unchanged | VERIFIED | `test/scrypath/oban/inspect_test.exs` (real Oban Lite, jobs enqueued by Scrypath itself) and `inspect_postgres_test.exs` (prefix, repo guard) pass: 27 and 5 tests. On the red commit the discarded-job test fails. Mutation: making `read_table` return an observed empty queue without reading fails 24 of 27. |
| 5 | R5: 1,200 succeeded + 1 older failure: ok, failure included, partial flagged; empty never from partial; five leads recorded | VERIFIED | `live_operator_verification_test` (7 tests) passes, including the scoped-key case. `Tasks.read_history/3` reads four windows in a pinned order; `status.backend` and the detailed failed-work result carry `truncated?` and `truncated_lists`. Mutations that stop naming a cut list fail the status and failed-work tests. L1 to L5 each have a disposition in 199-FINDINGS.md, all fixed with red-first tests. The plain list carries no flag, as decided. |
| 6 | R6: second attribute ending in `id` syncs; non-`id` `document_id` keeps two records; upgrade note | VERIFIED | `reindex_live_test` "fresh install" (5 tests) passes live; every upsert path reaches `Client.upsert_documents`, which sends `primaryKey` (`Meilisearch.Operations` sets `document_id_field`). Upgrade note in `guides/drift-recovery.md` and CHANGELOG ("rejects writes with `index_primary_key_already_exists`"). |
| 7 | R7: first reindex with no live index, second reindex, newer prepared index not deleted, planted newer leftover refused, old prepared index not offered | VERIFIED, with caveat | `reindex_live_test` and `reindex_test` pass; refusals and the claim race hold (`a5a979d4` fails both race tests, the claim version passes). Mutations that always say "not newer", delete any target name, or drop the screen block each fail tests. Caveat: "not offered for promotion over newer data" is implemented as D-34's index-age rule. Three cases the rule does not cover are reproduced below (CR-01, CR-02, WR-01). |
| 8 | `apply_settings/2` contract (D-03, D-07) | VERIFIED | `lib/scrypath.ex`: reads the index, creates on 404 keyed on `document_id`, waits, 60,000 ms default only when no source sets `inline_timeout` (`Config.put_unless_configured/3`), errors pass through. `apply_settings_test` (10) and live reruns pass; a rerun makes no second `indexCreation`. |
| 9 | Release command shape runs in a `--no-start` subprocess (D-08) | VERIFIED | Live test "release eval shape" passes; `guide_release_eval.exs` asserts `:scrypath`, `:req`, `:finch` are stopped first. A real release was not built, and the findings note says so. |
| 10 | Config fence key line and scoped key (D-09) | VERIFIED | Fence has `meilisearch_api_key: System.get_env("SCRYPATH_MEILISEARCH_API_KEY")`; guide lists the 8 actions; the scoped-key live test uses exactly those and a 403 control on `/keys`. |
| 11 | Schema and context fences identical, compile clean, siblings link, README (D-10, D-11, D-13) | VERIFIED | Offline contract passes (27 tests) and fails under mutation. I read all three guides. |
| 12 | Golden path order and copy (D-12) | VERIFIED | Read `guides/golden-path.md`: Dependencies, Meilisearch, config, schema, context, Apply index settings, Publish and search (one `page:` block), error table, next steps. |
| 13 | Web examples and Phoenix example (D-13, D-14) | VERIFIED | Fences handle a missing `q`, sort `desc: :inserted_at`, no preload; the Phoenix example `Post` projects `:inserted_at`. Runtime inside a Phoenix app is recorded as unverified in 199-FINDINGS.md (see Residual risks). |
| 14 | Sortable union, set drift, contract drift from the resolved wire (D-15 to D-17) | VERIFIED | Code read; `index_contract_drift.ex` uses `Settings.resolve/2`; the fixtures workaround is deleted (diff); mutation of "send an empty sortable key" fails 4 settings tests. |
| 15 | Settings diff message and task-name guard (D-38) | VERIFIED | `scrypath.settings.diff.ex` names `Scrypath.apply_settings/2` and `guides/drift-recovery.md`; `mix_task_reference_contract_test` passes. |
| 16 | Integration-list guard (D-44) | VERIFIED | `integration_list_contract_test` passes; all six live files and both Postgres files are in the curated lists and ran in hosted CI. |
| 17 | Upgrade section in `relevance-tuning.md` (D-48) | VERIFIED | Present; says 0.4.0 or later and `indexes.get`. |
| 18 | Queue reader precedence, engines, SQL scope, bounds (D-18 to D-22) | VERIFIED | `inspect.ex` read: inspector, then job list, then table; Basic and Lite only; `Oban.config` rescued; one query per state, 501 fetch, completed window 100,000, 2 s and 5 s. Postgres test proves prefix and repo. |
| 19 | Not observed vs error; plain list rule; D-01 fields (D-23, D-01, D-02) | VERIFIED | `operator.ex` returns `{:oban_queue_not_observed, reason}` for the plain list in `:oban` mode; `failed_sync_work_inspection.ex` has `backend:` and `queue:` defaults; `Status` has the new keys. |
| 20 | Safe fields, no leaks, no atoms, no telemetry (D-24) | VERIFIED | Allowlist of 8 args keys, first error line only; zero `String.to_atom` and zero telemetry calls in `inspect.ex`. Mutations (unfiltered args, full error text) each fail a test. |
| 21 | Mix output for the queue (D-25) | VERIFIED | `operator_task.ex`: `Queue observed: no (reason)`, unknown counts, `500+`, `queue` JSON object, readable read-failed message; `operator_tasks_test` passes. |
| 22 | Real Lite instance, Postgres file listed, no optional deps, docs claims (D-26) | VERIFIED | `mix verify.no_optional_deps` passed locally; `inspect_postgres_test` is in `@postgres_tests`; guides say "no failed jobs found in `oban_jobs` at read time", pruner, and that Mix tasks start queue consumers. |
| 23 | Retry by id (D-37) | VERIFIED | `find_failed_work!/3` takes the single retryable row, first match when none, raises when two; tests in both orders. |
| 24 | Queue wording on screens (D-33) | VERIFIED | I ran the ScrypathOps promotion, sync drift, posture, control room, failed sync, copy rules and fixtures tests locally: 306 tests, 0 failures (9 of 10 runs; see Info). Hosted `ops-ui` passed on `51fbde34`. |
| 25 | Four windows, pinned order, per-status limit, no `indexSwap` (D-27, D-28) | VERIFIED | `tasks.ex` `@windows`, `@index_types` without `indexSwap`; the ordering test passes. |
| 26 | Partial flags, invariant, retired error (D-29, D-01) | VERIFIED | `grep task_history_truncated` finds only the upgrade note text. |
| 27 | Hidden history is an error (D-30) | VERIFIED | `ensure_visible/3`; live scoped-key test passes; mutation to `:ok` fails 2 tests. |
| 28 | Mix history wording (D-31) | VERIFIED | `Backend history: complete` or `partial (read the newest N tasks of each status)`, `N+` counts, `backend` JSON object. |
| 29 | Fixtures and screens for history (D-32, D-33) | VERIFIED | Fixtures fake honors `statuses`; `logistify_long_history` and `logistify_unreadable_backend` scenarios; fixtures tests pass; `posture.history_not_visible` is in `copy_rules.json`. |
| 30 | Primary key on every write (D-40, D-05) | VERIFIED | See R6. Adopter request params are joined, not dropped (`join_params/2`). |
| 31 | First managed reindex creates the live index (D-41) | VERIFIED | `Reindex.create_missing_live/5` only when `cutover?`; live test passes. |
| 32 | Leftover deletion through a claim; race guard; refusals (D-04, D-39, D-52) | VERIFIED | `reindex.ex` `remove_older_leftover` and `delete_through_claim` read; only the default `<live>__reindex` name, live present before the run, parsed timestamps not newer. Race evidence reproduced on `a5a979d4`. |
| 33 | Reconcile by index age, incarnation-scoped task state, no reindex offered (D-34 to D-36) | VERIFIED | `reconcile.ex` `index_ages/3`, `since?/2`, `recommended_actions/4`; live "cutover by index age" passes. The operator guide example no longer suggests `--action reindex`, but see CR-03 for what replaced it. |
| 34 | Promotion blocks and copy (D-34, D-54, D-55) | VERIFIED | `promotion_eligibility.ex` clauses in the stated order; unsupported engine warns via `queue_not_checked?/1`; copy surfaces listed in `copy_rules.json`. Mutations (age block removed, unread-queue block removed) fail 5 and 2 tests. |
| 35 | Findings dispositions and deferred ideas recorded (D-42) | VERIFIED | 199-FINDINGS.md has L1 to L5, U1, U2, D-35, N1 to N25, maintainer answers, deferred table. The failed-rebuild case and the queued-swap case are not in it (see CR-01, CR-02). |
| 36 | Release notes draft and upgrade notes in guides and CHANGELOG (D-47, D-48) | VERIFIED | PR #200 body: each override marker once, `Release-As: 0.4.0` last in the block, no internal id; CHANGELOG 0.4.0 has "### Upgrade notes". The pre-existing `[Unreleased]` heading at line 259 is older than this phase. |
| 37 | Full local mirror before the push, recorded with `lanes_sha` (D-49) | VERIFIED | 199-RELEASE.md lists 16 lanes with results and skips and reasons; `lanes_sha e5d14b5e`; `git diff` from it to the PR head `ac21717a` lists only `.planning/` paths; the PR head tree equals the squash merge tree. |
| 38 | Rendered catalog review before the push (D-33) | VERIFIED | 84 captures exist under the ignored review directory (32 catalog, 52 test-rendered), gaps listed, findings N14 to N24 ranked; labeled in-thread critique with no approval claimed. |
| 39 | Retained preview refreshed to merged main, web service recreated, `ui:preflight` then `ui:review` run (199-05) | VERIFIED (re-verified) | 199-RELEASE.md (commit 60af6b22): checkout fast-forwarded to `88f9e4c1`, storybook restarted on it, only the web container recreated with the seed-disabled override, row counts equal at 19:42, 19:47 and 19:51 (19, 3, 8, 21, 10, 3, 3), `ui:preflight` exit 0, `ui:review` 72 of 72 captures, 0 mechanical findings, no page errors. WINDOWS.md entry 2 is `fixed`. Limits stated in the record: design review is still pending (no baseline updated), only part of the 72 images were opened by eye, Axe unknowns were kept as unknowns, and it is in-thread critique with no independent or maintainer approval. Findings N26 to N29 are low or medium and none blocks a task. These limits match what the plan asked for (a recorded run, not an approval), so the must-have is met. |
| 40 | One PR, squash-merged on green required checks (D-46, D-47) | VERIFIED | PR #200 merged 16:16:11Z at head `ac21717a`; required checks on that head passed per 199-RELEASE.md; title matches. |
| 41 | Release PR read 0.4.0 with install lines and notes (D-47, D-48) | VERIFIED | `mix.exs` version 0.4.0 (the only dependency-file change); install lines `~> 0.4` in README and three guides; CHANGELOG heading and notes. |
| 42 | Published only after the recorded yes; release verification; keyed Hex smoke; HexDocs (D-50, FLOW-01) | VERIFIED (consent flagged) | Hex lists 0.4.0, docs present, checksum `d09af38e...` matches the record. I ran `199-hex-smoke.exs` with `SMOKE_SCRYPATH=0.4.0` against my keyed server: golden path read from the installed package returns `[4, 1, 2]`, `sync_status: ok`; a wrong key exits non-zero. HexDocs page shows "Apply index settings". Decision commit 12:45:53 local precedes the merge at 12:46:09 local. The consent itself is attested only by the record (see human verification). |
| 43 | Hygiene: protected files, home paths, worktrees, dependencies, plan count (FLOW-02, FLOW-03) | VERIFIED | No phase commit touches `.planning/config.json`, `.planning/state.json` or `.impeccable/config.json` (they remain uncommitted edits). 0 added lines or commit messages hold a home path or the account name. `git worktree list` shows only the main checkout and the retained preview worktree. `mix.exs` differs only in `@version`; `mix.lock` unchanged. 5 plans; the milestone total of about 8 was accepted in D-53. |

**Score:** 43/43 truths verified (0 present-but-behavior-unverified). First report: 42/43.

### Deferred Items

None. The preview gap and the review findings are not covered by a later phase's roadmap text. Finding F3 (swap tasks invisible) is SWAP-01 in the v2 requirements, which is not a later phase of this milestone.

### Required Artifacts

`verify.artifacts` on all five plans: 30 of 30 pass (plan 01: 9, 02: 5, 03: 5, 04: 9, 05: 2). Levels 2 and 3 were checked by reading the files and by the tests above; none is a stub or orphan.

### Key Link Verification

`verify.key-links` on all five plans: 17 of 17 verified. Wiring was also confirmed in the code paths: `apply_settings` to `ensure_live_index` to `Client.get_index`; `Status`, `FailedWork` and `Retrieval` to `Inspect.read` and `Tasks.read_history`; `Reindex` to `IndexManagement.not_newer?`; `Reconcile` to `Meilisearch.get_index`; `PromotionEligibility` to the reconcile report; ScrypathOps failed-sync and sync-drift screens to the detailed `failed_sync_work` call.

### Data-Flow Trace (Level 4)

| Artifact | Data Variable | Source | Produces Real Data | Status |
| -------- | ------------- | ------ | ------------------ | ------ |
| `Status.queue` | `read.jobs`, `observed?` | `Oban.Repo.all` on the running instance | Yes (real Lite and Postgres in tests) | FLOWING |
| `Status.backend`, `FailedWork` rows | `history.tasks`, `cut_windows` | `GET /tasks` per status window | Yes (live, 1,200 tasks) | FLOWING |
| `Reconcile.reindex` | index `createdAt`, task list | `GET /indexes/:uid`, `GET /tasks` | Yes (live) | FLOWING |
| ScrypathOps screens | `reconcile`, `drift`, `failed_sync_work` results | `Scrypath.*` calls | Yes; storybook stories use fixtures by design | FLOWING |
| Golden path search | `result.records` | `Scrypath.search` to Meilisearch, hydrated from the repo | Yes (ids `[4, 1, 2]`) | FLOWING |

### Behavioral Spot-Checks

All run by this verification against a task-scoped, keyed, production-mode Meilisearch 1.15 (`p199v-meili`, unauthenticated request got 401) and a throwaway Postgres 16 (`p199v-pg`), both removed afterwards.

| Behavior | Command | Result | Status |
| -------- | ------- | ------ | ------ |
| All live Meilisearch suites | `mix verify.meilisearch_smoke` | 6, 7, 1, 1, 10, 10 tests, 0 failures | PASS |
| Postgres suites | `mix verify.postgres` | 1 property + 15 tests; 5 tests, 0 failures | PASS |
| Phase unit and contract tests | `mix test` on settings, tasks, operator, oban, reindex, mix tasks, apply_settings | 453 tests, 0 failures (5 excluded) | PASS |
| Release and docs contracts | `mix test test/release test/scrypath/docs_contract_test.exs test/scrypath/readme_contract_test.exs` | 289 tests, 0 failures | PASS |
| No optional Oban | `mix verify.no_optional_deps` | pass | PASS |
| ScrypathOps promotion, screens, copy rules, fixtures | `PGPORT=5499 mix test` on 8 files | 306 tests, 0 failures in 9 of 10 runs | PASS (see Info) |
| Red commits fail | four extracted red trees plus `a5a979d4` | counts equal 199-REPRO.md | PASS |
| Published 0.4.0 golden path | `199-hex-smoke.exs`, `SMOKE_SCRYPATH=0.4.0` | ids `[4, 1, 2]`, `sync_status: ok`; wrong key fails | PASS |
| Prohibition tests are not vacuous | 12 mutations in a scratch copy | each caught by at least one test | PASS |
| Hosted CI | run 46707004258 on `51fbde34`, and checks on `88f9e4c1` | required jobs green, including `backend` naming all live files; `deep-quality` (advisory) red | PASS |

### Probe Execution

No probes declared by the plans and none exist under `scripts/*/tests/`. Skipped.

### Requirements Coverage

Every ID in the plans and in the roadmap is accounted for; REQUIREMENTS.md maps no other ID to this phase (no orphans).

| Requirement | Source Plans | Description | Status | Evidence |
| ----------- | ------------ | ----------- | ------ | -------- |
| PATH-01 | 01 to 05 | Defects reproduced by a failing test first | SATISFIED | R1; independent reruns |
| PATH-02 | 01 | Golden path and siblings work against a keyed server, with a settings step | SATISFIED | R2, truths 8 to 13 |
| PATH-03 | 01 | Declared `sortable:` sent; set comparison; upgrade note | SATISFIED | R3 |
| PATH-04 | 02 | Oban status and failed work read `oban_jobs` or say not observed | SATISFIED | R4 |
| PATH-05 | 03 | Calls succeed past 1,000 tasks and flag partial history | SATISFIED | R5 |
| PATH-06 | 01 to 04 | Leads checked, recorded, fixed if small | SATISFIED | L1 to L5 in 199-FINDINGS.md |
| PATH-07 | 04 | `document_id` sent as primary key | SATISFIED | R6 |
| PATH-08 | 04 | Managed reindex works fresh and a second time | SATISFIED | R7 (see CR-02, WR-01 caveats) |
| FLOW-01 | 05 | No release without the maintainer's yes | SATISFIED on the record | truth 42; consent flagged for confirmation |
| FLOW-02 | 01, 04, 05 | No unapproved API or dependency; plan cap | SATISFIED | `apply_settings/2` approved (D-03); helpers `@doc false`; `mix.lock` unchanged; D-53 |
| FLOW-03 | 01 to 05 | Protected files unstaged; lanes before push; keyed tests | SATISFIED | truths 37, 43 |
| FLOW-04 | 05 | Milestone-end review after Phase 201 | NOT YET DUE | standing rule; the plan only records the changed screens for it |

### Anti-Patterns Found

No `TBD`, `FIXME`, `XXX`, `TODO`, `HACK` or `PLACEHOLDER` marker was added in any changed file, no test was skipped or disabled, and no test is circular (the applied side of drift tests is written by hand as the server returns it). `inspect.ex` has no `String.to_atom`. Hardcoded empties seen in the changed files are initial struct defaults that are overwritten by reads. The review's findings are below, because they are the only anti-pattern class that matters here.

### Test Quality Audit

| Test File | Linked Req | Active | Skipped | Circular | Assertion Level | Verdict |
|-----------|-----------|--------|---------|----------|-----------------|---------|
| `guide_path_live_test.exs` | PATH-02, 03 | 10 | 0 | No | Behavioral (ordered ids against a keyed server) | Good |
| `live_operator_verification_test.exs` | PATH-05 | 7 | 0 | No | Behavioral (1,200 tasks, scoped key) | Good |
| `oban/inspect_test.exs`, `inspect_postgres_test.exs` | PATH-04 | 27, 5 | 0 | No | Behavioral (real Oban) | Good |
| `reindex_live_test.exs`, `reindex_test.exs` | PATH-07, 08 | 10, 41 | 0 | No | Behavioral; race proven against the plain version | Good |
| `settings_test.exs`, `index_contract_drift_test.exs` | PATH-03 | 59, n/a | 0 | No | Value | Good |

Disabled tests on requirements: 0. Circular patterns: 0. Insufficient assertions: 0.

### Decision Coverage

The tool reported `could-not-parse` (53 decisions seen, 0 matched) because the bullets for D-54, D-55 and D-56 do not use the `D-NN: text` shape. It is non-blocking and does not change the status. I checked by hand instead: D-01 to D-53 appear in the shipped code, tests, guides and records as listed in the truths above, and D-54 (unread-queue block), D-55 (unsupported engine warns) and D-56 (guides and release notes say to use a key whose index list is `*`) are in `promotion_eligibility.ex`, `sync_drift_live.ex`, `guides/drift-recovery.md` and CHANGELOG.

## Judgement on the code review (199-REVIEW.md)

Question asked: does any finding mean a phase goal or requirement is not met? Short answer: no recorded criterion fails, but CR-01 and CR-02 reach the edge of criterion 7 and the published text does not cover them. I reproduced each against the keyed server with throwaway probes (no source changed).

| Finding | Reproduced | What I saw | Effect on the goal and requirements |
|---|---|---|---|
| CR-01 queued swap invisible | Yes | With a swap queued behind unrelated work, reconcile still reads `cutover: :not_started` and eligibility is `:eligible`. A second swap was accepted. After both ran, live held the 5 old documents and the prepared index the 9 new ones. | Not a failure of R7 as defined by D-34 (the age rule is correct once a swap is processed). It is finding F3 / SWAP-01, deferred to v2. Overclaim: CHANGELOG says the age rule "no longer lets it promote old data back"; true except while a swap is queued. Note `Reconcile`'s pending-cutover branches are dead against a real server (IN-01). |
| CR-02 failed rebuild offered | Yes | After `reindex/2` returned `{:error, ...}`, the prepared index held 0 documents against 50 live, reconcile read `task_state: :completed`, `cutover: :not_started`, and `PromotionEligibility` returned `:eligible`. | Not a regression (same before the phase) and not named in CONTEXT's deferred list; discussion note E-08b inferred it and did not run it. The advice shipped ("Promote only after your reindex call has returned") is satisfied by a call that returned an error. This is the strongest candidate for a 0.4.1 fix or a guide warning. |
| CR-03 backfill action raises | Yes | Reconcile report recommends `backfill`; `mix scrypath.reconcile ... --action backfill` (the command this phase put in `guides/operator-mix-tasks.md`) raises `ArgumentError: unknown options [...]`. | The code defect predates the phase (same recovery path), but this phase replaced one unusable example (`--action reindex`) with another. Not a roadmap criterion. |
| WR-01 fresh install deletes the prepared index | Yes | `reindex(cutover?: false)` on a fresh install, then the documented `apply_settings/2`: reconcile says cutover completed, promotion blocked, and the next `reindex/2` deleted the 20-document build. | Within the literal PATH-08 rule (deletes only when not newer than live). The screen sentence "holds the previous data" is false here. Data is rebuildable. |
| WR-02 retry drops the job's URL | Reasoned | Not rerun by me; the reviewer ran it with an inspector. `meilisearch_url` is persisted in job args and not compared. | Edge: only apps that choose the server per call. |
| WR-03, WR-04, IN-01 to IN-04 | Read | Quality and honesty gaps (no log on a failed claim, `reindex/2` has no `@doc` although it deletes indexes, dead branches, a drift sentence). | None blocks. WR-04 matters for adopters reading HexDocs. |

The review's disposition file lists all 11 as `open`; none has been triaged.

## Human Verification Required

None. Recorded maintainer-only exception, not a verification item: the release yes for PR #201. The maintainer typed "publish" in the main session before the merge, and the orchestrator that received it recorded it; no automation can confirm it. Timing is consistent (decision commit 17:45:53Z, merge 17:46:09Z).

**Harness closure (PATH-02), resolved.** The new test passes on the real harness (9 tests, 0 failures). I planted two injections in a scratch copy of `test/scrypath/guide_path_live_test.exs` (an extra `Application.put_env` with an API key, and an extra `put_in` of the key into the defaults); each made the test fail (9 tests, 1 failure). The scratch copy is removed and the real file is untouched.

## Gaps Summary

No gaps. The first report's gap (preview route on merged main) is closed: see truth 39. I checked 199-RELEASE.md, 199-FINDINGS.md N26 to N29 and the WINDOWS.md ledger directly. The "yes, start it" came from the maintainer in the main session; the record also corrects the first attempt's prediction that the pruner would delete the 3 discarded jobs (it did not; row counts stayed equal). The override block from the first report is not needed and was not applied.

## Re-verification (what changed since the first report)

- **Preview route:** FAILED to VERIFIED, as above. Score 42/43 to 43/43.
- **Release consent (FLOW-01):** the orchestrator, who received the maintainer's "publish" before PR #201 merged, records it. It is the one item no automation can confirm, so it is an accepted maintainer-only exception, not an open question. Timing evidence (decision commit 17:45:53Z, merge 17:46:09Z) is consistent.
- **Harness closure (PATH-02):** now automated and shown to bite (see Human Verification Required). Status moves from human_needed to passed.
- **Criterion 7:** D-34's index-age rule stands as the verified meaning. CR-01 (queued swap) and CR-02 (failed rebuild), reproduced by me, and WR-01 are known and routed: 199.1 corrects guides, CHANGELOG, help text and screen advice; code for queued-swap detection and a failed-reindex guard is deferred to later design. The CHANGELOG sentence "no longer lets it promote old data back" overclaims while a swap is queued; 199.1 corrects it. Until then it is a known overclaim in the published 0.4.0 notes.
- **Review findings** (all still `open` in 199-REVIEW-DISPOSITION.md, 11 of 11, none triaged there). What each touches:
  - CR-01: no requirement fails; touches the broader wording of criterion 7 and SWAP-01 (v2). 199.1 text fix.
  - CR-02: no requirement fails; touches the same wording and PATH-08's "works" claim only in the failed-run case. 199.1 text fix; code deferred.
  - CR-03: no requirement or criterion; documentation defect added by this phase (D-36 example). 199.1 code fix.
  - WR-01: within PATH-08's literal rule (deletes only when not newer); false screen sentence. 199.1 text fix.
  - WR-02, WR-03, WR-04, IN-01 to IN-04: no requirement or criterion; untriaged, so they stay open until the maintainer or 199.1 triages them. WR-04 (missing `@doc` on `reindex/2`) is the one adopters will notice.
- **Fingerprint:** regenerated through the CLI; the covered inputs are unchanged, so the digest is the same.

### What hosted CI does and does not cover

It covers: `core`, `package`, `repository-contracts`, `backend` (all six keyed live files and both Postgres files, run on `51fbde34`), `ecommerce-mounted` (passed, near its time limit), `ops-ui` and the four compatibility cells on the release commit, and the same checks green on `88f9e4c1`. It does not cover: `deep-quality` (advisory, red on dependency advisories), Oban Pro or MySQL engines, Meilisearch other than 1.15, the controller and LiveView fences inside a real Phoenix app, a built release (only the `--no-start` command shape), or any browser look at the changed ScrypathOps states.

### Residual risks (recorded by the phase, not blocking)

- Web example fences are parsed and checked, never run in a Phoenix app; the same `search_posts` call is run live. Phase 200's walk is the planned check.
- The sibling guides carry the schema, context and a link, but no config fence or key (decision D-13). An adopter reading only a sibling reaches the key setup through the golden path link. The walk will show whether that works.
- Info: in my first local run of the 8 ScrypathOps test files one test failed (cold start; I did not capture which). Nine more runs, with different seeds, passed 306 of 306.

## Re-verification 2026-12-09 (after Phase 199.1 and release 0.4.1)

**Verified at commit:** `2e62c59197e4a811a385cddafd61047cece2a5b6` on `main`. **Status:** passed, 43/43 still hold, no regression found. The fingerprint was regenerated because covered sources changed in 199.1.

**What 199.1 changed in covered files** (`git diff f43f2491..HEAD`, 20 files): `lib/mix/tasks/scrypath.reconcile.ex` (backfill takes `--repo` and `--batch-size`), `lib/scrypath/cli/operator_task.ex` (`batch_size!/1`, `require_repo!/1`, `backfill_opts/2`), `lib/scrypath.ex` (`@doc` on `reindex/2` only; the diff adds no `def`), five guides, ScrypathOps `help_live.ex` and `sync_drift_live.ex` copy, `mix.exs` `@version` 0.3.21 to 0.4.1 (the only dependency-file change), the `~> 0.4` install lines, and new or extended tests. No change touches settings, tasks history, Oban inspection, reindex or reconcile logic.

**Criteria rechecked on this head**

| Criterion | Result |
|---|---|
| R1 red-first tests | Unchanged history; red commits are ancestors of this head. Not rerun (199 reran them; no covered logic changed). |
| R2 golden path live and siblings | `guide_path_contract_test` and `guide_harness_contract_test` pass. The keyed live test (10 tests) is carried by the 199.1 `verify.backend` lane (keyed, all live files named) and the published 0.4.0 and 0.4.1 smoke runs; the only golden-path guide change is `~> 0.3` to `~> 0.4`. Not rerun here, by instruction. |
| R3 sortable and set drift | `settings_test` passes. |
| R4 Oban queue truth | `test/scrypath/oban` passes (inspect, Postgres file excluded without a database). |
| R5 long task history | Operator tests pass; `live_operator_verification_test` gained a backfill test and keeps its seven tests in the keyed lane. `task_history_truncated` is still absent from `lib`. |
| R6 primary key | Code unchanged; `reindex_test` passes. |
| R7 reindex by index age | `reindex_test` and the operator reconcile tests pass; `lib/scrypath.ex` gained documentation only. |
| Docs and release contracts | `docs_contract`, `phase99_contract`, `readme_contract`, `mix_task_reference_contract`, `promotion_advice_contract`, `integration_list_contract` pass. |

Command run: `mix test` over settings, apply_settings, oban, operator, mix_tasks, reindex, the two guide contracts, the promotion-advice and integration-list contracts: **400 tests, 0 failures (5 excluded)**; then four docs and mix-task contract files: **114 tests, 0 failures**.

**Effect of 199.1 on the open review items.** CR-03 (backfill raises) is now fixed in code and covered by a guide-built live test; WR-04 (`reindex/2` without `@doc`) is fixed. The CHANGELOG 0.4.0 overclaim is reworded, and the Help and Sync screens carry the `cutover?: false` advice, banned-phrase tested. 199-REVIEW-DISPOSITION.md already marks CR-03 and WR-04 `fixed`.

**Recorded deferrals, not gaps:** CR-01 and CR-02 (SWAP-01, PROMO-01), WR-01, N31, N32, N15. WR-02, WR-03 and IN-01 to IN-04 stay open and untriaged, with no effect on a criterion.

**Not rerun, and why:** ScrypathOps screen tests (need Postgres; 199.1-RELEASE.md rows 3 and 16 record them green on `7266bae5`, and hosted required checks passed on the merge), keyed live suites and Docker lanes (by instruction; cited above), and the red-commit reruns.

**Gaps:** none. **Human verification:** none.

---

_Verified: 2026-12-01T20:40:00Z; re-verified 2026-12-09 at 2e62c591_
_Verifier: Claude (gsd-verifier)_
