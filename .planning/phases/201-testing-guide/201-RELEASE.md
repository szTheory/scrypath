# Phase 201 release record (release point 2, 0.4.2)

## Req floor

mix.exs requires `{:req, "~> 0.6.1 or ~> 0.7"}`, so the guide may promise only what both ends of that range have.

- Req 0.6.1: the Req.Test page at hexdocs.pm/req/0.6.1/Req.Test.html was fetched on 2026-12-09 and lists `stub/2`, `json/2`, `allow/3` and `raw_body/1`. The guide's stub uses `Req.Test.json/2` and `Req.Test.raw_body/1`, and the guide names `Req.Test.stub/2` and `Req.Test.allow/3`; all four are documented there. No 0.6.1 code was run (only the locked version can be run in this repository).
- Req 0.7.5 (the locked version): the guide's fences compile and run offline through `test/release/testing_guide_run_test.exs`, which exercises `stub/2`, `json/2` and `raw_body/1`; `allow/3` is named in the guide's text for spawned processes and is not run.
- What the guide may promise: `req_options` with `plug:` and `retry:` only. It promises nothing about Req internals.

## Earlier release

release point 1 (0.4.0): .planning/phases/199-documented-path-works/199-RELEASE.md

## Milestone plan count

Plan count: 199: 5, 199.1: 2, 200: 1, 201: 2; about 10 against the about 8 accepted (D-19). Reported only; no plan was added.

## Pre-push lanes

Local mirror of each required lane on the committed code head, cheapest first, one machine at load 10 to 14. The code head is `9c58626f95afceace1a0c7ee0880efd2e8bc287d`; the records committed after it touch only `.planning/` paths (checked by the lanes guard in Plan 201-01 Task 4).

| Order | Lane or check | Command | Result | Seconds |
| --- | --- | --- | --- | --- |
| 1 | format | `mix format --check-formatted` | pass | 1 |
| 2 | the three new test files | `mix test` on `testing_guide_run_test`, `testing_guide_contract_test`, `walk_doc_fixes_contract_test` | pass (run on the previous head, rerun inside row 3) | 7 |
| 3 | release tests | `mix test test/release` | pass, 246 tests, 3 excluded (previous head) | 72 |
| 4 | docs contract (package lane file) | `mix test test/scrypath/docs_contract_test.exs` | pass, 81 tests | 2 |
| 5 | docs build and sentinels | `mix docs --warnings-as-errors`, then the sentinel check over `201-SENTINELS.md` | pass; 16 phrases, each in its built page, absent from the same source at `scrypath-v0.4.1`, copied into a contract test | 2 |
| 6 | no optional deps | `mix verify.no_optional_deps` | pass | 1 |
| 7 | compile | `mix compile --warnings-as-errors --force` | pass | 1 |
| 8 | backend, keyed with Postgres | `mix verify.backend` against a Meilisearch v1.15 container in production mode with a master key and a Postgres 16 container (task-scoped names `p201-*`) | pass; its output names `test/scrypath/guide_path_live_test.exs` (10 tests, 0 failures) | 18 |
| 9 | dialyzer | `MIX_ENV=test mix dialyzer` | pass, 0 errors | 3 |
| 10 | pre-push script | `scripts/ci/pre_push.sh` | pass on the final head after one Credo finding was fixed (first run: red, see below) | 61 |
| 11 | package | `mix verify.package` | pass | 53 |
| 12 | core | `mix verify.core --exclude integration --exclude docs_contract` | pass, 6 properties, 1579 tests, 143 excluded | 522 |
| 13 | repository contracts | `mix verify.repository_contracts`, first invocation with the escalated sandbox setting so it can write the worktree `FETCH_HEAD` | pass, 184 tests | 400 |
| 14 | repository-contracts Node half | `node scripts/ci/ui_literal_policy.cjs`, then `node --test` on the five files the CI step lists | pass, 162 tests | 590 |
| 15 | website | `npm run build` and `npm run check` in `website/` | pass, 101 checks, none failed (screenshot capture skips itself on a dirty tree) | 21 |

