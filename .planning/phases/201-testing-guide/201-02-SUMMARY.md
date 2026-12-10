---
phase: 201-testing-guide
plan: 02
status: partial
stopped_at: Task 3 (blocking decision: publish 0.4.2 or hold)
---

# Phase 201 Plan 02: partial summary (stopped at the decision)

Label: maintainer-side friction evidence, not outside-adopter evidence

## Done

- Task 1 (tracer): the walk's library version is read once from `pins.env`; `walk.sh render-check` prints hashes equal to r1's recorded prompt and task hashes; the grader is identical to the frozen tree after the declared spellings are mapped; the flip rehearsal with pin 9.9.9 follows the pin; the selftest at 0.4.1 is green (reference 7/7, mutants 34/34, flake 3/3, container smoke ok); the amendment with the pre-registered comparison and limits is committed before any rerun directory exists; the token file is mode 600 outside the repository (stat only).
- Task 2: release head `1248f81fcfe06262dd7f78f0904c83a8bb4af8ac` checked (five bullets, 0.4.2), lib equality clean, CI triggered by closing and reopening PR #217 (head unchanged), required checks green on that head, decision message recorded in `201-RELEASE.md`.

## Not done

Tasks 3 to 5 (decision, publish and post-publish checks, Part B pin flip and walks, review stop). Nothing was merged or published.

## Deviation

- The plan's inventory check uses `grep -r` output starting with `./`; the interactive shell here wraps `grep` with a tool that omits it, so that check was run with the system grep. Result: empty inventory.
- `201-RELEASE.md` held `merge_sha` only inside a bullet; a plain `merge_sha:` line was added so the plan's check can read it.
