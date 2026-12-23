---
gsd_state_version: "1.0"
milestone: v1.50
milestone_name: Adopter-ready
current_phase: 201
current_phase_name: Testing guide
status: awaiting milestone-end review
stopped_at: Milestone-end review fixes shipped (PRs #236 and #238 merged); awaiting the maintainer's look at the preview and storybook before the audit, complete and cleanup
last_updated: "2026-12-22T00:00:00.000Z"
last_activity: 2026-12-22
last_activity_desc: Shell quick controls moved into navigation; milestone-end review waiting on the maintainer
state_head: a0052d9272e61893ec444fd50768e17036e84f16
progress:
  total_phases: 4
  completed_phases: 4
  total_plans: 8
  completed_plans: 8
  percent: 100
---

# Project State

## Project Reference

See [PROJECT](PROJECT.md), updated 2026-11-25.

**Core value:** Make search indexing feel native to Ecto and ergonomic for Phoenix teams without hiding the operational realities of keeping search in sync.
**Current focus:** v1.50 Adopter-ready; Phase 199 is complete and released as 0.4.0. Phase 199.1 (correct the promotion advice, fix the backfill command) is next, for release 0.4.1 on the maintainer's yes; Phase 200 waits for it.

## Current Position

Phase: 201 — Testing guide
Plan: 201-02 executed (both plans of the phase done); phase verified passed
Status: awaiting milestone-end review
Last activity: 2026-12-23 — the shell's quick controls moved into navigation (PR #238); the milestone-end review waits on the maintainer

Progress: [██████████] 100%

## Performance Metrics

**v1.46 plans:** 16 across Phases 186 (3), 187 (11) and 188 (2).
**v1.47 plans:** 8 done (188.1: 1, 189: 3, 190: 2, 191: 2).
**v1.48 plans:** 6 done (192: 4, 193: 2).
**v1.50 plans:** about 8 expected (199: 5, 200: 1, 201: about 2); the maintainer accepted passing the re-ask line of 7 on 2026-11-30 (D-53).
**Per-Plan Metrics:**

| Plan | Duration | Tasks | Files |
|------|----------|-------|-------|
| Phase 195 P01 | 12 min | 3 tasks | 16 files |
| Phase 195 P02 | 13 min | 3 tasks | 17 files |
| Phase 195 P03 | 95min | 3 tasks | 4 files |
| Phase 196 P01 | 7 min | 2 tasks | 14 files |
| Phase 196 P02 | 12 min | 3 tasks | 14 files |
| Phase 196 P03 | 24 min | 3 tasks | 41 files |
| Phase 196 P04 | 24 min | 3 tasks | 15 files |
| Phase 196 P05 | 130 min | 3 tasks | 16 files |
| Phase 197 P01 | 31 min | 3 tasks | 14 files |
| Phase 197 P02 | 15 min | 2 tasks | 14 files |
| Phase 197 P03 | 21m | 3 tasks | 16 files |
| Phase 197 P04 | 24m | 3 tasks | 15 files |
| Phase 199 P01 | 45 min | 4 tasks | 36 files |
| Phase 199 P02 | 55 min | 4 tasks | 35 files |
| Phase 199 P03 | 59 min | 3 tasks | 44 files |
| Phase 199 P04 | 48 min | 4 tasks | 45 files |
| Phase 199 P05 | 180 min | 3 tasks | 16 files |

## Accumulated Context

### Decisions

Full decision log lives in PROJECT.md, [V1.46-PREP.md](research/brand-and-catalog/V1.46-PREP.md) and the [v1.47 prep notes](research/v1.47-prep/). Standing decisions:

- v1.50 Phase 199 discuss (2026-11-30, [199-CONTEXT.md](phases/199-documented-path-works/199-CONTEXT.md)): the maintainer approved new operator result fields and errors (the plain failed-work list always errors when the Oban queue was not read), public `Scrypath.apply_settings/2`, deleting a leftover prepared index only when no newer than live, and the added fixes PATH-07 (primary key) and PATH-08 (reindex). Release point 1 is expected to be 0.4.0. Open and not fixed in 199: promoting during a running reindex puts old data live.
- v1.50 Adopter-ready roadmap (2026-11-25, from the adopted [v1.50 synthesis](research/v1.50-prep/SYNTHESIS.md)): 199 Documented path works (PATH-01 to PATH-06; reproduce first), 200 Fresh-consumer walk (WALK-01, WALK-02), 201 Testing guide (TEST-01 to TEST-03, REL-01); cut line after 201. FLOW-01 to FLOW-04 are mapped to 199 and stand for every phase. REL-01 is one requirement met at two release points, each only on the maintainer's explicit yes: release point 1 after Phase 199 (the walk must use a published Hex package and its HexDocs, so a git or path dependency does not count; if 199 ships nothing the walk uses 0.3.21; a declined release holds Phase 200), and release point 2 inside Phase 201 before the failed walk tasks are rerun. No phase carries a UI hint: no ScrypathOps screen change is planned; a `scrypath_ops/` change still runs `mix verify.ops_ui`.
- v1.48 Discovery and onboarding (opened 2026-11-21 as recommended; [v1.48 prep notes](research/v1.48-prep/), D is the tie-breaker): 192 docs truth and README, 193 HexDocs regroup plus guards, an entry-point checkpoint (record GitHub traffic referrers and hex.pm downloads; decides 194), optional 194 website content. Cut line after 193. The catalog is v1.49 (renumbered at its opening); the earlier "catalog is v1.48, Phases 192-196" wording in v1.47 notes is superseded. Hex 0.3.20 after Phase 192 needs the maintainer's explicit yes.
- v1.49 Phase 195 (2026-11-21): storybook mounted dev/test-only and merged (PRs #171, #172). The cold `ops-ui` trigger tripped (620 s on the first main run against the 548 s line) and the maintainer chose to continue; see [GO-NO-GO.md](milestones/v1.49-milestones/v1.49-phases/195-mount-and-prove/GO-NO-GO.md). The plan's measure-then-merge order could not see the main-run cold number, so future gates should measure on the main-run cold sample after merge.
- v1.49 Phase 196 (2026-11-22): `fixtures/scrypath_fixtures` merged (PRs #174, #175, plus review fixes): three adopters, 11 scenarios, 31 recorded Meilisearch v1.15.2 payloads, a DB-free check task with 31 invariants. Hosted cost was in the noise (warm minus control -3 s; first cold main run 469 s). Findings F3 and F4 are with the maintainer ([196-FINDINGS.md](milestones/v1.49-milestones/v1.49-phases/196-fixtures-and-three-adopters/196-FINDINGS.md)). Phase 197 planning starts with the fixtures fold evaluation (still no second consumer; the measured cost does not argue for folding).
- v1.47 was the small "Brand completion" milestone: 189 website, 190 wording, 191 cleanup (done).
- GATE-02 is mapped to Phase 189 and stays a standing rule for every phase. Gate budget: 8 of 12 used at the start of v1.47; Phase 189's static contract takes row 9. `build-and-check` stays non-required (decided in the gap pass; re-open trigger in SITE-05).
- Phase 189 merges only after `build-and-check` is green on the exact PR head (checked with `gh api`), because merging deploys the site and that job is not a required check.
- Gap pass 2026-11-20 ([research/v1.47-gap-pass/](research/v1.47-gap-pass/)): the three website hexes shared with `brandbook/` join the deny set in Phase 191; the Cancel-focus assertion lives in the required-lane `operator.spec.ts`; the kickoff chore is tracked as Phase 188.1 (CI-01); the picker light-only fallback is pre-decided in SITE-02.
- Ops stays System-default for theme; light default applies to website, README and docs only. Bricolage is not shipped in ops. No type-scale reflow.
- No human UAT: every success criterion is an executable check. Hex releases need the maintainer's explicit yes. Green PRs are squash-merged without asking (standing instruction 2026-11-19, see AGENTS.md).
- [Phase 195]: Catalog route flag is read with Application.get_env at expansion, not Macro.expand of compile_env, and the guard sits outside the quote — Macro.expand of a compile_env call yields a call AST that is always truthy, which would make the guard vacuous
- [Phase 195]: Test-env catalog_routes flag is off when PHX_SERVER=true so the Docker runtime_test image never mounts /storybook — That image binds 0.0.0.0; the flag must imply a loopback bind
- [Phase 195]: Planted storybook endpoint is a full request pipeline (Plug.Parsers and render_errors), and render-all crash results carry their cause — Without a parser the query string is dropped and every plant renders the first variation with no theme; without render_errors every crash reads as a missing error view. Pinning the cause per plant keeps a mistyped route from passing as the planted failure.
- [Phase 195]: Fifth primitive story is ops_sync_status, not the form-field class; the form-field story moves to Phase 197's patterns tier — ops_field is mostly phx-hook behavior that a server-side render-all cannot exercise, so a story for it would claim more than its test proves.
- [Phase 195]: Continue with the storybook on the maintainer's choice against a tripped cold sample (not a pass): PR cold ops-ui 517 s, first main run after the merge 620 s (over the 548 s line), warm 378 s; the cold excess is mostly the lock-change root-graph cache miss, the storybook's own marginal cost is about +36 s
- [Phase 196]: Operator-only option keys live once in ScrypathFixtures.Scenario, pinned to lib/scrypath/operator.ex by an AST test — Scrypath.index_contract_drift/2 hands its options straight to Config.resolve!/1, which raises ArgumentError for operator keys, so every caller of resolve!/1 or index_contract_drift/2 passes Scenario.runtime_opts/1 while sync_status/2 and failed_sync_work/2 take the full options.
- [Phase 196]: Each fixture-check plant changes one field of the real scenario and asserts its exact problem tag beside a positive control — A plant that fails in the builder or asserts only not-ok can pass for the wrong reason; four deliberate breakages (job_index, time_order, operator key list, FixtureEnv restore) each failed only their own control.
- [Phase 196]: Plan 02: the fixtures Docker-script check is its own if block after the catalog block (the storybook regex needs a single statement), and the mounted probe asserts the .app list because the lock check is vacuous for a path dependency
- [Phase 196]: Plan 196-03: failure text enters a fixture only through a ScrypathFixtures.Failures table entry (seven entries, each with a resolving source); builders reject an inline error and the check rejects text that is not a table render
- [Phase 196]: Plan 196-03: recordings are compared by key set and value type only, never by value, so a re-record cannot fail a check for noise; re-record when the pinned image id or server version changes
- [Phase 196]: 196-04: Scenarios are built by one registry (Scenarios.builders/0); a scenario carries a .invalid meilisearch_url and AppliedSettings answers get_settings/2 by that url, so drift is real index_contract_drift/2 output over recorded settings
- [Phase 196]: 196-04: Scrypath.sync_status/2 raises ArgumentError without :backend (no error tag); wikily_missing_backend states only a posture expectation and Phase 197 screens must not call Scrypath directly in that state
- [Phase 196]: 196-05: Hostile text sits only where Meilisearch and Scrypath can carry it (invalid ids only inside their invalid_document_id echoes, markup and non-Latin text only inside one echoed document, the 511-byte id and 200-character token only as valid job document_ids) and lives in one named stress variation, Shopadelic hostile_ids — A stress string placed where the real system cannot produce it would show a state that cannot happen; the render test proves it shows as text with no script element
- [Phase 196]: 196-05: The fixtures' hosted ops-ui cost is warm 433 s against a same-hour control of 436 s (about 0 s), cold 482 s on the PR and 469 s on the first main run; the advisory 60 s fold threshold was not reached — A cold number is dominated by the BEAM cache miss (finding 26), so cost is read from warm against a same-day control; recorded as CI-EFFICIENCY finding 29
- [Phase 197]: Journey seams (Queue, JobRepo, Client) live in the journey file, not copy_stubs; Recovery verified kept (under the cut threshold)
- [Phase 197]: D1 fixed by one return_to assign in OnMount; return_to_path/1 also refuses backslash and control-character paths
- [Phase 197]: Catalog served by a dedicated endpoint and mix scrypath_ops.catalog.serve (no Repo, loopback, CATALOG_PORT, holder check); storybook font fixed in storybook.js
- [Phase 197]: health_verdict/1 renders the setup empty states too, so every story variation renders and the render-all empty-output check stays meaningful
- [Phase 197]: Search health components take the LiveView's ranked rows and never sort; every ops_time in a component falls back to the posture snapshot, never the clock
- [Phase 197]: Parity capture pins the test clock for copy surfaces and normalizes the random recovery handle; base and head are compared as canonical trees, never raw text
- [Phase 197]: The Failed sync row action is a closed retry, receipt or ineligible set that records eligibility only; the LiveView's gate still decides who may act
- [Phase 197]: failed_summary calls failed_filters so the filter form stays inside the summary section and the DOM is unchanged
- [Phase 197]: A seam test can only catch wiring faults in the LiveView, so its plants edit what the LiveView passes; the copy-rules scan reads tracked files, so stage new files before the full suite
- [Phase 197]: An unresolved recovery handle renders a closed unavailable state; RecoveryView refuses combinations the observer cannot emit and shows them as unavailable, so the page never claims an outcome its evidence does not back (D3 fixed)
- [Phase 197]: Copy lint over stories applies the copy_rules.json rows that scan all copy; surface-only rows describe one state and are not applied to unrelated stories. Jobs-tier stories count main landmarks like surface stories
- [Phase 199]: 199-01: Scrypath.apply_settings/2 added on the branch (not released); it creates a missing live index keyed on document_id and defaults to a 60 s task wait only when no source sets inline_timeout
- [Phase 199]: 199-01: IndexManagement.ensure_live_index/3 returns {:ok, :present} or the create result with its task, for 199-04 to reuse
- [Phase 199]: 199-01: plan verify commands that pair --include integration with --only describe run the whole file; leave the include off, SCRYPATH_INTEGRATION=1 already enables the tag
- [Phase 199]: 199-02: :oban status and failed work read the running Oban instance (Basic and Lite) or say the queue was not observed; the plain failed list errors when it was not read (on the branch, not released)
- [Phase 199]: 199-02: open question for the maintainer (finding N2): ScrypathOps offers promotion while the Oban queue was not read; recommended that 199-04 blocks it
- [Phase 199]: 199-03: status, failed work and reconcile read the newest tasks of each Meilisearch status; a long history is flagged as partial instead of failing, and a history the key cannot see is an error (on the branch, not released)
- [Phase 199]: 199-03: reconcile now succeeds past 1,000 tasks, so promotion is no longer blocked by that error; the branch stays unpushed until 199-04's promotion block (D-34) lands. Finding N4: a key limited to exact index names makes reconcile fail once the __reindex name has task history; documented in the guides
- [Phase 199]: 199-04: managed reindex creates a missing live index and removes an older leftover through a claim; every write names the document id as primary key (on the branch, not released)
- [Phase 199]: 199-04: reconcile decides cutover by index age and never recommends a reindex; ScrypathOps blocks promoting an index not newer than live and promotion while the Oban queue is unread
- [Phase 199]: 199-04: finding N6 (not fixed, needs a scope yes, best decided before release point 1): a key limited to specific indexes cannot read a swap task, so reindex with cutover reports an error although the swap ran; guides say to use a key whose index list is *
- [Phase 199]: 199-05: the maintainer said publish on 2026-12-01; 0.4.0 is on Hex and passed release verification and the keyed Hex smoke (release point 1 met). Starting the retained preview is unanswered, and no finding got a scope yes (N15 open)
- [Phase 199]: 199-05: FLOW-01 to FLOW-04 stay unchecked in REQUIREMENTS.md as standing rules for every phase; the FLOW-04 milestone-end review comes after Phase 201
- [Phase 199]: 199-05: hexdocs.pm now redirects, so check HexDocs pages with curl -L; the HexDocs step of verify.release_publish cannot fail (finding N25, not fixed)
- [Phase 199]: 199-05: the mounted lane is marginal against its 900 s budget; recommended 1200 s for that job in the next CI change (CI ledger finding 37), not applied
- [Milestone-end review]: A Search health row says one status word and draws one progress line through Queue, Meilisearch and Last succeeded; counts are plain text on the steps that hold waiting updates and a step with nothing waiting has none. `ops_slash_bar` is the marker primitive (filled or hollow, never a status shape). The per-source groups and the row's sync-mode label are gone; the Help sync section and `DESIGN-TOKENS.md` explain the line
- [Milestone-end review]: The shell has no top bar on a wide screen: the sidebar carries the brand, the "Go to…" command hint, the navigation and the Times and theme controls at its foot. A phone keeps one slim bar (trigger, brand, hint) and reaches the same preferences in the drawer. Each location renders its own controls with its own ids; the brand book's top-bar drawing is the phone's

### Pending Todos

- Done 2026-11-25: the flop, db_connection and phoenix advisories are patched (#188), the Meilisearch authentication fix shipped (#189, release 0.3.21), and the v1.50 prep is adopted.
- sigra 1.20.0 is retired upstream in favor of `~> 1.5.0`; moving to it is a downgrade that does not remove the cloak advisories, so it is not taken yet.
- Handed to the maintainer and not started: F1, F2, D2, F3, F4 and the review items listed in the audit. F1 and F4 are now in scope as v1.50 Phase 199 (PATH-03, PATH-05), alongside F5 (PATH-04); F2, D2 and F3 stay outside the phases.

### Blockers/Concerns

None blocking. Standing conditions (not blockers):

- `deep-quality` is an advisory red: the known cloak and cloak_ecto cause through optional sigra, plus the retired sigra 1.20.0 release, both in `scrypath_ops` only. Since 2026-12-01 the audit also reports ten `mdex` advisories in `scrypath_ops` ([CI ledger](reference/CI-EFFICIENCY.md) finding 36). The other three dependency graphs are clean. The audit stays fail-closed with no exception.
- The retained UI preview (`.planning/UI-PREVIEW.json`) records pre-squash commits; refresh to current main before the first phase that needs rendered ops evidence (expected v1.48). v1.47's checks do not need it.
- Housekeeping before v1.48 (2026-11-21): #157 fixed the axe `label-content-name-mismatch` markup (command hint and timestamp copy buttons now take their accessible name from visible text), the vacuous `operator.spec.ts` regex and two unqualified doc lines; #158 fixed the README HexDocs self-links. Dependabot #129 (axe 4.14.0, verified green locally on a merge with #157), #150 and #151 merge one at a time on green.
- Unrelated dirty `.planning/config.json` and `.planning/state.json` edits stay out of owned commits.
- v1.50 release points: the run stops after Phase 199 and inside Phase 201 for the maintainer's explicit yes to a Hex release; Phase 200 does not start until release point 1 is published and verified (or Phase 199 shipped nothing). Release point 1 was met on 2026-12-01: 0.4.0 is published and verified.
- `ecommerce-mounted (required)` is marginal against its 900 s budget and failed `main` once on 2026-12-01 with a passing browser proof ([CI ledger](reference/CI-EFFICIENCY.md) findings 34 and 37).

### Roadmap Evolution

- Phase 199.1 inserted after Phase 199: Correct the 0.4.0 promotion advice and fix the crashing reconcile backfill command (URGENT)

## Carried forward from v1.45

v1.44 and v1.45 landed on main (PRs #123, #124, #126) and `scrypath` 0.3.18 is released. The v1.45 archive keeps its `tech_debt` audit, its documented debt and the maintainer-authorized historical overrides; see [closeout](milestones/v1.45-CLOSEOUT.md) and the [audit](milestones/v1.45-MILESTONE-AUDIT.md). The old closeout cursor under `/private/tmp/scrypath-v145-closeout/` no longer exists and is not a resume target. Original 61 held-out pairs keep their recorded identities; no independent or aesthetic approval is inferred.

## Deferred Items

No new artifact acknowledgment was made. Two prior v1.44 acknowledgments remain suppressed; their unresolved meanings are retained below and in the [prior audit](milestones/v1.44-MILESTONE-AUDIT.md#closeout-disposition--2026-10-26).

| Category | Item | Status | Deferred At | Milestone |
|----------|------|--------|-------------|-----------|
| verification_gaps | Archived Phase 124 owner gate | human_needed; prior acknowledgment retained | 2026-10-26 | v1.44 |
| deferred_items | Archived Phase 173 shell-contract note | deferred; prior acknowledgment retained | 2026-10-26 | v1.44 |

Three phase-freshness overrides (182–184) were explicitly authorized for the v1.45 closeout; no audit suppression markers or original report statuses were rewritten.

Four v1.49 verification overrides were chosen by the maintainer on 2026-11-25 (195 to 197 freshness, 198 not run); no audit suppression markers or report statuses were rewritten.

## Session Continuity

Last session: 2026-12-22
Stopped at: resumed from the pause handoff, finished the Search health progress line, moved the shell's quick controls into navigation, and stopped at the milestone-end review again

Acting next: the maintainer looks at the preview (http://127.0.0.1:4002, rebuilt from merged main) and storybook (http://127.0.0.1:4013/storybook/welcome) per .planning/research/201-milestone-end-review.md, revokes the walker token, and says whether to cut a quick 0.4.3 docs release for the config/test.exs versus config/runtime.exs stub friction (N-1) or fold it into the next milestone. Then: milestone audit, complete, cleanup. Open scope items: N15, N31, N32.

Resume file: None

Work location: main checkout, branch docs/milestone-end-review-progress-line (these records go to main through the planning-only pull request); no new worktrees

## Operator Next Steps

- Look at the retained preview and storybook for the milestone-end review, then say whether 0.4.3 goes out or folds into the next milestone
