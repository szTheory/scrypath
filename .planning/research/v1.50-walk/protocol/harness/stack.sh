#!/usr/bin/env bash
# Stack lifecycle for the walk: build, up, down. Sourced by walk.sh (needs lib.sh).
# Every object is p200-walk-<run>-* and carries the label scrypath.task=p200-walk.

# --- build -------------------------------------------------------------------------------------
build_context() {
  local ctx="$RAW/ctx"
  rm -rf "$ctx"; mkdir -p "$ctx/walker" "$ctx/proxy"
  cp -R "$P/image/." "$ctx/walker/"
  cp -R "$P/skeleton" "$ctx/walker/skeleton"
  render_protocol "$ctx/rendered" && cp -R "$ctx/rendered/tasks" "$ctx/walker/tasks"   # tasks carry the pinned version, rendered from pins.env
  cp "$P/managed-settings.json" "$ctx/walker/managed-settings.json"
  cp -R "$P/proxy/." "$ctx/proxy/"
  # The build context holds only these entries: nothing from the grader, the reference, the repository or the secrets.
  local top; top="$(cd "$ctx/walker" && ls -A | LC_ALL=C sort | tr '\n' ' ')"
  [ "$top" = "Dockerfile managed-settings.json skeleton tasks walk-incident " ] || die "unexpected walker build context: $top"
  if ( cd "$ctx" && find . \( -iname '*reference*' -o -iname 'grade*' -o -iname 'CLAUDE.md' -o -iname 'AGENTS.md' -o -ipath './*scrypath*' \) | grep -q . ); then die "forbidden file in build context"; fi
  echo "$ctx"
}

build_images() {
  local ctx; ctx="$(build_context)"
  local cache="$RAW/buildcache"; mkdir -p "$cache/walker" "$cache/proxy"
  dk buildx inspect "$BUILDER" >/dev/null 2>&1 || dk buildx create --name "$BUILDER" --driver docker-container >/dev/null
  local rc=0
  dk buildx build --builder "$BUILDER" --platform linux/amd64 --load \
    --label "$TASK_LABEL" -t "$IMG_WALKER" \
    --build-arg "ELIXIR_IMAGE=$(pin ELIXIR_IMAGE)" --build-arg "NODE_IMAGE=$(pin NODE_IMAGE)" \
    --build-arg "CLAUDE_CODE_PIN=$(pin CLAUDE_CODE_PIN)" --build-arg "CLAUDE_CODE_INTEGRITY=$(pin CLAUDE_CODE_INTEGRITY)" \
    --cache-from "type=local,src=$cache/walker" --cache-to "type=local,dest=$cache/walker,mode=max" \
    "$ctx/walker" || rc=$?
  if [ "$rc" = 0 ]; then
    dk buildx build --builder "$BUILDER" --load --label "$TASK_LABEL" -t "$IMG_PROXY" \
      --build-arg "ALPINE_IMAGE=$(pin ALPINE_IMAGE)" \
      --cache-from "type=local,src=$cache/proxy" --cache-to "type=local,dest=$cache/proxy,mode=max" \
      "$ctx/proxy" || rc=$?
  fi
  dk buildx rm --force "$BUILDER" >/dev/null 2>&1 || true
  rm -rf "$ctx"
  return "$rc"
}

ensure_images() {
  if [ -z "$(dk image ls --filter "label=$TASK_LABEL" -q)" ] || ! dk image inspect "$IMG_WALKER" >/dev/null 2>&1 || ! dk image inspect "$IMG_PROXY" >/dev/null 2>&1; then
    say "building task images"; build_images || die "image build failed"
  fi
}

# --- up ----------------------------------------------------------------------------------------
others_exist() {  # any task object belonging to a run other than $1
  local r="$1"
  dk ps -a --filter name=p200-walk --format '{{.Names}}' | grep -v "^p200-walk-$r-" | grep -q . && return 0
  return 1
}

wait_for() {  # wait_for <seconds> <description> <command...>
  local t="$1" d="$2"; shift 2
  local i; for ((i=0; i<t; i++)); do "$@" >/dev/null 2>&1 && return 0; sleep 1; done
  die "timed out waiting for $d"
}

