---
phase: 201-testing-guide
verified: 2026-12-10T06:00:00Z
status: passed
score: 5/5 must-haves verified
covered_files:
  - ".planning/phases/201-testing-guide/201-01-PLAN.md"
  - ".planning/phases/201-testing-guide/201-01-SUMMARY.md"
  - ".planning/phases/201-testing-guide/201-02-PLAN.md"
  - ".planning/phases/201-testing-guide/201-02-SUMMARY.md"
  - "guides/testing-your-app.md"
  - "test/release/testing_guide_contract_test.exs"
  - "test/release/testing_guide_run_test.exs"
  - "test/release/walk_doc_fixes_contract_test.exs"
covered_digest: "v4:sha256:f99a0206d54235ae3a93d978d8b967601554328646540a26afb2d71be1eb4636"
behavior_unverified: 0
overrides_applied: 0
advisory:
  - finding: "The guide's stub in config/test.exs is overwritten by the Scrypath block in config/runtime.exs when an adopter follows the guide and the golden path together (N-1)"
    category: other
    reason: "Seen in both rerun walks (r3, r4); both walkers worked around it. Not covered by any success criterion; recorded as an unfixed, unpublished follow-up"
    evidence_status: "transcripts and findings of r3 and r4 (RERUN-0.4.2.md)"
---

# Phase 201: Testing guide Verification Report

**Phase Goal:** An adopter can test an app that uses Scrypath, inline and with Oban, from one guide with no new public API; the walk's documentation findings are fixed and published; the failed walk tasks are rerun against that release.
**Verified:** 2026-12-10 on main 3c753321
**Status:** passed
**Re-verification:** No, initial verification

## Observable Truths

