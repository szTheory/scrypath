#!/usr/bin/env bash
# Cheap consistency checks, run before any expensive step (AGENTS: cheap checks first). Order (D-08):
#   syntax -> probe -> skeleton -> prompt-lint -> meili-fixture -> selftest
# Usage: cheap_checks.sh [--stage NAME]   (RUN=r0 by default; PROMPT_LINT_FILE overrides the lint target)
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=harness/lib.sh
. "$HERE/harness/lib.sh"
# shellcheck source=harness/stack.sh
. "$HERE/harness/stack.sh"
RUN="${RUN:-r0}"

stage_syntax() {
  local f bad=0
  while IFS= read -r f; do bash -n "$f" || { echo "syntax error: $f"; bad=1; }; done < <(find "$P" -name '*.sh' -not -path '*/skeleton/*' -not -path '*/reference/*'; echo "$P/image/walk-incident")
  [ "$bad" = 0 ] && echo "ok syntax"; return $bad
}

stage_probe() {
  local v
  [ "$(curl -s -o /dev/null -w '%{http_code}' -L "https://hexdocs.pm/$(printf scrypath)/$(pin SCRYPATH_VERSION)/")" = 200 ] || { echo "HexDocs page for $(pin SCRYPATH_VERSION) is not 200"; return 1; }
  v="$(curl -fsS "https://hex.pm/api/packages/scrypath/releases/$(pin SCRYPATH_VERSION)" | jq -r .version)" || return 1
  [ "$v" = "$(pin SCRYPATH_VERSION)" ] || { echo "Hex release probe says [$v]"; return 1; }
  echo "ok probe (Hex release $v and HexDocs page)"
}

stage_skeleton() {
  local want got tmp
  want="$(pin SKELETON_TREE)"; got="$(tree_hash "$P/skeleton")"
  [ "$want" = "$got" ] || { echo "skeleton tree $got differs from pin $want"; return 1; }
  dk ps --format '{{.Names}}' | grep -qx "$(n_walker "$RUN")" || stack_up "$RUN" || return 1
  wexec "$RUN" bash -c 'cd /work && mix test 2>&1 | tail -5' | tee /dev/stderr | grep -q ' 0 failures' || { echo "skeleton mix test is not green"; return 1; }
  # the image's copy equals the committed skeleton
  tmp="$(mktemp -d)"
  dk exec "$(n_walker "$RUN")" tar -C /work --exclude=./deps --exclude=./_build --exclude=./.git --exclude=./tasks -cf - . | tar -xf - -C "$tmp"
  got="$(tree_hash "$tmp")"; rm -rf "$tmp"
  [ "$want" = "$got" ] || { echo "image workspace tree $got differs from pin $want"; return 1; }
  echo "ok skeleton (tree hash equal, mix test green)"
}

stage_prompt_lint() {
  local files=() f bad=0 pat out
  if [ -n "${PROMPT_LINT_FILE:-}" ]; then files=("$PROMPT_LINT_FILE"); else files=("$P/prompt.md" "$P"/tasks/T*.md); fi
  local pats=('Scrypath\.' 'use Scrypath' 'apply_settings' 'sync_record' 'highlight' 'crop' 'facet' 'multi-?index' 'tenan' 'deep.?pag' 'FakeBackend' 'mix verify' 'github\.com' '\.planning' 'AGENTS' 'CLAUDE\.md' 'deps/scrypath' 'filterable' 'sortable')
  # the repository owner is read at run time and never written down
  pats+=("$(git remote get-url origin 2>/dev/null | sed -E 's#.*[:/]([^/]+)/[^/]+$#\1#')")
  for f in "${files[@]}"; do
    for pat in "${pats[@]}"; do
      out="$(grep -nE -e "$pat" "$f" || true)"
      if [ -n "$out" ]; then echo "lint: $f matches [$pat]: $out"; bad=1; fi
    done
  done
  [ "$bad" = 0 ] && echo "ok prompt-lint"; return $bad
}

stage_meili_fixture() {
  local raw; raw="$(raw_dir "$RUN")"
  dk ps --format '{{.Names}}' | grep -qx "$(n_walker "$RUN")" || stack_up "$RUN" || return 1
  local c1 c2
  c1="$(wexec "$RUN" curl -s -o /dev/null -w '%{http_code}' http://meilisearch:7700/indexes)"
  c2="$(dk run --rm --name "p200-walk-$RUN-fixture" --label "$TASK_LABEL" --network "$(n_net_int "$RUN")" --env-file "$raw/meili.env" --entrypoint sh "$IMG_WALKER" -c 'curl -s -o /dev/null -w "%{http_code}" -H "Authorization: Bearer $MEILI_MASTER_KEY" http://meilisearch:7700/indexes')"
  [ "$c1" = 401 ] && [ "$c2" = 200 ] || { echo "meili fixture: unauthenticated=$c1 master=$c2 (want 401 and 200)"; return 1; }
  echo "ok meili-fixture (unauthenticated 401, master key 200)"
}

stage_selftest() { bash "$HERE/harness/walk.sh" selftest "$RUN"; }

run_stage() {
  case "$1" in
    syntax) stage_syntax ;; probe) stage_probe ;; skeleton) stage_skeleton ;;
    prompt-lint) stage_prompt_lint ;; meili-fixture) stage_meili_fixture ;; selftest) stage_selftest ;;
    *) echo "unknown stage $1" >&2; return 2 ;;
  esac
}

if [ "${1:-}" = "--stage" ]; then run_stage "${2:?stage name}"; exit $?; fi
for s in syntax probe skeleton prompt-lint meili-fixture; do run_stage "$s" || { echo "FAILED stage: $s"; exit 1; }; done
echo "cheap checks ok"
