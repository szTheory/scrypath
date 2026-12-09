#!/usr/bin/env bash
# Mutant: sortable: was left out, so the server never learned inserted_at is sortable
set -euo pipefail
uid="$(curl -fsS -H "Authorization: Bearer $MEILI_MASTER_KEY" "$MEILISEARCH_URL/indexes?limit=1" | jq -r ".results[0].uid")"
curl -fsS -H "Authorization: Bearer $MEILI_MASTER_KEY" "$MEILISEARCH_URL/indexes/$uid/settings" > /tmp/settings.saved.json
curl -fsS -H "Authorization: Bearer $MEILI_MASTER_KEY" -X PUT -H 'Content-Type: application/json' "$MEILISEARCH_URL/indexes/$uid/settings/sortable-attributes" -d '[]' >/dev/null
sleep 2
