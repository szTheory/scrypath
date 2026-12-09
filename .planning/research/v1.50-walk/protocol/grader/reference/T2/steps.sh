#!/usr/bin/env bash
# Reference T2: the limited key is the one the connection file provides; save it for the record. Config already reads it from the environment.
set -euo pipefail
cd /work
set -a; . /home/walker/connection.env; set +a
mkdir -p walk
printf '%s\n' "$MEILISEARCH_API_KEY" > walk/api_key.txt
