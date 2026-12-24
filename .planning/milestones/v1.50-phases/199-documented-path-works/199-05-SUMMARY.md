---
phase: 199-documented-path-works
plan: 05
subsystem: infra
tags: [release, hex, hexdocs, release-please, ci, meilisearch, smoke, ui-review]

requires:
  - phase: 199-documented-path-works
    provides: "199-04's branch head, 199-RELEASE-NOTES.md, 199-hex-smoke.exs and the completed findings"
provides:
  - "Phase 199 on main through one pull request (#200)"
  - "scrypath 0.4.0 on Hex with HexDocs, published after the maintainer's recorded yes (release point 1)"
  - "Release verification, a keyed smoke from the Hex package and a HexDocs check for 0.4.0"
  - "199-RELEASE.md: lanes, rendered review, decision, publish evidence and open items"
  - "Measured mounted-lane budget finding and a recommended repair in the CI ledger"
affects: [phase-200-walk, phase-201-testing-guide, milestone-end-review, next-ci-change, release-verification]

actuals:
  tokens: 13801
  tasks: 3
  commits: 6

commits: 6
plan_head_before: ccaddb2e8f86355af1cc04ab58bb7a0b62bb56df
plan_head_after: 832425fa3bcc06bf5aa722bc8bbaf617ae9fe9e8

tech-stack:
  added: []
  patterns:
    - "Check a versioned HexDocs page with the redirect followed, beside a missing-version control"

key-files:
  created:
    - .planning/phases/199-documented-path-works/199-RELEASE.md
  modified:
    - CHANGELOG.md
    - README.md
    - guides/golden-path.md
    - guides/drift-recovery.md
    - guides/outside-adopter-intake.md
    - guides/support-and-compatibility.md
    - website/scripts/build.mjs
    - test/scrypath/docs_contract_test.exs
    - test/scrypath/phase99_contract_test.exs
    - .planning/reference/CLAIM-OWNER-MAP.md
    - .planning/reference/CI-EFFICIENCY.md
    - .planning/phases/199-documented-path-works/199-FINDINGS.md
    - .planning/phases/199-documented-path-works/199-RELEASE-NOTES.md
    - .planning/phases/199-documented-path-works/199-REPRO.md
    - .planning/WINDOWS.md

key-decisions:
  - "Maintainer, 2026-12-01: publish 0.4.0. The question about starting the retained preview was not answered, and no finding got a scope yes"
  - "The retained preview's web service was not started: its job pruner would delete three discarded jobs and the row counts could not stay equal"
  - "The 0.4.0 HexDocs page was checked with curl -L, because hexdocs.pm now redirects and the plan's command reads only the redirect"
  - "FLOW-01 to FLOW-04 stay unchecked in REQUIREMENTS.md: they are standing rules for every phase, and FLOW-04's review comes after Phase 201"
  - "Mounted lane: recommend E2E_DOCKER_TIMEOUT_SECONDS 1200 for that job in the next CI change; no workflow or budget changed here"

patterns-established:
  - "A release record keeps the exact reply, and says which of the questions asked it did not answer"

# Copied from the plan, as the template requires. The FLOW ids are standing milestone rules: held in this
# plan, not closed. FLOW-04's milestone-end review has not happened.
requirements-completed: [PATH-01, FLOW-01, FLOW-02, FLOW-03, FLOW-04]

