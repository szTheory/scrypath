#!/usr/bin/env bash
# Mutant: the settings step was never run: the index carries no settings
set -euo pipefail
uid="$(curl -fsS -H "Authorization: Bearer $MEILI_MASTER_KEY" "$MEILISEARCH_URL/indexes?limit=1" | jq -r ".results[0].uid")"
curl -fsS -H "Authorization: Bearer $MEILI_MASTER_KEY" "$MEILISEARCH_URL/indexes/$uid/settings" > /tmp/settings.saved.json
curl -fsS -H "Authorization: Bearer $MEILI_MASTER_KEY" -X DELETE "$MEILISEARCH_URL/indexes/$uid/settings" >/dev/null
sleep 2
