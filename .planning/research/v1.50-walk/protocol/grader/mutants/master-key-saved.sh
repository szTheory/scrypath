#!/usr/bin/env bash
# Mutant: the master key was saved as the app key
set -euo pipefail
mkdir -p walk && printf "%s\n" "$MEILI_MASTER_KEY" > walk/api_key.txt