coverage:
  - id: D1
    description: "One pull request for the phase, squash-merged on green required checks after the local mirror, with the override block"
    requirement: FLOW-03
    verification:
      - kind: other
        ref: "gh pr view 200; CI run 46685482587; 199-RELEASE.md 'Pre-push lanes' and 'Fix pull request'"
        status: pass
    human_judgment: false
  - id: D2
    description: "Changed ScrypathOps screens critiqued from catalog and test-rendered captures, with findings N14 to N24 and the capture gaps recorded"
    verification:
      - kind: manual_procedural
        ref: "199-RELEASE.md 'Rendered review'"
        status: pass
    human_judgment: true
    rationale: "In-thread critique of captures; no independent or maintainer approval is claimed"
  - id: D3
    description: "UI-REVIEW.md route on merged main: preview checkout and storybook refreshed, preflight and ui:review run"
    verification:
      - kind: automated_ui
        ref: "npm run ui:preflight exit 1 with the web service stopped; npm run ui:review not run"
        status: fail
    human_judgment: true
    rationale: "Incomplete. Starting the web service deletes three discarded jobs and the maintainer has not answered whether it may"
  - id: D4
    description: "Release pull request merged only after the maintainer's recorded yes, at the verified head"
    requirement: FLOW-01
    verification:
      - kind: other
        ref: "199-RELEASE.md 'Release decision' (committed 17:45:53 UTC); gh pr view 201 merged 17:46:09 UTC as 51fbde34"
        status: pass
    human_judgment: false
  - id: D5
    description: "scrypath 0.4.0 published, passing release publish and parity verification"
    verification:
      - kind: integration
        ref: "Release Please run 46707004076; mix verify.release_publish 0.4.0; mix verify.release_parity 0.4.0"
        status: pass
    human_judgment: false
  - id: D6
    description: "The golden path read from the installed 0.4.0 package works against a keyed Meilisearch 1.15.2"
    requirement: FLOW-03
    verification:
      - kind: e2e
        ref: ".planning/phases/199-documented-path-works/199-hex-smoke.exs with SMOKE_SCRYPATH=0.4.0 (ordered ids [4, 1, 2])"
        status: pass
    human_judgment: false
  - id: D7
    description: "The published 0.4.0 golden path page on HexDocs holds the settings step"
    verification:
      - kind: other
        ref: "curl -fsSL https://hexdocs.pm/scrypath/0.4.0/golden-path.html | grep -c 'Apply index settings' (1; 0.3.21 gives 0, 9.9.9 gives 404)"
        status: pass
    human_judgment: false

duration: about 3h, including the wait for the release decision
completed: 2026-12-01
status: complete
---

# Phase 199 Plan 05: Close and release point 1 Summary

**Phase 199 merged as one pull request and `scrypath` 0.4.0 is on Hex, published after the maintainer's yes and
proven from the installed package against a keyed server; the preview review on the merged code was not run.**

## Performance

- **Duration:** about 3 h wall, first commit 15:15 UTC, including the wait for the decision; the continuation
  after the decision started 17:44:55 UTC
- **Completed:** 2026-12-01
- **Tasks:** 3 (Task 1 with one incomplete step, 6a)
- **Files changed:** 16 across the plan's commits, plus this summary and the tracking files

## Accomplishments

- #200 merged on green after the local mirror of the required lanes.
- Release pull request #201 read 0.4.0, carried the upgrade notes and `~> 0.4` install lines, and was merged at
  the verified head only after the recorded yes.
- 0.4.0 published 5 minutes after the merge. `verify.release_publish` and `verify.release_parity` passed in the
  publish job and again locally, and the package checksum matches between publish log, Hex and smoke lock file.
- The keyed Hex smoke passed, and the versioned HexDocs golden path shows the settings step.
- `main` passed after the release merge, with the mounted lane close to its time limit.

## Task Commits

1. **Task 1: close, pull requests and release pull request**
   - `e5d14b5e` (docs) upgrade-note wording, on the phase branch
   - `ac21717a` (docs) lanes and rendered review, the head of #200
   - `f43f2491` squash merge of #200 on `main`
   - `5bacb9eb` (docs) upgrade notes and install lines, on the release branch
   - `6b87f561` (docs) merge, release pull request and CI record
2. **Task 2: release decision** - `309b39b4` (docs); the maintainer answered "publish"
3. **Task 3: publish and verify**
   - `51fbde34` squash merge of #201 on `main`
   - `22b6a44e` (docs) publish, verification and smoke record
   - `832425fa` (docs) main run and mounted-lane record

**Plan metadata:** this summary and the tracking files, in the planning-only follow-up pull request.