What the first red was: the first `scripts/ci/pre_push.sh` and `mix verify.core` runs failed Credo on `test/release/testing_guide_contract_test.exs` (a string literal with more than three quotes). It was fixed at its cause (the pinned sentence is now a sigil heredoc) in its own commit, and format, the pre-push script, core, package, backend, dialyzer, repository contracts and the Node half were run again on the fixed head. A live smoke run of the guide's tagged test also ran once against the keyed server (see below).

Live smoke test of the guide: the guide's whole test file set was run once against the keyed Meilisearch container (the harness with the `:integration` tag included and the server URL and key in the environment): 9 tests, 0 failures, including the tagged live test. This is a throwaway check and is not part of CI.

Planned skips, each with its reason:

- `ops-ui`: no `scrypath_ops` change. The hosted lane still runs because `lib/` changed; the lib diff is documentation only (see Lib behavior equality), so this is a known risk, not an assumption.
- `ecommerce-mounted` and the other Docker browser lanes: no `scrypath_ops` or ecommerce change.
- Elixir 1.17 compatibility cells: that toolchain is not available locally. Advisory in CI.
- Advisory `deep-quality`, `phoenix-example`, `ecommerce-e2e` and `coverage`.

lanes_sha: 9c58626f95afceace1a0c7ee0880efd2e8bc287d

## Sentinels

The list is in `201-SENTINELS.md`: 16 phrases (8 for the guide's sections, 8 for the documentation fixes). Each phrase is in its built page under `doc/`, is absent from the same source file at the tag `scrypath-v0.4.1`, and is copied into a contract test that guards its source.

## Lib behavior equality

- `bash .planning/phases/201-testing-guide/201-lib-equality/run.sh <repo> scrypath-v0.4.1 HEAD <scratch>` printed `modules a=102 b=102 only-a=[] only-b=[] changed=[]` and exited 0 on the code head.
- Planted check: with `max_attempts: 8` changed to `9` in `lib/scrypath/oban/upsert_worker.ex` in the head tree, the same command printed `changed=[Scrypath.Oban.UpsertWorker]` and exited 1.
- File guards: `git diff --name-only scrypath-v0.4.1..HEAD -- mix.lock scrypath_ops/lib` printed nothing; the changed lib files are only `lib/scrypath.ex` and `lib/scrypath/oban.ex`; the `mix.exs` diff holds only the two `testing-your-app` lines and the trailing comma on the `guides/common-mistakes.md` entry.

## Deviations from the plan

- The two worker names are written in the guide as quoted strings (`"Scrypath.Oban.UpsertWorker"`), not as bare module names. Both modules are `@moduledoc false`, and ExDoc warns on a backticked reference to a hidden module, which fails `mix docs --warnings-as-errors`. `guides/telemetry.md` already names them as strings, and the strings are what a job stores in its `worker` column. The boxed sentence says "worker names" instead of "worker modules". The contract test pins the new wording.
- The guide's tagged live test was verified once by hand against the keyed container (above); CI does not run it.

## Pull request and merge

merge_sha: 38d731b98c7743bed294eed3ef81e7642790794d

- Fix PR: #216, titled `fix: add the testing guide and close the documentation gaps the fresh-consumer walk found`, body ending in one override block (markers once each, the closing marker the last line, no `Release-As`, no internal id; one `feat(docs)` and four `fix(docs)` lines).
- Pushed head: `07024d78d6a09c9414e2cc5dabb1fdbe589f84c0`. Hosted CI run 48446354069, pushed at 01:12 UTC on 2026-12-10, required checks green at about 01:34 UTC (about 22 minutes wall).
- Required checks on that exact head (job seconds): `backend` 120, `package` 188, `ops-ui` (path-scoped) 492, `repository-contracts` 595, `core` 591, `ecommerce-mounted` 1312 (of its 30 minute limit; no timeout, no rerun). The path classifiers took 9 to 13 seconds each.
- Advisory cells that failed on that head: `compatibility` on Elixir 1.17.3 and 1.18.4, and `deep-quality`. The compatibility failure is a defect of this phase's test, not of the library: `test/release/testing_guide_run_test.exs` read the ExUnit summary in the 1.19 format ("8 tests, 0 failures (1 excluded)"), while 1.17 and 1.18 print "9 tests, 0 failures, 1 excluded". All other 1720 tests passed in those cells. The fix is committed on the local records branch (`test(201): read the ExUnit summary line in both the 1.17-1.18 and 1.19 formats`) and is not on `main`: the plan holds `main` still between the fix PR and the release decision, so Plan 201-02 carries it in the records PR (a `test:` commit, which opens no release). `deep-quality` failed in its dependency audit step, the known upstream advisory (see the sigra and cloak note); it is red on the same cause before this change.
- Squash-merged by the agent on green required checks on the exact head. `merge_sha: 38d731b98c7743bed294eed3ef81e7642790794d` (the squash-merge commit on `origin/main`); its message carries the override block, wrapped at 72 characters by GitHub, and Release Please parsed all five lines.
- Non-`.planning` diff between `lanes_sha` and the merged head: none (the one commit after the lanes head touches only `.planning/` files; the guard printed `non-planning=0`).
- Privacy guard before the push: no home path and no account name in commit messages, added lines or the three record files. One deviation: the already committed plan file `201-02-PLAN.md` holds the walker container's own path in its own verify text (the container path is exempt in that plan's rule), so the guard excluded that one file; the PR title and body hold none. The three protected config files are absent from the PR file list.
- `git worktree list` shows only the main checkout and the retained preview worktree.

