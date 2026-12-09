#!/usr/bin/env bash
# Mutant: draft posts are listed
set -euo pipefail
sed -i 's/status: "published", page:/page:/' lib/walk_app_web/live/posts_live.ex
! grep -q 'status: "published"' lib/walk_app_web/live/posts_live.ex
