# Milestone-end review, v1.50 Adopter-ready (2026-12-10)

Status: review closed on 2026-12-24 at the maintainer’s direction to finish autonomously. No further screen feedback was supplied. The preview and restarted storybook passed preflight on current main. The observations below remain open.

## Fixed during the review (2026-12-22 and 2026-12-23)

The review's UI fixes merged as PRs #229 to #235 (storybook title, recovery areas, flow steps and copy, catalog speed, laptop frames, selection fill, Search health copy and layout). The last of those, Search health's progress line, merged as PR #236: a row says one status word and draws one progress line through Queue, Meilisearch and Last succeeded, with plain counts on the steps that hold waiting updates and no count where nothing waits. The per-source groups and the row's sync-mode label are gone; the Help sync section explains how to read the line.

On the maintainer's direction (2026-12-23) the shell's quick controls moved into navigation (PR #238): a wide screen has no top bar, the sidebar carries the brand, the "Go to…" command hint, the navigation and the Times and theme controls at its foot, and a phone keeps one slim bar with the trigger, the brand and the hint, reaching the same preferences in the drawer. Look again at Search health (light and dark, desktop and 390 px), the drawer on a phone, and the JOB-03 flow in the storybook. Rendered evidence: `examples/scrypath_ecommerce/ui-review-artifacts/progress-line/` and `ui-review-artifacts/shell/`.

On 2026-12-24 (PR #240) the storybook was re-read from the job down: the sidebar now runs Reference (Domain language, User flows), Flows, Screens, Areas, Patterns, Primitives; the two reference pages render the root glossary and the maintained experience model at render time; the JOB-03 flow's steps link to their frames and are named in glossary terms (Read the failed sync, Retry the sync job, Follow up on the retry, Confirm the products are searchable); and a progress step that holds waiting updates colors its count as well as its marker, so the verdict and the step read as one thing (owner direction; the brand book's color line needs a revision, recorded in DESIGN.md).

Known and not fixed here: four assertions in `ops_reskin_contract` (P-07 on an overlay, P-13 forced colors, P-15, P-16) still assert the design from before the one-sided selection bar was removed in PR #233. They fail on elements this work does not touch, and the advisory full lane that runs them times out before reporting, locally and on CI, so they need a separate cleanup.

## What UI changed in this milestone

Phases 200 and 201 changed no UI. Phase 199.1 changed the promotion advice on Sync and index and on Help; Phase 199 changed the guide path and the operator copy that the walk found wrong. Phase 201 added the Testing your app guide and four documentation fixes (docs only) and published 0.4.2.

## Where to look

- Preview (mounted behavior): http://127.0.0.1:4002, rebuilt from merged `main` on 2026-12-22, data preserved (19 products, 3 tenants, 8 categories, 21 variants, 10 oban_jobs, 3 saved searches, 3 migrations).
- Storybook (looks, static renders of the real components over fixture data): http://127.0.0.1:4013/storybook/welcome. It runs on 4013 by the maintainer's earlier decision; the 4003 listener check printed nothing this time, so moving back to 4003 is possible when you want it (steps in `.planning/UI-PREVIEW.json`, `storybook.deviation.move_back`).
- Preflight: `npm run ui:preflight` from the mounted checkout's `examples/scrypath_ecommerce` is green.

## Screens worth a look

- Control room
- Search health
- Failed sync (failed sync work)
- Sync and index, with the five promotion states below
- Help, at `#reindexing`

promotion-state: ready_for_promotion the prepared index exists and the checks are clear (`sync_drift.promotion_ready`)
promotion-state: prepared_index_not_newer the prepared index is not newer than the live one (`sync_drift.promotion_blocked_not_newer`)
promotion-state: pending_work sync work is pending, so promotion is unavailable (`sync_drift.promotion_blocked_queue`)
promotion-state: queue_unread the Oban queue could not be read (`sync_drift.promotion_blocked_queue_unread`)
promotion-state: queue_not_checked promotion is available but the queue was not checked (`sync_drift.promotion_queue_not_checked`)

The preview's own data has no prepared index, so the promotion block does not show there; those five states exist only as rendered test states. A styled screenshot capture was attempted and failed (see 201-REVIEW.md), so these have been read as text, not seen styled. That gap is stated, not closed.

## Items to surface

- N15: where ScrypathOps cannot read the running Oban instance, "Promote target index" stays disabled and neither the screen nor a guide says how to fix that (only an undocumented `:oban_inspector` option).
- N31: the advice on Sync and index does not say that a reindex still running is not blocked, so "Ready for promotion" and the advice can show during a running reindex; only Help says it.
- N32: the advice says "prepared index" and "this index"; the button says "Promote target index".

## Your feedback

Write it here or answer in chat, one word is fine if you have none. Each row should name the screen, state, viewport and theme. It is folded into the next milestone's input before that milestone starts.