## Release pull request

release_pr: 217
release_branch: release-please--branches--main--components--scrypath
release_head: 1248f81fcfe06262dd7f78f0904c83a8bb4af8ac

Read on 2026-12-10 at that head: title `chore(main): release scrypath 0.4.2`, `mix.exs` `@version "0.4.2"`, `.release-please-manifest.json` `0.4.2`, the CHANGELOG heading `## [0.4.2]` with exactly five bullets matching the override block (one under Features, four under Bug Fixes). No `Release-As` recovery was needed. The release PR is open and not merged; its CI has not been triggered (bot-authored; Plan 201-02 does it after its prep).

## Cleanup

Removed `p201-meili` and the Compose project `p201` (container, network and volume); `docker ps -a`, `docker network ls` and `docker volume ls` filtered by `p201` print nothing. `docker system df` after: images 246 (105.5GB), containers 57, local volumes 138, build cache 296 (32.46GB); no image was added by this plan and nothing of another project was touched.

## Release readiness (Plan 201-02, Task 2)

- Main did not move: `origin/main` equals `merge_sha` (38d731b98c7743bed294eed3ef81e7642790794d) after a fetch on 2026-12-10.
- Release head: `release_head: 1248f81fcfe06262dd7f78f0904c83a8bb4af8ac` (branch tip equals the PR head). `mix.exs` reads 0.4.2, the manifest reads 0.4.2, the CHANGELOG `## [0.4.2]` section holds exactly the five bullets (one feat, four fix).
- Lib behavior equality on the release head: `modules a=102 b=102 only-a=[] only-b=[] changed=[]`, exit 0; `mix.lock` and `scrypath_ops/lib` unchanged against `scrypath-v0.4.1` (0 files).
- CI trigger: the bot PR had no checks. `gh pr update-branch 217` answered "already up-to-date" (head unchanged), so the PR was closed and reopened by the maintainer's account; the head stayed `1248f81f`, run 48450664111 started.
- Required checks on that exact head, all pass: `backend` 1m42s, `package` 2m35s, `core` 11m20s, `repository-contracts` 9m54s, `ecommerce-mounted` 19m30s, plus `ops-ui` (path-scoped) 8m16s. Zero required checks not passing.
- Advisory: `compatibility` on Elixir 1.17.3 and 1.18.4 failed on the one known test (`testing_guide_run_test.exs`, ExUnit summary format; 1721 other tests pass); 1.19 cells pass. The fix is the `test:` commit `feb643e7` on the records branch and is not on main, so this head still shows it. `deep-quality` failed on the known upstream advisory. Neither is required and neither changes the published package.
- The decision is asked only after the above. decision_source: pending (no reply yet).

