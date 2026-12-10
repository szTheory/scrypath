---
phase: 201-testing-guide
plan: 02
subsystem: release-and-rerun
tags: [release, hex, walk, rerun, review-stop]
requires: [201-01]
provides: [scrypath 0.4.2 published and verified, RERUN-0.4.2.md, milestone-end review stop]
status: complete
commits: 11
plan_head_before: 830468e8bdcf8f5385fcf8b5079ebffb787c6f43
plan_head_after: a66abc032b3f0a2cfab5a807ebe9543e5246c76d
actuals:
  tasks: 5
  commits: 11
---

# Phase 201 Plan 02: Release 0.4.2, verify it, rerun the walk, stop at the review

Label: maintainer-side friction evidence, not outside-adopter evidence

(`commits` counts the first-parent commits on the local records branch from the version-pin commit to the head that was pushed in records PR #218; the plan ran no per-plan ledger because it was resumed across sessions. The review-stop PR is counted separately in the records below.)

## What happened

- Task 1 (tracer): the walk's library version is read from one pin; the instrument was proven unchanged on 0.4.1 (same prompt and task hashes as r1, grader identical after normalizing, selftest 34/34 mutants).
- Task 2 and 3: release PR #217 was checked (five bullets, no compiled-code change, required checks green on the exact head) and the maintainer's own reply "publish 0.4.2" was recorded; the orchestrating session merged it (merge `0e511ceb`).
- Task 4: 0.4.2 is on Hex and HexDocs. `verify.release_publish` and `verify.release_parity` exit 0; the tag notes hold the five bullets; the keyed smoke of the published package passed after an unauthenticated 401 check; all 16 sentinel phrases are on `/0.4.2/`, absent on `/0.4.1/`, `/9.9.9/` answers 404, and the guide sits in "Guides by task". The publish job took 4 min 19 s; no HexDocs lag.
- Task 5: pin flipped as the freeze commit; cheap checks, selftest (34/34), container smoke and model smoke passed at 0.4.2; r3 and r4 ran as two serial full walks, both valid, all seven tasks passing the grader in each. `RERUN-0.4.2.md` compares them with r1 and r2: F-01, F-03, F-04 and F-05 read as `resolved_in_both` (F-05 with a weak signal), T5 used the guide's seam in both walks, and one `new_friction` (the guide's test stub in `config/test.exs` is replaced by the Scrypath block in `config/runtime.exs`) appeared in both. Criterion 5 is met with the stated limits. The token file is deleted; the maintainer must revoke the token.
- Records: PR #218 (`docs(201)`, plus the held `test:` fix) squash-merged on green required checks (merge `75712fee`). The review stop is its own docs PR (see below).

## Deviations from the plan

- The first selftest attempt at 0.4.2 stopped at its provenance step because `ASDF_ELIXIR_VERSION` and `ASDF_ERLANG_VERSION` were not exported in that shell; it passed once set. No protocol change.
- The amendment already held the r3b/r4b/r5 id mapping in Part B step 6, so the separate small commit the plan called for was not needed.
- r4's transcript and session files had one lowercase owner name inside fetched documentation text; the harness redaction is case-sensitive and the leak scan is not. A one-off case-insensitive pass (same marker, noted in the manifests and `RUN.md`) fixed it, as was done for r1. `walker_image_id` reads unknown in r3 and r4 (cause not investigated).
- Styled screenshots of the five promotion states could not be produced (the stylesheet did not apply in a throwaway render); the review note says the states were read as rendered text only.
- A `parity` command needs the release tag fetched locally; it does not fetch it itself (recorded in CI-EFFICIENCY.md as a candidate).

## Follow-ups (not done here)

- Guide fix for the new friction: one sentence and a two-line example about `runtime.exs` overriding the stub in `test.exs`. Needs a `docs:`/`fix(docs):` change and a release only if the maintainer wants it published.
- The walker token must be revoked by the maintainer.

## Known Stubs

None.

## Self-Check: PASSED

The release, rerun and review records exist; commits `709c3780` through `a66abc03` are ancestors of the squash merge's parent on `origin/main`'s history via PR #218.
