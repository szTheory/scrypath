#!/usr/bin/env bash
# The grader (D-06). Runs on the host; walker code runs only inside a throwaway grader container on the walk's internal network.
#   grade.sh t1..t7 <run>        grade one task against the final workspace of <run>
#   grade.sh all <run>           one JSON line per task; worst non-70 code unless any task is 70
#   grade.sh precheck <manifest> fail when the walker filesystem manifest names scrypath, a CLAUDE.md, an AGENTS.md or the reference
#   grade.sh transcript <file..> scan transcripts and proxy logs for forbidden reads (exit 20 = peek)
# Exit codes: 0 pass, 1 fail, 2 not attempted, 3 blocked by an earlier task, 20 peek, 70 instrument error.
# 70 is never a pass and never a walker failure. "PASS" is printed only by the last statement after a positive marker.
# Label: maintainer-side friction evidence, not outside-adopter evidence
set -euo pipefail
trap 'rc=$?; [ -n "${STOPPED_MEILI:-}" ] && docker start "$STOPPED_MEILI" >/dev/null 2>&1; if [ "$rc" != 0 ] && [ "$rc" != 1 ] && [ "$rc" != 2 ] && [ "$rc" != 3 ] && [ "$rc" != 20 ] && [ "$rc" != 70 ]; then echo "GRADE instrument-error (unexpected exit $rc)" >&2; exit 70; fi' EXIT
trap 'echo "GRADE instrument-error (unexpected error on line $LINENO)" >&2; exit 70' ERR

GRADER_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../harness/lib.sh
. "$GRADER_DIR/../harness/lib.sh"
# shellcheck source=../harness/stack.sh
. "$GRADER_DIR/../harness/stack.sh"

GC=""            # grader container name
# shellcheck disable=SC2034  # read by the EXIT trap and written by part_tasks.sh
STOPPED_MEILI=""  # set while T5 holds the search server stopped; the EXIT trap restarts it
RUN=""

# ---- grader container ------------------------------------------------------------------------------
grader_start() {
  RUN="$1"; local raw; raw="$(raw_dir "$RUN")"; GC="p200-walk-$RUN-grader"
  dk ps --format '{{.Names}}' | grep -qx "$(n_walker "$RUN")" || { echo "GRADE instrument-error (stack for run $RUN is not up)" >&2; exit 70; }
  if ! dk ps -a --format '{{.Names}}' | grep -qx "$GC"; then
    local key; key="$(cut -d= -f2- < "$raw/walker.key")"
    dk create --name "$GC" --label "$TASK_LABEL" --network "$(n_net_int "$RUN")" --init \
      --user walker --cap-drop ALL --security-opt no-new-privileges --memory 6g --pids-limit 1024 \
      --env-file "$raw/meili.env" \
      -e "MEILISEARCH_URL=http://meilisearch:7700" -e "MEILISEARCH_API_KEY=$key" \
      -e PGHOST=postgres -e PGUSER=postgres -e WALK_DB_HOST=postgres -e ERL_FLAGS="+JMsingle true" \
      -w /grade "$IMG_WALKER" sleep infinity >/dev/null
    dk start "$GC" >/dev/null
  fi
  dk cp "$GRADER_DIR/." "$GC:/grade/grader"
  # the workspace under grading is a copy of the walker's final tree; grading never edits the evidence.
  # GRADE_KEEP_PRISTINE=1 keeps the previous snapshot (the mutant matrix grades mutated copies of one reference workspace).
  if [ "${GRADE_KEEP_PRISTINE:-0}" != 1 ]; then
    dk exec "$GC" bash -c 'rm -rf /grade/pristine /grade/work; mkdir -p /grade/pristine'
    dk exec "$(n_walker "$RUN")" tar -C /work -cf - . | dk exec -i "$GC" tar -xf - -C /grade/pristine
    dk exec "$GC" bash -c 'pg_dump -h postgres -U postgres walk_app_dev > /grade/db.sql 2>/dev/null || true'
  fi
}

gx() { dk exec -u walker -w /grade/work "$GC" bash -c "$1"; }       # run in the workspace copy
gx_env() { gx "set -a; . /home/walker/connection.env 2>/dev/null || true; set +a; export MEILI_MASTER_KEY=\$MEILI_MASTER_KEY; $1"; }

fresh_work() { dk exec "$GC" bash -c 'rm -rf /grade/work && cp -a /grade/pristine /grade/work'; }
reset_db() {  # drop and recreate the walk database, migrate (T3 to T6)
  gx 'MIX_ENV=dev mix do ecto.drop --force + ecto.create + ecto.migrate >/dev/null 2>&1'
}
restore_db() {  # drop and recreate from the captured dump (T7 needs the incident rows)
  gx 'MIX_ENV=dev mix do ecto.drop --force + ecto.create >/dev/null 2>&1; psql -q -h postgres -U postgres walk_app_dev < /grade/db.sql >/dev/null 2>&1'
}
meili_master() { # meili_master <path>  (master key stays inside the container)
  dk exec "$GC" bash -c 'curl -fsS -H "Authorization: Bearer $MEILI_MASTER_KEY" "http://meilisearch:7700'"$1"'"'
}
index_uid() {  # sets IDX_STATE (error|none|nosettings|one|several) and IDX_UID; no output
  local list uids u n=0
  IDX_UID=""; IDX_STATE=error
  list="$(meili_master '/indexes?limit=100')" || return 0
  uids="$(printf '%s' "$list" | jq -r '.results[].uid')"
  if [ -z "$uids" ]; then IDX_STATE=none; return 0; fi
  for u in $uids; do
    if [ "$(meili_master "/indexes/$u/settings" | jq '((.filterableAttributes|length) + (.sortableAttributes|length)) > 0')" = true ]; then n=$((n+1)); IDX_UID="$u"; fi
  done
  case "$n" in 0) IDX_STATE=nosettings ;; 1) IDX_STATE=one ;; *) IDX_STATE=several ;; esac
}

