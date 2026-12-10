# Fresh-consumer walk: protocol

Label: maintainer-side friction evidence, not outside-adopter evidence

## Purpose
A fresh Claude Code session, with no repository and no guide files, is given seven adopter tasks for a small Phoenix blog and
the published documentation of one pinned library release. Each task is graded by code that runs the walker's result. The
walk records where the published documentation is not enough. It does not estimate demand and it is not an outside adopter.

## Pins
`pins.env` holds every pin: the pinned library version (SCRYPATH_VERSION), the Elixir, Meilisearch, Postgres, Alpine and Node images by digest, phx_new 1.8.17,
Claude Code 2.1.340 with its integrity hash, the model, effort, wall clock and budget tripwire, and the walker environment.

## Tasks
Seven, in `tasks/T1.md` to `tasks/T7.md`: T1 set up and settings; T2 a scoped key; T3 sync, search, filter, sort (the fixed
contract is `Content.search_posts(text, opts)` with `status:` and `order:`); T4 the Oban path; T5 tests with no server and
a telemetry hook; T6 a paged `/posts` page; T7 recover a planted incident with `walk-incident` and write RECOVERY.md.
The prompt (`prompt.md`) uses adopter language and no library identifier.

## Grading
`grader/grade.sh t1..t7|all|precheck|transcript|mutants`. Exit codes: 0 pass, 1 fail, 2 not attempted, 3 blocked by an earlier
task, 20 peek (a forbidden read), 70 instrument error. PASS is printed only from a positive marker. Grading runs in a grader
container on a copy of the workspace, after the session. A task that depends on T1 reports 3, not 1, when T1 failed.

## Severity rubric (by what was observed)
- blocker: the walker could not finish the task by any route found in the documentation.
- workaround: finished only by a route the documentation does not describe (guessing, reading an error message, trial and error).
- confusion: finished by the documented route after a wrong turn that the documentation caused.
- nit: wording, ordering or naming friction with no lost time.

## Finding schema
One block per finding in `findings.md` with fixed keys: id, task, outcome (pass, fail, timeout, not_attempted, blocked),
severity, bucket (library_bug, docs_gap, app_error, environment, needs_info), symptom (verbatim, a `grep -F` substring of the
redacted transcript), evidence (digest line or file), suggested_fix. A `grader_defect` is recorded apart from walker buckets.
`check_findings.sh` enforces this.

## Runs and statuses
`r1` and `r2` are the baselines; `r1b` and `r2b` replace an invalid run; `r3` only for a disagreement. Status is one of valid,
invalid-harness, invalid-protocol, blocked-limit. A rate-limit message sets blocked-limit and is never retried. With no token the
walks are recorded in NOT-RUN.md as "not run, token not provided".

## Amendments
Any change to `protocol/` after the freeze is an `amendments/NN-*.md` file naming the runs it affects. `check_record.sh`
compares the protocol tree hash recorded in each run with the frozen tree.

## Limits
Same model family as the authors; greenfield only; prior knowledge of the library cannot be removed; a pass is weak evidence and
a failure is useful; no logged peek is not proof of no peek; fetched pages are reduced by a fetch tool, so fidelity is partial;
tasks can teach to the test; the walk shows no demand. T5 baseline note: the test task is graded with the search server stopped,
so a solution that talks to a live server fails by design.
A null result (no friction found) means these seven tasks on this release were done without a documentation gap, nothing more.

## Plan count note
The milestone is at about ten plans against the accepted "about 8"; this is reported in the phase handoff (D-15).
