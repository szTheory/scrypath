# Phase 201 milestone-end review mechanics

Date: 2026-12-10. This is the stop before the milestone audit, complete and cleanup (AGENTS.md, "Milestone-end review"). None of those ran.

rows-before: 19 3 8 21 10 3 3
rows-after: 19 3 8 21 10 3 3
rows-final: 19 3 8 21 10 3 3

Column order: products, tenants, categories, variants, oban_jobs, saved searches, migrations (database `scrypath_ecommerce_dev` in the preview's Postgres).

## What was done

- The preview checkout (`ui/next`, the one retained worktree; no new worktree was made) held two pending files before and after: the modified `scrypath_ops/priv/static/assets/css/app.css` (SHA-256 begins `93ed73dc7298`) and the untracked `examples/scrypath_ecommerce/priv/playbooks/my-search.json` (begins `3c8de6b45b9b`). Neither was touched.
- The preview's three containers had stopped when the host restarted. Postgres and Meilisearch were started from their existing containers (volumes kept), the checkout was fast-forwarded with `git merge --ff-only origin/main` (no UI file differed between the old and new main), and only the web service was recreated with `compose.yaml`, `compose.dev.yaml` and `compose.preview.yaml` and `DEMO_SEED_ON_START=0`. No seed ran. Counts equal before and after.
- Storybook: the pid file held a dead pid (5951), so nothing was signalled. Nothing listened on 4013. It was started with the block's `start` command on port 4013 from this checkout. `lsof` for 4003 printed no listener at the time of the check (the earlier holder is gone; the maintainer decides whether to move the storybook back to 4003, see `move_back` in `.planning/UI-PREVIEW.json`). Nothing was stopped or signalled.
- `npm run ui:preflight` from the mounted checkout's `examples/scrypath_ecommerce`: exit 0, preview ok, storybook ok, `main_included` true. It is run again after the last merge (see rows-final and the closing line below).

## Screens captured

A throwaway test rendered the ten review states to HTML (`examples/scrypath_ecommerce/ui-review-artifacts/2026-12-10-p201-review/html/`, ignored by Git; the throwaway test was deleted). A styled screenshot of them was attempted with the ops stylesheet inlined and did not apply (the screens came out unstyled, so the images were not a valid look at the design and were deleted). Judge looks on the storybook and the preview, not on those files. Horizontal overflow at 390 px was checked in the unstyled render only, which proves little.

Final closing state (preview commit, preflight result after the last merge) is reported in chat, not by another merge.
