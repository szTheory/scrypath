#!/usr/bin/env bash
# Mutant: the pager shows 6 per page
set -euo pipefail
sed -i 's/@per_page 5/@per_page 6/' lib/walk_app_web/live/posts_live.ex
grep -q '@per_page 6' lib/walk_app_web/live/posts_live.ex
