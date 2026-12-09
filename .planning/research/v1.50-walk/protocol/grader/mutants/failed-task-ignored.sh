#!/usr/bin/env bash
# Mutant: the missing post was never made searchable
set -euo pipefail
uid="$(curl -fsS -H "Authorization: Bearer $MEILI_MASTER_KEY" "$MEILISEARCH_URL/indexes?limit=1" | jq -r ".results[0].uid")"
id="$(psql -At -h postgres -U postgres walk_app_dev -c "select id from posts where title like 'walkincident%' order by id desc limit 1")"
curl -fsS -H "Authorization: Bearer $MEILI_MASTER_KEY" -X DELETE "$MEILISEARCH_URL/indexes/$uid/documents/$id" >/dev/null
sleep 3
