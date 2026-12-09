#!/usr/bin/env bash
# Mutant: the page has no next or previous links
set -euo pipefail
sed -i '/<.link/d' lib/walk_app_web/live/posts_live.ex
! grep -q '<.link' lib/walk_app_web/live/posts_live.ex