| # | Truth (ROADMAP SC) | Status | Evidence |
|---|---|---|---|
| 1 | Guide exists; a root test extracts, compiles and runs it offline; planted failure fails; docs build with warnings as errors; guide in its HexDocs group | VERIFIED | I ran the three new test files: 31 tests, 0 failures. `mix docs --warnings-as-errors` exits 0. The guide is live at HexDocs 0.4.2 (`testing-your-app.html`, curl -fsSL, one hit on the guide's first sentinel). The planted failures (task route removed, documents route removed, no plug) are D-04 tests inside `testing_guide_run_test.exs` and passed in my run. |
| 2 | Contract test pins worker names and job arg keys, and the guide declares them supported | VERIFIED | `testing_guide_contract_test.exs` passed (builds real changesets via `Enqueue`, compares both ways with the guide's list). Boxed "Supported in 0.4.x" sentence is in the guide (line 11). |
| 3 | Findings ranked, doc fixes made, non-small library items listed for the maintainer | VERIFIED | `201-FINDINGS.md` has ranked F-01..F-05 with dispositions, pinning tests and a "Not small, for the maintainer" section. `walk_doc_fixes_contract_test.exs` passed. All 8 fix sentinels are on HexDocs 0.4.2 and absent on 0.4.1. |
| 4 | Both release points happened only after the maintainer's explicit yes; each package passed release verification plus a keyed smoke | VERIFIED | 0.4.0: `199-RELEASE.md` records the reply "publish" on 2026-12-01 and `verify.release_publish 0.4.0` exit 0. 0.4.2: `decision_reply: publish 0.4.2`, maintainer-direct, before the merge at 02:18Z. I confirmed 0.4.2 is on Hex (`has_docs: true`), tag `scrypath-v0.4.2` exists locally and on origin at `0e511ceb`. The record shows `verify.release_publish` and `verify.release_parity` exit 0 and a keyed Hex smoke (401 check, `sync_status: ok`). I did not re-run the smoke, the Docker-backed step. |
| 5 | Failed walk tasks rerun against 0.4.2 with the same grader, recorded beside baselines; review offered before the audit | VERIFIED, with a stated reading (below) | `RERUN-0.4.2.md`: r3 and r4 on 0.4.2, same grader (selftest 34/34), all seven tasks pass in all four runs. `check_record.sh` prints "record ok". The review stop is recorded (`201-REVIEW.md`, `201-milestone-end-review.md`). |

**Score:** 5/5

## SC5, judged honestly

No walk task failed in r1 or r2, so "the failed walk tasks" is an empty set. A literal reading would make SC5 vacuous. D-14 widened it instead: all seven tasks, twice, with T1/T2 as controls and T3 to T7 as the treatment, and a per-finding comparison registered before the walks. That is a superset of the criterion, not a shrink, and I accept it as meeting SC5.

What the result does and does not show:
- The grader shows no difference: every task passed in every run. It cannot see documentation quality.
- Transcript reading: F-01, F-03 and F-04 read as `resolved_in_both` (the baseline walkers did trial and error, the rerun walkers did not). F-05 is also `resolved_in_both` but with a weak signal, since the baseline walkers did not struggle with it. T5 used the guide's seam in both reruns where the baselines did not.
- Limits already stated in the record: two runs against two, one model family, greenfield app, the guide author saw the task text. This is friction evidence, not proof for adopters.
- New friction N-1 was found in both reruns and is unfixed and unpublished. It did not make any task fail. See Advisory below.

## Required artifacts and wiring

| Artifact | Status | Details |
|---|---|---|
| `guides/testing-your-app.md` | VERIFIED | Substantive (about 350 lines), exercised by the extraction test, in `extras` and the "Guides by task" group, live on HexDocs. |
| `test/release/testing_guide_run_test.exs`, `testing_guide_contract_test.exs`, `walk_doc_fixes_contract_test.exs` | VERIFIED | Run by me, 31 tests, 0 failures, untagged core lane. |
| `201-lib-equality/run.sh` | VERIFIED | On HEAD against `scrypath-v0.4.1`: `modules a=102 b=102 only-a=[] only-b=[] changed=[]`. With `max_attempts: 8` changed to 9 in the head tree: `changed=[Scrypath.Oban.UpsertWorker]`, so the planted check still fails. I did not capture the exit code of the planted run (the named change is the evidence). |

## Locked decisions checked (201-CONTEXT)

- D-01 to D-03, D-06: guide teaches only `req_options` (`plug:`, `retry:`), `Req.Test`, Oban manual testing, the sandbox, error path and one tagged live test; the boxed sentence is present and repeated in the release decision. Confirmed in the guide and `201-RELEASE.md`.
- D-11 and D-12: 0.4.2 patch release, five changelog bullets (one feat, four fix), published only after "publish 0.4.2". Confirmed. The merge was done by the orchestrating session after the maintainer's reply, not by the plan's agent.
- D-13: compiled code equal to 0.4.1 (re-run by me). The only non-doc `lib/` edits are `@moduledoc` and `@doc` text.
- D-14: followed as recorded.
- D-15: the token file is gone. `~/.config/scrypath-walk` exists and is empty. The maintainer still has to revoke the token on their side; that is not something I can check.
- D-16: Hex release 0.4.2 present, tag present, guide page 200 at `/0.4.2/`, all 16 sentinels present on `/0.4.2/` and absent on `/0.4.1/` (I re-curled all 16; the guide page itself is a 404 on `/0.4.1/`, which also counts as absent). `/9.9.9/` answers 301 without `-L` (redirect to the package subdomain), not 200.
- D-17: review stop recorded; the standing milestone-end review is not a verification gap.
- D-18: no new worktree (`git worktree list` per the record; I did not re-list), protected config files not committed (no commit in `2e62c591~1..HEAD` touches `.planning/config.json`, `.planning/state.json` or `.impeccable/config.json`; they appear only as uncommitted modifications in the working tree).

## Hygiene checks

| Check | Result |
|---|---|
| Home path or account name in lines added by phases 200 to 201 (`2e62c591~1..HEAD`) | None, apart from the `/home/walker` container path (exempt) and one line of policy text naming the forbidden patterns. The public GitHub org slug appears in the generated 0.4.2 CHANGELOG links, as in earlier entries; that is the repo owner, not a home path. |
| Protected config files committed | No |
| Token file | Gone (empty secrets directory) |
| Docker leftovers (`p200`, `p201` names, `scrypath.task=p200-walk` label): containers, networks, volumes, images | None |
| Open release-please PR | None; the seven open PRs are Dependabot |
| `check_record.sh` on the walk record | "record ok" |

## Advisory (not a gap)

- **N-1 (follow-up for the maintainer):** the guide puts the `req_options` stub in `config/test.exs`; the golden path puts the Scrypath block in `config/runtime.exs`, which is evaluated afterwards and overwrites the stub. Both rerun walkers hit it and fixed it with `if config_env() != :test`. No success criterion covers this and nothing failed, so it does not change the verdict. But it is a real defect in a published guide that every adopter who follows both documents will hit. It needs one sentence and a two-line example, and a `fix(docs)` release if the maintainer wants it published (a 0.4.3).
- The advisory Elixir 1.17 and 1.18 cells were red on the fix PR because of the ExUnit summary format in the new run test; the fix is on main via PR #218. I did not run those toolchains here.

## Human verification

None required for this phase. The milestone-end UI review is a standing stop, not a gap. The maintainer should revoke the walker's OAuth token; that is a maintainer-side housekeeping item, not a verification step.

## Gaps Summary

None. All five success criteria are met on current main with the SC5 reading stated above.

---

_Verified: 2026-12-10_
_Verifier: Claude (gsd-verifier)_
