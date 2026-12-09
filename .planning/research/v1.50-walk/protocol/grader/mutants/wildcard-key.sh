#!/usr/bin/env bash
# Mutant: an app key with a wildcard action
set -euo pipefail
mkdir -p walk
curl -fsS -H "Authorization: Bearer $MEILI_MASTER_KEY" -X POST -H 'Content-Type: application/json' "$MEILISEARCH_URL/keys" -d '{"name":"p200-mutant-wild","actions":["*"],"indexes":["*"],"expiresAt":null}' | jq -r .key > walk/api_key.txt
