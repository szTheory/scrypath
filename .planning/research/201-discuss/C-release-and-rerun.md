# Phase 201 discuss, note C: release point 2 and the rerun

Decision point: release point 2 (0.4.2), the post-publish verification, the rerun, the milestone-end review and the plan split.
Date: 2026-12-09. Label for every walk number below: maintainer-side friction evidence, not outside-adopter evidence.
Lenses: release engineering, devops and CI, security, OSS maintainer, adopter and product, QA. Recommendation only; no plan is written here.

## Facts read (so the recommendations can be checked)

- `release-please-config.json`: `release-type: elixir`, `bump-minor-pre-major: true`, `bump-patch-for-minor-pre-major: true`. Manifest is 0.4.1.
  Before 1.0 a `feat` and a `fix` both bump the patch; only a breaking marker or `Release-As:` moves the minor. 0.4.1 itself shipped a `feat(cli)`
  line plus four `fix` lines and came out as a patch with no `Release-As`. 0.4.0 needed `Release-As: 0.4.0` only because `apply_settings/2` was new API.
- `docs:`, `chore:`, `test:` commits are hidden types. A change set made only of them opens no release PR at all. 0.4.1 got around that with a `fix:` PR
  title plus a `BEGIN_COMMIT_OVERRIDE ... END_COMMIT_OVERRIDE` block; the override lines, not the title, become the changelog bullets.
- 0.4.1 lessons (199.1-RELEASE.md): release PR opened by the bot with the right version; one hand-written commit on the release branch gave it CI
  (bot PRs get none); about 3.5 minutes from merge to a verified package; `verify.release_publish` now fails on a missing versioned HexDocs page; the
  first merge attempt by a delegated agent was denied because the yes arrived as a relayed message, and the maintainer later said "follow ur recs u can do the merge" for that release only.
- Baselines: r1 and r2, both 7/7 grader pass, ~6 minutes each, ~0.9 USD list price on subscription limits. Findings F-01..F-05 were seen in both runs;
  F-06 is an instrument limit. No task failed, so success criterion 5 ("rerun the failed walk tasks") is literally empty.
- The frozen protocol hard-codes 0.4.1 in `pins.env`, `prompt.md`, `harness/tracer.sh` (line 41), `harness/run.sh` (line 23), `harness/stub-claude.sh`,
  `grader/digest.sh` selftest strings and the text of `grader/grade.sh` t1 messages. The freeze is "the last commit that touches `protocol/`".
  `runs/selftest/RESULT.md` must carry the tree hash of the tree a walk runs on, and the model-bound smoke must pass on it (FROZEN.md).
  `check_record.sh` skips run ids `selftest`, `smoke`, `s*`, and wants an amendment that names every run whose recorded tree differs from HEAD's.

## (a) Version and release-please mechanics

**Recommend 0.4.2, as a patch, with no `Release-As:` footer.** Confidence high. Changes it: a breaking marker in any merged commit, or a lib/ API addition (then 0.5.0 needs `Release-As` and the install-line guard, per docs/releasing.md).

- PR title: `fix: add the testing guide and close the documentation gaps the fresh-consumer walk found`. The title is the same trick 0.4.1 used (a fix-type title is allowed by FLOW-01 only
  for a real fix; the documentation gaps are real defects, the guide is not, so the guide goes in as a `feat(docs)` override line, not in the title). Alternative considered: a `docs:` title.
  It is honest but fails silent: if the override block is malformed, no release PR opens and nobody notices until the check. A `fix:` title fails loud (wrong bullets, visible in the release PR). Keep `fix:`, as in D-08.
- Override block (last lines of the PR body, markers once each, no `Release-As`, no internal ids; the 0.4.1 guard greps stay):
  - `feat(docs): add the Testing your app guide for inline and Oban-backed tests`
  - `fix(docs): show the Oban configuration (sync mode, queue name, queue) in one place`
  - `fix(docs): document the search result shape (records, page.total_hits, page.total_pages)`
  - `fix(docs): say that sort only breaks ties after relevance with the default ranking rules`
  - `fix(docs): say where the operator Mix tasks read the Meilisearch key from`
  Does adding the guide count as a feature? Yes in changelog terms (it is new, user-visible content), and pre-1.0 it costs nothing: `feat` still bumps the patch here (0.4.1 is the precedent).