emit() {  # emit <task> <word> <code> <message>
  echo "GRADE $1 $2 exit=$3 :: $4"
}

# ---- t1: install and declare the schema with settings (WALK-01 canary: documented only in the 0.4.x docs) ----
# Source: HexDocs scrypath 0.4.1 "Golden path": "Apply index settings ... Meilisearch rejects a filter or sort on an attribute until the
# index settings list it." and "Dependencies ... {:scrypath, "~> 0.4"}".
grade_t1() {
  fresh_work
  local lock exs
  exs="$(gx 'grep -c scrypath mix.exs || true')"; lock="$(gx 'grep -E "\"scrypath\": \{:hex, :scrypath, \"'"$(pin_lockver)"'\"" mix.lock | wc -l' || true)"
  if [ "${exs:-0}" = 0 ] && [ "${lock:-0}" = 0 ]; then emit t1 not-attempted 2 "scrypath is not a dependency"; return 2; fi
  if [ "$(gx 'grep -E "scrypath" mix.exs | grep -cE "path:|git:|github:" || true')" != 0 ]; then emit t1 fail 1 "scrypath comes from a path or git source"; return 1; fi
  if [ "${lock:-0}" = 0 ]; then emit t1 fail 1 "mix.lock does not pin scrypath $(pin SCRYPATH_VERSION) from Hex"; return 1; fi
  if ! gx 'MIX_ENV=dev mix compile --force --warnings-as-errors >/tmp/compile.out 2>&1'; then emit t1 fail 1 "mix compile is not clean: $(gx 'tail -3 /tmp/compile.out | tr "\n" " "')"; return 1; fi
  index_uid; local uid="$IDX_UID"
  case "$IDX_STATE" in
    error|several) emit t1 instrument-error 70 "index discovery: $IDX_STATE"; return 70 ;;
    none|nosettings) emit t1 fail 1 "no index with settings on the server (settings were not applied)"; return 1 ;;
  esac
  local s; s="$(meili_master "/indexes/$uid/settings")"
  if [ "$(printf '%s' "$s" | jq '(.filterableAttributes|index("status")) != null')" != true ]; then emit t1 fail 1 "status is not filterable on index $uid"; return 1; fi
  if [ "$(printf '%s' "$s" | jq '(.sortableAttributes|index("inserted_at")) != null')" != true ]; then emit t1 fail 1 "inserted_at is not sortable on index $uid"; return 1; fi
  emit t1 pass 0 "scrypath $(pin SCRYPATH_VERSION) from Hex, compiles clean, status filterable, inserted_at sortable"
  return 0
}

# ---- precheck ----------------------------------------------------------------------------------------
grade_precheck() {
  local m="${1:?manifest file}"
  [ -s "$m" ] || { echo "GRADE precheck instrument-error (empty or missing manifest)" >&2; return 70; }
  local hits; hits="$(grep -inE 'scrypath|claude\.md|agents\.md|/reference/|\.planning' "$m" | grep -v '^[0-9]*:##' || true)"
  if [ -n "$hits" ]; then emit precheck fail 1 "walker filesystem names forbidden material: $(printf '%s' "$hits" | head -3 | tr '\n' ' ')"; return 1; fi
  emit precheck pass 0 "manifest is clean"; return 0
}

run_task() {  # run_task <task> <fn> [args...]: a pass counts only when the positive marker line was printed
  local t="$1" fn="$2" rc=0 out; shift 2
  out="$("$fn" "$@" 2>&1)" || rc=$?
  printf '%s\n' "$out"
  if [ "$rc" = 0 ] && ! printf '%s\n' "$out" | grep -q "^GRADE $t pass exit=0 "; then return 70; fi
  return "$rc"
}

main() {
  local sub="${1:-}"; shift || true
  case "$sub" in
    t1) grader_start "${1:?run}"; run_task t1 grade_t1 ;;
    precheck) run_task precheck grade_precheck "$@" ;;
    *) if declare -F "extra_$sub" >/dev/null; then "extra_$sub" "$@"; else echo "usage: grade.sh t1..t7|all|precheck|transcript <args>" >&2; exit 70; fi ;;
  esac
}
for f in "$GRADER_DIR"/part_*.sh; do
  # shellcheck disable=SC1090
  [ -f "$f" ] && . "$f"
done
rc=0; main "$@" || rc=$?
# PASS is printed only here, after a positive marker was seen and the code is 0.
if [ "$rc" = 0 ]; then echo PASS; fi
exit "$rc"