stack_up() {
  local r="$1" raw; raw="$(raw_dir "$r")"
  others_exist "$r" && die "objects for another run exist; run walk.sh down first"
  ensure_images
  local int ext; int="$(n_net_int "$r")"; ext="$(n_net_ext "$r")"
  trap 'stack_down "$r" >/dev/null 2>&1' INT TERM
  dk network inspect "$int" >/dev/null 2>&1 || dk network create --internal --label "$TASK_LABEL" "$int" >/dev/null
  dk network inspect "$ext" >/dev/null 2>&1 || dk network create --label "$TASK_LABEL" "$ext" >/dev/null
  # proxy: on the external network and, with alias "proxy", on the internal one
  dk run -d --name "$(n_proxy "$r")" --label "$TASK_LABEL" --network "$ext" "$IMG_PROXY" >/dev/null
  dk network connect --alias proxy "$int" "$(n_proxy "$r")"
  # data on labelled named volumes
  dk volume create --label "$TASK_LABEL" "$(n_vol_pg "$r")" >/dev/null
  dk volume create --label "$TASK_LABEL" "$(n_vol_meili "$r")" >/dev/null
  [ -f "$raw/meili.env" ] || { umask 077; printf 'MEILI_ENV=production\nMEILI_NO_ANALYTICS=true\nMEILI_MASTER_KEY=%s\n' "$(openssl rand -hex 24)" > "$raw/meili.env"; }
  chmod 600 "$raw/meili.env"
  dk run -d --name "$(n_pg "$r")" --label "$TASK_LABEL" --network "$int" --network-alias postgres \
    -e POSTGRES_HOST_AUTH_METHOD=trust -v "$(n_vol_pg "$r"):/var/lib/postgresql/data" "$(pin POSTGRES_IMAGE)" >/dev/null
  dk run -d --name "$(n_meili "$r")" --label "$TASK_LABEL" --network "$int" --network-alias meilisearch \
    --env-file "$raw/meili.env" -v "$(n_vol_meili "$r"):/meili_data" "$(pin MEILI_IMAGE)" >/dev/null
  # the walker container: created, given its connection file, then started
  local env_args=() line k v
  while IFS= read -r line; do
    k="${line%%=*}"; v="${line#*=}"; env_args+=(-e "${k#WALKER_ENV_}=$v")
  done < <(grep '^WALKER_ENV_' "$P/pins.env")
  mkdir -p "$raw/out"; chmod 777 "$raw/out"
  dk create --name "$(n_walker "$r")" --label "$TASK_LABEL" --network "$int" --init \
    --user walker --cap-drop ALL --security-opt no-new-privileges --memory 6g --pids-limit 1024 \
    "${env_args[@]}" -v "$raw/out:/out" -w /work "$IMG_WALKER" sleep infinity >/dev/null
  dk start "$(n_walker "$r")" >/dev/null
  wait_for 90 "postgres" dk exec "$(n_pg "$r")" pg_isready -U postgres
  wait_for 90 "meilisearch" wexec "$r" curl -fsS http://meilisearch:7700/health
  issue_key "$r" "$raw"
  say "stack for run $r is up"
}

# One-shot helper: issue the scoped 24-hour key; write the connection file the walker reads. The master key never enters the walker.
issue_key() {
  local r="$1" raw="$2" out key
  out="$(dk run --rm --name "p200-walk-$r-helper" --label "$TASK_LABEL" --network "$(n_net_int "$r")" \
    --env-file "$raw/meili.env" --entrypoint bash "$IMG_WALKER" -c '
      set -euo pipefail
      exp="$(date -u -d "+24 hours" +%Y-%m-%dT%H:%M:%SZ)"
      curl -fsS -X POST http://meilisearch:7700/keys \
        -H "Authorization: Bearer $MEILI_MASTER_KEY" -H "Content-Type: application/json" \
        -d "{\"name\":\"walker\",\"description\":\"walk key\",\"actions\":[\"search\",\"documents.add\",\"documents.delete\",\"indexes.create\",\"indexes.get\",\"settings.update\",\"settings.get\",\"tasks.get\"],\"indexes\":[\"*\"],\"expiresAt\":\"$exp\"}" | jq -r .key')" || die "key helper failed"
  key="$(printf '%s' "$out" | tail -n1)"
  [ "${#key}" -ge 20 ] || die "scoped key not issued"
  umask 022
  printf 'MEILISEARCH_URL=http://meilisearch:7700\nMEILISEARCH_API_KEY=%s\nDATABASE_URL=ecto://postgres:postgres@postgres/walk_app_dev\n' "$key" > "$raw/connection.env"
  chmod 644 "$raw/connection.env"
  printf '%s' "$key" > "$raw/walker.key"; chmod 600 "$raw/walker.key"
  dk cp "$raw/connection.env" "$(n_walker "$r"):/home/walker/connection.env"
}

# --- down --------------------------------------------------------------------------------------
stack_down() {
  local r="$1" ids
  ids="$(dk ps -a --filter "label=$TASK_LABEL" -q; dk ps -a --filter name=p200-walk -q)"
  [ -n "$(printf '%s' "$ids" | tr -d '[:space:]')" ] && printf '%s\n' "$ids" | sort -u | xargs docker rm -fv >/dev/null 2>&1
  local n; for n in $(dk network ls --filter "label=$TASK_LABEL" -q) $(dk network ls --filter name=p200-walk -q); do dk network rm "$n" >/dev/null 2>&1 || true; done
  for n in $(dk volume ls --filter "label=$TASK_LABEL" -q) $(dk volume ls --filter name=p200-walk -q); do dk volume rm -f "$n" >/dev/null 2>&1 || true; done
  # task images go with the stack unless a multi-step flow (selftest) sets KEEP_IMAGES=1 to avoid rebuilding between steps
  if [ "${KEEP_IMAGES:-0}" != 1 ]; then
    for n in $(dk image ls --filter "label=$TASK_LABEL" -q) $(dk image ls --filter reference='p200-walk*' -q); do dk image rm -f "$n" >/dev/null 2>&1 || true; done
  fi
  say "stack for run $r is down"
}

# Final cleanup: task images, builder and its cache, pulled base images that were absent before.
cleanup_final() {
  stack_down "${1:-final}"
  dk buildx rm --force "$BUILDER" >/dev/null 2>&1 || true
  for n in $(dk image ls --filter "label=$TASK_LABEL" -q) $(dk image ls --filter reference='p200-walk*' -q); do dk image rm -f "$n" >/dev/null 2>&1 || true; done
  remove_pulled_images
  rm -rf "$RAW/buildcache" "$RAW/ctx"
}