- **TEST-02 is the one adopter-visible commitment.** The guide declares the worker module names and job argument keys supported. Say so in one override bullet or in the PR body sentence
  ("the worker names and job argument keys in the guide are now supported and tested"), because a support promise belongs in the changelog even when no code moves.
- **No hand-written upgrade notes, and no release-branch commit.** Nothing in 0.4.2 asks an adopter to do anything (no setting, config or behavior changes), so there is nothing to put under "Upgrade notes".
  Include the 0.4.1 sentence in the PR body instead: "Nothing about library behavior changes in this release; only the guide and the documentation." Cost of this choice: the bot PR has no CI,
  so someone must trigger it (`gh pr update-branch`, or close and reopen the release PR) and then wait for the required checks, about 16 minutes. The 0.4.1 notes commit did that incidentally; here it is a deliberate step.
- **lib/ must carry no behavior change.** F-01 and F-03 may edit `@moduledoc` or `@doc` in `lib/` (the Oban worker docs, `Scrypath.SearchResult`), so "no lib/ diff" is the wrong check.
  Right check, run once on the PR head and once on the release head: compile `scrypath-v0.4.1` and the head, compare each module's `abstract_code` chunk after `:erl_parse.map_anno(fn _ -> 0 end, forms)`
  (docs live in the `Docs` chunk and line numbers are mapped away). About 15 lines of throwaway Elixir, not committed to CI; if it differs, the diff names the module. Plus `git diff --name-only scrypath-v0.4.1..HEAD -- mix.lock scrypath_ops/lib` empty
  and the `mix.exs` diff limited to the guide's `extras` and `groups_for_extras` entries. Confidence medium-high; the abstract-code compare is the part I have not run.
