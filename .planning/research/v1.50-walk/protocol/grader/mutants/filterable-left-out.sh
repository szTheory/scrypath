#!/usr/bin/env bash
# Mutant: filterable: was left out, so the server never learned status is filterable
set -euo pipefail
uid="$(curl -fsS -H "Authorization: Bearer $MEILI_MASTER_KEY" "$MEILISEARCH_URL/indexes?limit=1" | jq -r ".results[0].uid")"
curl -fsS -H "Authorization: Bearer $MEILI_MASTER_KEY" "$MEILISEARCH_URL/indexes/$uid/settings" > /tmp/settings.saved.json
curl -fsS -H "Authorization: Bearer $MEILI_MASTER_KEY" -X PUT -H 'Content-Type: application/json' "$MEILISEARCH_URL/indexes/$uid/settings/filterable-attributes" -d '[]' >/dev/null
sleep 2