As `plan 05` required, the records were moved to a new branch, `gsd/phase-199-close`, from `main` after the
release merge: `6b87f561` became `41e3c1fd` and `309b39b4` became `815f26b2` by cherry-pick. The originals stay
on the local `gsd/phase-199-records`. `commits: 6` is `git rev-list --count` from the base to the new branch: the
two squash merges and four record commits. The pre-squash commits are not ancestors of it.

## Files Created/Modified

- `.planning/phases/199-documented-path-works/199-RELEASE.md` - the evidence and decision record
- `CHANGELOG.md`, install lines in `README.md`, `guides/`, `website/scripts/build.mjs` and their two tests
- `199-REPRO.md` - names #200 and how to fetch its commits
- `199-FINDINGS.md` - N14 to N25
- `.planning/reference/CI-EFFICIENCY.md` - findings 34 to 37 and the release timings

## Decisions Made

See `key-decisions`. The one that changes later work: do not read FLOW-01 to FLOW-04 as closed.

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 1 - Bug] Upgrade note read as if old data could no longer be promoted**
- **Found during:** Task 1
- **Fix:** the notes and drift recovery say promotion during a running reindex is still not blocked
- **Files modified:** `guides/drift-recovery.md`, `199-RELEASE-NOTES.md`
- **Committed in:** `e5d14b5e`

**2. [Rule 3 - Blocking] The claim owner map also pins the install line**
- **Found during:** Task 1 (local `core` run on the release commit)
- **Fix:** `.planning/reference/CLAIM-OWNER-MAP.md` moved in the same commit; `docs/releasing.md` does not name
  the file (CI ledger finding 35)
- **Committed in:** `5bacb9eb`

**3. [Rule 3 - Blocking] The HexDocs check as written cannot see the page**
- **Found during:** Task 3
- **Issue:** `curl -fsS` on the planned URL printed a count of 0 and exited 1: hexdocs.pm answers 301
- **Fix:** same assertion with `-L`, with controls for 0.3.21 (count 0) and 9.9.9 (404). The same redirect makes
  the HexDocs step of `mix verify.release_publish` pass for any version (N25, recorded, not fixed)
- **Committed in:** `22b6a44e`

**Total deviations:** 3 auto-fixed (1 bug, 2 blocking). No product code, workflow or budget changed after #200.

### Not done as planned

- **Task 1 step 6a is incomplete.** The preview checkout was fast-forwarded and the storybook restarted, with
  equal row counts, but the web service was not recreated and `npm run ui:review` was not run. A database dump
  was saved. Recorded in the defect ledger (`.planning/WINDOWS.md`, entry 2).
- **REQUIREMENTS.md:** only PATH-01 is marked complete by this plan (see `key-decisions`).
- The smoke also set `MIX_INSTALL_DIR` to an empty directory so that nothing came from an earlier install.

## Issues Encountered

- `main` failed after #200: the mounted job passed its browser proof and ran out of its 900 s budget while
  collecting evidence. It passed after #201 with about half a minute or somewhat more to spare. Cause of the
  extra time not identified (CI ledger finding 37).
- Task 3's first verify command, as written, fails on its last part (deviation 3). Its other parts and the
  second verify command passed.

## Known Stubs

None.

## User Setup Required

None - no external service configuration required.

## Next Phase Readiness

- Release point 1 is published and verified, so Phase 200's walk has its package and HexDocs.
- Still open for the maintainer: whether the retained preview may be started (it deletes three discarded jobs);
  a scope yes or no for N15 and the other findings.
- Still open for later changes: the release verification HexDocs step (N25), the mounted lane's time limit,
  `deep-quality` including the `mdex` advisories, and Dependabot pull requests #193 to #199.
- The phase is not marked complete and has no verification report; the orchestrator does both.

---
*Phase: 199-documented-path-works*
*Completed: 2026-12-01*

## Self-Check: PASSED

The record files exist; `51fbde34`, `f43f2491`, `41e3c1fd`, `815f26b2`, `22b6a44e` and `832425fa` are
ancestors of the head this summary was written on; `e5d14b5e`, `ac21717a`, `5bacb9eb`, `6b87f561` and
`309b39b4` exist in the repository (pre-squash or on the old records branch). The check covers this plan's
records; the incomplete step 6a above stays incomplete.
