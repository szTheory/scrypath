#!/usr/bin/env bash
uid="$(curl -fsS -H "Authorization: Bearer $MEILI_MASTER_KEY" "$MEILISEARCH_URL/indexes?limit=1" | jq -r ".results[0].uid")"
curl -fsS -H "Authorization: Bearer $MEILI_MASTER_KEY" -X PATCH -H 'Content-Type: application/json' "$MEILISEARCH_URL/indexes/$uid/settings" --data @/tmp/settings.saved.json >/dev/null
sleep 2