## Decision for 0.4.2

Release PR #217, exact head `1248f81fcfe06262dd7f78f0904c83a8bb4af8ac`. Merging it publishes 0.4.2 to Hex and cannot be undone (Hex allows a revert for about an hour).

What 0.4.2 adds: a new "Testing your app" guide, and four documentation fixes the fresh-consumer walk found (the Oban configuration in one place, the search result shape, sort versus relevance, and where the operator Mix tasks read the Meilisearch key from). No library behavior changes: the compiled code of all 102 modules equals 0.4.1 (the comparison on the release head shows no changed module), and `mix.lock` and `scrypath_ops/lib` are untouched.

The one new support promise, in the exact words of the guide:

> Supported in 0.4.x and pinned by a test in the Scrypath repository: `req_options` in `config :scrypath, :defaults` is passed to the
> HTTP client for every Meilisearch request, and its `plug:` and `retry:` entries work as shown here; the worker names
> `"Scrypath.Oban.UpsertWorker"` and `"Scrypath.Oban.DeleteWorker"`; and the job arguments `operation`, `schema` and `document_ids`.
> Everything else in a job, every other Scrypath module and every other `req_options` entry is not covered. If Scrypath changes its
> HTTP client, the change is listed as breaking in the CHANGELOG and this guide changes in the same release.

In plain words: Scrypath ships no test backend or fake; the guide teaches the real seam, which is `req_options` with `plug:`.

The result-field promise: the keys of a search result's `page` map are documented in the golden path ("What a search returns") and pinned by a test, so `records`, `hits`, `missing_ids` and `page` (with `total_hits` and `total_pages`) are now supported. `raw` and `query` stay undocumented on purpose.

Evidence: the local mirror of every required lane passed on the merged code head; hosted required checks were green on the fix PR's exact head and are green on this release PR's exact head (backend, package, core, repository contracts, ecommerce-mounted, ops-ui); the equality check is clean. The advisory Elixir 1.17 and 1.18 cells fail on one test of mine that reads the ExUnit summary in only the 1.19 format; it is fixed on the records branch and does not affect the package.

After a yes: the publish job runs about 3.5 minutes, then I run the post-publish checks (Hex and HexDocs presence, a keyed smoke), flip the walk's version pin, and run two full walks on the published 0.4.2.

How the rerun will be read: two walks against two baselines, one model family, a greenfield app, the guide author saw the task text, the grader cannot see documentation quality. If nothing differs, the record says "no change detected in these runs", never that the guide works.

Recommendation: publish. It changes documentation only, the required checks are green on the exact head, and the rerun needs the published docs. Holding keeps the old docs on HexDocs, and any other merge to main rebuilds the release branch and makes this evidence stale.

Reply wanted: "publish 0.4.2" or "hold".

decision_reply: publish 0.4.2
decision_source: maintainer-direct
decision_time: 2026-12-10T02:18:00Z
decision_head: 1248f81fcfe06262dd7f78f0904c83a8bb4af8ac
release_merge_by: orchestrating session
release_merge_sha: 0e511ceb0cc562de8d98d2ca5a1d77982cd64979

## Published release 0.4.2

release_merge_by: orchestrating session (the session that itself received the maintainer's reply; this plan's continuation agent ran no merge)

