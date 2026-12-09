#!/usr/bin/env bash
curl -fsS -H "Authorization: Bearer $MEILI_MASTER_KEY" "$MEILISEARCH_URL/keys?limit=100" | jq -r '.results[] | select(.name=="p200-mutant-wild") | .uid' | while read -r k; do curl -fsS -H "Authorization: Bearer $MEILI_MASTER_KEY" -X DELETE "$MEILISEARCH_URL/keys/$k" >/dev/null; done
