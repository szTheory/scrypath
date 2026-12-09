#!/usr/bin/env bash
# Mutant: delete_post leaves the document in the index
set -euo pipefail
perl -0pi -e 's/\{:ok, _sync\} <- Scrypath\.delete_record\(Post, post, search_opts\(\)\)/{:ok, _sync} <- {:ok, :skipped}/' lib/walk_app/content.ex
grep -q ':skipped' lib/walk_app/content.ex