- Footguns: (1) never merge Dependabot PRs (open #193-#199) between the release PR opening and its merge, as in 0.4.1; (2) every later record PR must be `docs:`/`chore:`, not `fix:`/`feat:`,
  or the bot opens 0.4.3; (3) release-please counts commits since the tag, so check the release PR bullets equal the override lines and the heading reads 0.4.2 before asking; (4) the Hex 0.4.2 tag also ships `guides/`
  and `docs/`, and the parity gate compares them, so the guide must be inside `package files:` (verify with `mix verify.package`, a pre-push lane anyway).

## (b) Post-publish verification and the gate

Reuse 199.1 line for line, with `0.4.2`:

1. `mix verify.release_publish 0.4.2` (Hex lists it, a throwaway consumer compiles, the versioned HexDocs page exists) and `mix verify.release_parity 0.4.2` (tag equals tarball on `lib/`, `guides/`, `docs/`). The publish job already runs both; the local rerun after `git fetch --tags` is the recorded evidence.
2. Keyed Hex smoke: a fresh task-scoped keyed Meilisearch (`p201-*`, production mode, a 401 check without the key), `SMOKE_SCRYPATH=0.4.2` with `199-hex-smoke.exs`, new `MIX_INSTALL_DIR`; expect "scrypath 0.4.2 installed from Hex", `ordered ids: [4, 1, 2]`, `sync_status: ok`. Remove the container; `docker ps -a --filter name=p201 -q` empty; `docker system df` recorded.
3. HexDocs presence, always `curl -fsSL` (the 0.4.0 lesson: without `-L` the check reads a redirect): `testing-your-app.html` returns 200 at `/0.4.2/`; a sentinel phrase per guide section and per documentation fix
   (one phrase each, listed in the plan from the actual edits: the Oban config block, `total_hits` on the result page, the sort-after-relevance sentence, the key-source line); the guide is in its sidebar group (grep `sidebar_items` for `testing-your-app`).
   Controls so the check is not vacuous: the same sentinels on `/0.4.1/` give count 0, and `9.9.9` gives 404. Retry with backoff for up to about 10 minutes; HexDocs can lag the publish and a lag is not a failure of the release.
4. Tag notes check: `scrypath-v0.4.2` section carries the five bullets (the 0.4.1 `section-chars` check pattern).
5. Pre-publish, the same sentinels are pinned in a repository contract test, so the phrases cannot be edited out by a later change without a red test. One list, copied into the post-publish script (copy beats a shared dependency).

**Gate (FLOW-01).** The merge of the release PR is the publish (the workflow publishes from the tag), and Hex allows a revert only for about an hour, so treat it as irreversible. The agent must not merge on its own judgment or on a relayed message.
Plain-language checkpoint, to be written into chat and 201-RELEASE.md before the stop: "Release 0.4.2 is ready. It adds the Testing your app guide and four documentation fixes. It changes no library code or behavior (checked by comparing compiled code against 0.4.1).
Merging the release PR publishes it to Hex and HexDocs; you cannot take it back after about an hour. Required checks are green on the exact head. Say 'publish 0.4.2' and I merge and verify; say 'hold' and I stop here. Nothing else is waiting on you."
Record the maintainer's own reply with its time, the exact head SHA, and note that a delegated agent is not to attempt the merge, because 0.4.1 showed the permission system rejects a yes that did not arrive from the maintainer directly.
The 2026-12-09 "u can do the merge" was for 0.4.1; do not treat it as standing. Confidence high.

## (c) Rerun design

Zero tasks failed, so "rerun the failed tasks" has no literal content. **Recommend rerunning the whole seven-task walk, twice, and reading T3 to T7 as the treatment tasks and T1, T2 as controls.**
Reason: the tasks are one session in order (T3 needs T1's schema and settings, T4 needs T3, T5 needs T4), so a T3 to T7 subset cannot run without redoing T1 and T2. T1 and T2 had no friction finding, so they double as a check that the edits did not make the golden path worse.
Record this reading in the 201 context as a decision beside the roadmap line, say it in the release checkpoint message so the maintainer can object, and do not edit the roadmap text. It widens rather than shrinks the criterion, so it does not override a recorded decision. Confidence medium-high; what changes it: the maintainer wants one cheaper run.

**One rerun is not enough; two is.** The baselines are two runs, and F-01 to F-05 appeared in both (F-01 at lower severity in r2). A single "friction gone" run could be noise; two that agree is a symmetrical 2 against 2 at about 12 minutes and about 1.8 USD list price (subscription limits, nothing charged).
Run them one after the other (D-12, shared limit). A third only when the two disagree on a finding. If either hits a limit message, status `blocked-limit`, never retried, recorded.

**Amendment outline** (`amendments/01-rerun-0.4.2.md`, dated, names r1, r2, r3, r4 so `check_record.sh` is satisfied; baselines keep their recorded tree):
- Part A, before the release (token-free, no pin change): replace each hard-coded `0.4.1` with `$(pin SCRYPATH_VERSION)` or a prompt placeholder filled from the pin (`tracer.sh` line 41, `run.sh` line 23, `stub-claude.sh`, digest selftest, `grade.sh` t1 text; `prompt.md` is rendered from a template and its rendered sha256 is recorded in `RUN.md`).
  Proof of "same grader": `diff <(sed 's/0\.4\.1/V/g' old/grader) <(sed 's/0\.4\.2/V/g' new/grader)` is empty, and the grader subtree differs from the baseline tree only by version strings in comments and messages. Re-run the selftest on 0.4.1 to show the refactor changed nothing (reference 7/7, 34/34 mutants, three identical runs).
- Part B, after the publish: flip `SCRYPATH_VERSION=0.4.2`. Everything else frozen: model `claude-sonnet-5-5`, effort medium, CLI 2.1.340, images by digest, skeleton, tasks T1..T7 text, wall clock. That commit is the last to touch `protocol/` and is the freeze for r3, r4. Cheap checks in the 200 order: `bash -n`, the Hex and HexDocs 0.4.2 probe, skeleton `mix test`, prompt lint, Meilisearch 401/200, then the selftest (reference solutions built from 0.4.1 docs should still pass; a reference that fails on 0.4.2 is a finding about the docs or the grader, record it before the walks), then the model-bound smoke (under 0.05 USD).
- Run ids `r3` and `r4`, labelled "post-release reruns, 0.4.2". The roadmap-side name for the pre-release pair stays "baselines".

**Pre-registered comparison (write it before the walks, in the amendment):** for each finding F-01..F-05 list the fixed page and sentinel, the task where the walker met it, and what a fix working would look like (the walker reads that page, finishes by the documented route, no finding of that shape).
Per task and run record: grader exit, tool calls, distinct scrypath pages read (digest), the pages that are new in 0.4.2, errors (tool results with an error), attempts (from the finding), severity by the same rubric. Per finding, one of: `resolved_in_both`, `resolved_in_one`, `not_reached` (walker never read the fix, so no inference), `persists`, `new_friction`.
Read the effect against the r1 versus r2 spread (T3 was 9 and 11 tool calls), not against zero; no p-values, no averages of two numbers. Report T5 separately: it is the only task where 0.4.1 had no documentation at all, so a pass there measures whether the walker finds and uses the guide, and the guide's own correctness is proven by the root extraction test, not by the walk.
Same process for findings: transcript-anchored, `check_findings.sh` schema, symptoms as `grep -F` substrings of the redacted transcript.

**What I would refuse to claim:** that the docs are "good" or that friction fell by a percentage; N=2 against N=2, one model family that helped write the docs, greenfield app, the author of the guide saw the task text (teach-to-the-test risk, state it in the record, and write the guide from adopter jobs, not from the T5 grader), the grader is blind to docs quality, and a pass is weak evidence.
An unchanged finding is the useful result. A null difference is recorded as "no change detected in these runs", nothing more. The analyst knows which version is which, so classification is not blinded; the mechanical grader exit codes are.

**Token and security.** Token exists in a mode-600 file outside the repo (`~/.config/scrypath-walk/walker.env`); the harness reads it, passes it by `--env-file`, never `-e`, and the existing post-run scan fails the run on the token, the master key or a `sk-ant-` shape in the stream, stderr, proxy log, workspace or session files.
Rules for this phase: no agent `cat`s or greps the file for its value; preflight checks only existence, mode 600 and "outside the repo", then the smoke proves it still works (a lapsed or limit-blocked token shows up there at under 0.05 USD, not mid-walk); redaction needles are read at run time and never committed; `git grep` for home paths and the account name before each commit.
After r4 is recorded: delete the file, and ask the maintainer to revoke the token in their account (I did not verify the exact revoke path in the Claude settings; state that and do not guess a menu name). Say in chat that revoking is the maintainer's action and nothing else is waiting on them. Docker: `p200-walk-*` names and the `scrypath.task=p200-walk` label, `docker system df` before and after, nothing left (`leftovers` prints empty), no prune.

## (d) Milestone-end review (FLOW-04)

The review comes after the rerun is recorded and before the audit, `complete` and cleanup. Do not run those; the run stops and waits. UI changed in 199 and 199.1 (ScrypathOps only, copy and state wording; Phase 201 changes none). Say that plainly, and that the preview data shows few of the states.
- Refresh first: the preview checkout (`ui/next`, from `.planning/UI-PREVIEW.json`) and the storybook last served `848197f5`; main now carries the 0.4.1 release and docs commits. Confirm no UI diff since (`git diff 848197f5..origin/main -- scrypath_ops examples/scrypath_ecommerce` empty), then fast-forward only, restart the storybook with the recorded stop and start commands on its accepted port 4013 (4003 is still held by another project's process; check with `lsof`, never stop it), recreate the web service with `--no-deps --force-recreate` and the preview override (`DEMO_SEED_ON_START=0`), compare data counts before and after (19 products, 3 tenants, 8 categories, 21 variants, 10 oban_jobs, 3 saved searches, 3 migrations), then `npm run ui:preflight` must be green for both. No new worktree.
- What to show, from the two "Screens changed" lists: Control room (no failures found while the queue is unread); Search health (unread queue, history the key cannot see, long history read in part, unreadable backend); Failed sync (unread queue, unreadable backend); Sync and index (unread queue, promotion blocked or ready, "queue not checked", the new "Before you promote" advice block in five states); Help, zero-downtime reindexing (`#reindexing`).
  The 199 states have storybook stories; the five 199.1 promotion states have none and the preview data has no prepared index, so they were reviewed from rendered HTML only. Offer a throwaway screenshot capture of those five renders as part of the review prep (cheap, local, uncommitted, in `ui-review-artifacts/`); say plainly that this is a visual-capture gap the maintainer can close by looking.
- Open items worth the maintainer's eye: N15 (promotion blocked where ScrypathOps cannot read the Oban queue, with no way out documented; it blocks an operator task and has no scope yes), N31 (advice does not say a running reindex is not blocked), N32 (button says "Promote target index", text says "prepared index").
- How the run pauses: write the review note (URL, screens and states, what changed, what did not, what was not captured, open items) under a dated file in `.planning/research/`, set the state to "awaiting milestone-end review", and end the turn with who acts next (the maintainer, a one-word answer is fine). Resume only on the maintainer's reply: record feedback, fold actionable rows into the next milestone input, then audit, complete, cleanup, then the upstream prep.

## (e) Plan split (two plans, FLOW-02; the milestone is at about 10 against about 8 accepted with Phase 201 counted as two; report it, do not add a third)

**201-01, wave 1: the guide and the documentation fixes (TEST-01, TEST-02, TEST-03 first half).** Tracer slice: one guide section (inline upsert, delete and search with hydration against a stubbed Meilisearch route) extracted from the markdown, compiled and run by a root test with no network, plus its planted failure (the stub's task route removed turns it red) and the docs build with warnings as errors. Only then widen: `perform_job` upsert and delete, the worker-name and argument-key contract test, the five documentation edits with their sentinel contract test, the ranked findings list and the not-small defects list for the maintainer (F-02 is the only one; the question on a future supported seam goes to the maintainer as the handoff already phrased it).
Ends with the PR carrying the override block, local mirrors of every required lane (docs, package, repository contracts, core, backend keyed; `ops-ui` and the Docker browser lanes skipped with the reason "no `scrypath_ops` or ecommerce change", website `build` and `check` run because guides changed), the lib-behavior-equality check, hosted green on the exact head, agent squash-merge, then the release PR opens. No blocking human step.

**201-02, wave 2 (depends on 01): release point 2 and the rerun (REL-01, TEST-03 second half).** Tasks:
1. Instrument prep (token-free): amendment part A, selftest green on 0.4.1. Tracer slice: the normalized grader diff is empty and the selftest is green, before anything waits on the maintainer.
2. Release PR check: heading 0.4.2, bullets equal to the override, lib equality on the release head, trigger CI, hosted green, write the decision text.
3. **Blocking human checkpoint (decision): the maintainer's explicit yes to merge and publish 0.4.2.** Plain-language message, exact head, who acts next.
4. On yes: merge, watch the publish job, the five post-publish checks above, Docker and `docker system df` cleanup, record in `201-RELEASE.md`.
5. Amendment part B (pin flip, last commit touching `protocol/`), cheap checks, selftest, smoke, then r3 and r4, grade, capture, findings, the comparison table, `HANDOFF` and the record check (`check_record.sh`). Delete the token file, state the revoke ask, then the milestone-end review stop from (d).
Waves: no parallelism; the walk and the release are strictly serial. The two plans together stay inside the cap of 5 per plan.

## Risks and adversarial challenge

- "The walk proves the docs got better." It cannot. The honest claim is "in two 0.4.2 runs, findings X, Y were not met and Z persisted". Say so in the record and in chat.
- The guide for T5 may become a decoy for the grader (it tells the walker exactly what the grader accepts). Mitigation: author the guide from adopter jobs (TEST-01), keep the grader out of the guide author's inputs, record the exposure.
- A fix that the walker never reads is not evidence either way (`not_reached`), so a good rerun can still be uninformative. Accept; two runs reduce the odds.
- Instrument drift: the refactor to remove hard-coded versions could change grading. The normalized-diff and the selftest on 0.4.1 before the flip are the guard; if the selftest differs, stop and fix before any walk.
- Model or CLI drift between 2026-12-09 and the rerun: pins hold the model and CLI; if the model id is retired or behaves differently the smoke shows it, and the record notes the date gap.
- Subscription limit or token lapse: the smoke tells early; a `blocked-limit` run is recorded and not retried; the phase can complete with the verification evidence and a recorded "rerun blocked on limits" only on the maintainer's call, because success criterion 5 would not be met.
- CI on a bot PR: no hand-written commit means no CI by default; trigger it deliberately and wait for required checks on the exact head before asking.
- Hex publish is irreversible after about an hour; HexDocs can lag; a failed HexDocs build after a successful publish is a docs-only follow-up (`fix(docs)`), not a version bump of lib, and must not be mistaken for a failed release.
- Plan count: about 10 against 8 accepted (199: 5, 199.1: 2, 200: 1, 201: 2). Reported, not added; no new plan is proposed.
