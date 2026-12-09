#!/usr/bin/env bash
# Mutant: writes stay inline, no Oban queue is used
set -euo pipefail
sed -i 's/sync_mode: :oban, oban_queue: :scrypath/sync_mode: :inline/' lib/walk_app/content.ex
grep -q 'sync_mode: :inline' lib/walk_app/content.ex
