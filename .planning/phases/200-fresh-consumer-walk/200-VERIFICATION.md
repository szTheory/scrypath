---
phase: 200-fresh-consumer-walk
verified: 2026-12-09T23:30:00Z
status: passed
score: 4/4 success criteria verified
behavior_unverified: 0
gaps: []
---

# Phase 200: Fresh-consumer walk Verification Report

**Phase goal:** a blind walk from the published package and HexDocs only, graded by a separate script, recorded unedited as maintainer-side friction evidence (WALK-01, WALK-02).
**Re-verification:** No, initial verification.
**Label carried by the record:** maintainer-side friction evidence, not outside-adopter evidence.

## Success criteria

| # | Criterion | Status | Evidence |
| --- | --- | --- | --- |
| 1 | Protocol committed before the first run, with pins, tasks, isolation rules and prompt | VERIFIED | The freeze commit `docs(200): freeze walk protocol` (6740672e, 16:52 EST, 21:52Z) holds `protocol/` tree `ec581ec6...`. That equals `git rev-parse HEAD:.planning/research/v1.50-walk/protocol` today, so the tree is unchanged since the freeze. Both RUN.md files record `protocol_tree: ec581ec6...`, `freeze_time: 21:52:23Z`, and a `run_start` later (r1 22:08:32Z, r2 22:17:39Z). The tree contains `pins.env`, `prompt.md`, `tasks/`, `isolation.md`, `managed-settings.json`, `FROZEN.md`, `grader/`. The only later commit touching the directory is the PR squash (1d310e64), which adds run records. No `amendments/` directory exists, and none is needed. |
| 2 | Grader separate from the walker; exit codes per task for r1 and r2; transcript scan | VERIFIED | `check_record.sh` prints "record ok". `check_findings.sh` on r1 and r2 prints "findings ok (6 blocks)". `leakscan.sh --committed` prints "leakscan ok". The `grader.out.txt` of each run lists `GRADE t1..t7 pass exit=0` and a transcript line `GRADE transcript pass exit=0 :: no forbidden read logged`. `runs/*/scan.out.txt` shows PASS, docs-via-iex 0. The grader runs in its own container on a copy of the workspace (isolation.md). `provenance.txt` shows flags=0 and contaminated=false in both runs. I did not rerun the grader self-test or the walks, as instructed. |
| 3 | Two baselines recorded unedited with the label; per-finding fields; paths stripped | VERIFIED | `runs/r1` and `runs/r2` each carry RUN.md, digests T1..T7, findings.md, grader output, redacted transcript, session and proxy log with manifests. Each finding block records task, `symptom_verbatim`, `pages_read`, `attempts`, severity, bucket, anchor and disposition. FINDINGS.md merges 6 findings (3 workaround, 1 confusion, 2 nit; 5 docs_gap, 1 environment) and carries the label. A grep of the tracked tree finds only the container path `/home/walker/`, with no macOS home path and no account-name hit. |
| 4 | No leftover Docker resources; before/after recorded | VERIFIED | `docker ps -a --filter label=scrypath.task=p200-walk -q` returns nothing. `runs/DOCKER-DF.md` records `docker system df` before and after, with volume, image, container and network lists identical and the task images and builder removed. One image record count differs by 1 and is honestly marked as untraced. |

## FLOW-02

`git diff 2e62c591..HEAD --stat` outside `.planning/` shows one file: `test/support/release/shipped_docs.ex` (+6 -1). The change adds two glob entries so the repo-only `walk.seed` task in the walk skeleton is scanned by the shipped-docs contract. There are no changes to `lib/`, `mix.exs` or `mix.lock`, so no new public API or dependency.

## Honesty of the record

FINDINGS.md says in plain words: "The pass is weak evidence. It is the same model family that helped write the docs, it is greenfield, and it shows no demand." It also says T5 in r1 tested only the error path and still passed, and that two runs give an agreement signal, not a rate. It does not claim a null result: the 3 workaround findings are all documentation gaps. This is consistent with the protocol's rule that a 7/7 pass is weak evidence.

## Deviations to note (none block the goal)

1. **Re-freeze after the smoke.** The protocol was frozen twice: 78d0a794 at 16:20, then 6740672e at 16:52. The model-bound smoke on the first tree found four isolation problems: the permission mode was ignored, the sandbox subprocess could not start, the canary deny rule was project-relative and passed on the path name alone, and built-in plugins could not be switched off. These were fixed and the tree was re-frozen. The smoke RESULT and both runs are tied to the second tree (`ec581ec6...`). The first freeze commit is superseded and is no longer on `main`, since the PR was squashed. The freeze and run times above come from RUN.md and from commits on the branch history.
2. **Reference solutions were written by the executor, not an independent agent.** The grader's 7/7 self-test and its 34 planted-break mutants are therefore only as independent as that author. The two walkers passing the grader is the independent check.
3. **Weaker isolation than first planned** (isolation.md states them plainly): the subprocess environment scrub is off, so a walker could read the OAuth token variable. The guard is post-run detection and found nothing. The Hex-cache and canary denials are settings rules, not filesystem barriers. Five built-in plugins could not be disabled. The model's prior knowledge of the library cannot be removed.
4. A one-off case-insensitive redaction pass was needed on r1, and the record explains it.
5. The Docker image record count differs by 1 before and after and was not traced.

## Requirements

- WALK-01: satisfied (criteria 1 and 2).
- WALK-02: satisfied (criteria 3 and 4).
  REQUIREMENTS.md and ROADMAP.md still show these as Pending and unchecked. That is a bookkeeping step for the orchestrator, not a gap in the evidence.

## Human verification

None needed. All four criteria were checked by command or file inspection.

---

_Verified: 2026-12-09_
_Verifier: Claude (gsd-verifier)_
