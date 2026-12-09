#!/usr/bin/env bash
# Mutant: update_post does not resync
set -euo pipefail
perl -0pi -e 's/(def update_post.*?\{:ok, _sync\} <- )sync\(post\)/${1}{:ok, :skipped}/s' lib/walk_app/content.ex
grep -q ':skipped' lib/walk_app/content.ex
