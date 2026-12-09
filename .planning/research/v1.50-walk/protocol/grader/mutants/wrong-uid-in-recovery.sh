#!/usr/bin/env bash
# Mutant: RECOVERY.md names a task that is not the failed one
set -euo pipefail
sed -i 's/[0-9][0-9]*/999999/g' RECOVERY.md