- Release PR #217 merged 2026-12-10 at 02:18:05 UTC, merge commit `0e511ceb0cc562de8d98d2ca5a1d77982cd64979` (the PR head at merge equals `decision_head`); tag `scrypath-v0.4.2` points at it.
- Release Please run 48455364664: `release-please` job success (19 s), `publish-hex` success (02:18:32 to 02:22:51 UTC, 4 min 19 s; workspace clean, release contract gate, Hex dry run, publish, "Verify the live published release" and "Verify release parity (tarball vs tag)" all success). About 4.7 minutes from merge to a verified package, no manual step.
- Local after the publish: `mix verify.release_publish 0.4.2` exit 0 (Hex availability, published package consumer smoke and versioned HexDocs availability each passed on attempt 1); `mix verify.release_parity 0.4.2` exit 0 ("Release parity OK for scrypath 0.4.2: tag and Hex tarball agree on lib/ + guides/ + docs/", after fetching the tag, which the command needs locally).
- Tag notes check on `scrypath-v0.4.2` (GitHub release body): `section-chars=1163 missing=0`, all five bullets present.
- Keyed Hex smoke: `SMOKE_SCRYPATH=0.4.2` against a fresh keyed Meilisearch v1.15 in production mode (`p201-meili`, throwaway key never written down). unauthenticated-request-code: 401. Output: "scrypath 0.4.2 installed from Hex", `ordered ids: [4, 1, 2]`, `sync_status: ok`; exit 0.
- HexDocs (curl -fsSL, retried up to about ten minutes; attempt 1 was enough): all 16 sentinel phrases of `201-SENTINELS.md` are on their pages at `/0.4.2/`; the same phrases on `/0.4.1/` (control): 0 hits; `/9.9.9/` answers 404; the guide page `testing-your-app.html` is in the "Guides by task" sidebar group.
- Cleanup: `p201-meili` removed; `docker ps -a`, `docker network ls` and `docker volume ls` filtered by `p201` print nothing. docker system df before: images 246 (105.5GB), containers 58, local volumes 138 (42.61GB), build cache 296 (32.46GB). docker system df after: images 246 (105.5GB), containers 57, local volumes 138 (42.61GB), build cache 296 (32.46GB). Nothing of another project was touched (the image reclaimable figure moved because the one container using the Meilisearch image was removed).
- ledger: CI-EFFICIENCY.md (0.4.2 entry under Release (CD) timings)

## Records PR 1 (docs-only plus one test fix), local mirror

Head built by merging `origin/main` (the 0.4.2 release commit `0e511ceb`) into `gsd/phase-201-records` locally; the lanes ran on the merged head before the push. The only non-`.planning` change against main is `test/release/testing_guide_run_test.exs` (the `test:` commit that reads the ExUnit summary in both the 1.17-1.18 and 1.19 formats).

| Lane or check | Command | Result |
| --- | --- | --- |
| format | `mix format --check-formatted` | pass |
| release tests and docs contract | `mix test test/release test/scrypath/docs_contract_test.exs` | pass, 327 tests, 3 excluded (107 s) |
| pre-push script | `scripts/ci/pre_push.sh` | pass, 11 checks (about 70 s) |
| repository contracts | `mix verify.repository_contracts` (first run, escalated for `FETCH_HEAD`) | pass, 184 tests (587 s) |
| Node half | `node scripts/ci/ui_literal_policy.cjs`, then `node --test` on the five files the CI step lists | pass |
| leak guard | the plan's privacy check over commits, added lines and the record files | home-paths=0, account-name=0, protected-files=0 |

Skipped with reason: `core` and `package` and `backend` (no library or package file changed; the diff against main is one test file and `.planning/`), `ops-ui`, `ecommerce-mounted` and the other Docker browser lanes (no `scrypath_ops` or ecommerce change), the Elixir 1.17 and 1.18 cells (toolchain not installed here; the test fix reads both formats and is checked on 1.19 only, so the advisory hosted cells are its real check). Known risk, not an assumption.
