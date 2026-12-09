---
phase: 200-fresh-consumer-walk
plan: 01
subsystem: research
tags: [walk, grader, isolation, friction-evidence]
requires:
  - phase: 199.1-correct-the-0-4-0-promotion-advice-and-fix-the-crashing-reco
    provides: published scrypath 0.4.1 and its HexDocs
provides:
  - "frozen walk protocol, grader (T1-T7), reference solution, 34 planted-failure matrix and green self-test under .planning/research/v1.50-walk/"
  - "two valid baseline walks (r1, r2), both graded 7/7 pass, recorded unedited and labelled maintainer-side friction evidence"
  - "FINDINGS.md (six items, all seen in both runs) and HANDOFF-201.md (ranked list for Phase 201)"
affects: [201]
status: complete
commits: 13
actuals:
  tasks: 4
key-files:
  created:
    - .planning/research/v1.50-walk/
    - .planning/research/200-discuss/
  modified:
    - test/support/release/shipped_docs.ex
key-decisions: []
---

# Phase 200 Plan 01: Fresh-consumer walk Summary

A blind walker agent, in a throwaway container with an allowlisting proxy and a production-mode keyed Meilisearch, built search into a plain Phoenix app from the published `scrypath 0.4.1` HexDocs alone. A separate grader scored it. Both baseline runs finished all seven tasks (grader exit 0 on T1 to T7), with no logged forbidden read and no provenance flags. r1 took about 6 minutes and r2 about 6; the walks spent subscription limits, nothing was charged in dollars.

## What the walks found

Six items, all seen in both runs: three workarounds, one confusion, two nits. Five are documentation gaps and one is a limit of the instrument. There is no library bug, no blocker and no grader defect.

1. T4: no page shows `sync_mode`, `oban:` and `oban_queue:` together or states the default queue name.
2. T5: no guide teaches testing search without a server (the library's own fakes are not available to adopters).
3. T6: the search result shape (`page.total_hits`, `page.total_pages`) is undocumented.
4. T3: with default ranking rules `sort:` only breaks ties after relevance.
5. T7: the operator tasks page does not say where the Meilisearch key is read from.
6. T2 (instrument limit): a scoped key cannot list its own actions, so "no wildcard" is inferred.

Items 1, 3, 4 and 5 are small documentation fixes for Phase 201; item 2 is the testing guide and carries a "for the maintainer" question about a future supported seam (new public API, so taken only on a yes).

## Deviations

- The smoke found three harness defects before any walk (the env scrub forced the permission mode back to default, the canary deny rule path was read as project-relative, five built-in plugins cannot be disabled). They were fixed through one re-freeze commit and the self-test and smoke were rerun green. The isolation claim is weaker than the plan assumed (scrub off, built-in plugins allowed) and is written in `.planning/research/v1.50-walk/protocol/isolation.md`.
- The reference solutions were written by the executor from HexDocs, not by an independent subagent, because none could be spawned (`NEEDS-SOURCE.md` says so).
- One non-`.planning/` change: two globs in `test/support/release/shipped_docs.ex` so the shipped-docs contract does not treat the walk skeleton's Mix task as a shipped task. Test support only; `mix test test/release` passed.
- Plan count: the milestone is at about 10 plans against the about 8 accepted (D-15); reported, no plan added.

## Evidence

PR #214 squash-merged as `1d310e64` with all five required checks green on the exact head. Local lanes and timings are in `.planning/research/v1.50-walk/LANES.md`; Docker cleanup proof in `.planning/research/v1.50-walk/runs/DOCKER-DF.md` (all task-scoped objects gone).
