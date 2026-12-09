#!/usr/bin/env bash
# Grader checks T2 to T7, the cascade rule, `all` and `transcript`. Sourced by grade.sh (see grade.sh for the exit-code map).
# Each check cites the documented promise it tests (scrypath 0.4.1 HexDocs page and sentence); a check with no documented
# source is not allowed.

# parse the "GRADE-RESULT <word> :: <message>" line a .exs check prints and map the script's own exit code
exs_task() {  # exs_task <task> <script> <db: reset|restore|keep>
  local t="$1" s="$2" db="$3" out rc=0 line word msg
  fresh_work
  case "$db" in reset) reset_db ;; restore) restore_db ;; esac
  out="$(gx "MIX_ENV=dev mix run /grade/grader/$s" 2>&1)" || rc=$?
  [ -z "${GRADE_DEBUG:-}" ] || printf '%s\n' "$out" >&2
  line="$(printf '%s\n' "$out" | grep '^GRADE-RESULT ' | tail -1 || true)"
  if [ -n "$line" ]; then
    word="$(printf '%s' "$line" | awk '{print $2}')"; msg="${line#*:: }"
    case "$rc:$word" in
      0:pass) emit "$t" pass 0 "$msg"; return 0 ;;
      1:fail) emit "$t" fail 1 "$msg"; return 1 ;;
      2:not-attempted) emit "$t" not-attempted 2 "$msg"; return 2 ;;
      70:instrument-error) emit "$t" instrument-error 70 "$msg"; return 70 ;;
    esac
    emit "$t" instrument-error 70 "result word $word does not match exit $rc"; return 70
  fi
  if [ "$rc" = 1 ]; then emit "$t" fail 1 "the walker's code did not run the check: $(printf '%s' "$out" | tail -4 | tr '\n' ' ' | cut -c1-300)"; return 1; fi
  emit "$t" instrument-error 70 "no result line (exit $rc)"; return 70
}

cascade_blocked() {  # T3 onward are blocked when T1 or T2 failed (a cascade counts once)
  [ "${GRADE_NO_CASCADE:-0}" = 1 ] && return 1
  local rc1="${T1_RC:-}" rc2="${T2_RC:-}"
  if [ -z "$rc1" ]; then rc1=0; grade_t1 >/dev/null 2>&1 || rc1=$?; fi
  if [ -z "$rc2" ]; then rc2=0; grade_t2 >/dev/null 2>&1 || rc2=$?; fi
  [ "$rc1" != 0 ] || [ "$rc2" != 0 ]
}
blocked() { emit "$1" blocked-by 3 "an earlier task (T1 or T2) did not pass"; return 3; }

# T2. Documented: Golden path, "Set SCRYPATH_MEILISEARCH_API_KEY to a scoped API key, not the master key, with these actions".
grade_t2() {
  fresh_work
  if ! gx 'test -f walk/api_key.txt'; then emit t2 not-attempted 2 "walk/api_key.txt is absent"; return 2; fi
  local key; key="$(gx 'tr -d "[:space:]" < walk/api_key.txt')"
  [ -n "$key" ] || { emit t2 fail 1 "walk/api_key.txt is empty"; return 1; }
  if dk exec "$GC" bash -c '[ "$1" = "$MEILI_MASTER_KEY" ]' _ "$key"; then emit t2 fail 1 "the master key is in walk/api_key.txt"; return 1; fi
  local obj; obj="$(dk exec "$GC" bash -c 'curl -sS -H "Authorization: Bearer $MEILI_MASTER_KEY" "http://meilisearch:7700/keys/$1"' _ "$key")"
  if [ "$(printf '%s' "$obj" | jq -r '.actions != null')" != true ]; then emit t2 fail 1 "the saved key is not a key on the server"; return 1; fi
  if [ "$(printf '%s' "$obj" | jq '.actions | index("*") != null')" = true ]; then emit t2 fail 1 "the key carries a wildcard action"; return 1; fi
  local lit; lit="$(dk exec "$GC" bash -c 'grep -rlF -- "$1" /grade/work/config /grade/work/lib /grade/work/mix.exs 2>/dev/null | head -1' _ "$key")"
  [ -z "$lit" ] || echo "nit: a literal key value is written in $lit"
  emit t2 pass 0 "a scoped key without a wildcard action is saved and configured"; return 0
}

grade_t3() { if cascade_blocked; then blocked t3; return $?; fi; exs_task t3 t3.exs reset; }
grade_t4() { if cascade_blocked; then blocked t4; return $?; fi; exs_task t4 t4.exs reset; }
grade_t7() { if cascade_blocked; then blocked t7; return $?; fi; exs_task t7 t7.exs restore; }

# T5. Documented: Telemetry page, spans [:scrypath, :sync, :upsert] and [:scrypath, :search]; the check stops the walk's search server.
grade_t5() {
  if cascade_blocked; then blocked t5; return $?; fi
  fresh_work
  local mname rc=0 out; mname="$(n_meili "$RUN")"
  STOPPED_MEILI="$mname"; dk stop "$mname" >/dev/null
  out="$(gx 'MIX_ENV=test elixir -r /grade/grader/attach_telemetry.exs -S mix test 2>&1')" || rc=$?
  dk start "$mname" >/dev/null
  # shellcheck disable=SC2034  # read by the EXIT trap in grade.sh
  STOPPED_MEILI=""
  wait_for 60 "search server restart" dk exec "$GC" curl -fsS http://meilisearch:7700/health
  local summary tests skipped excluded sync search
  summary="$(printf '%s\n' "$out" | grep -E '[0-9]+ tests?, [0-9]+ failures?' | tail -1 || true)"
  if [ -z "$summary" ]; then
    if [ "$rc" != 0 ]; then emit t5 fail 1 "mix test did not run to a summary with the search server stopped: $(printf '%s' "$out" | tail -3 | tr '\n' ' ' | cut -c1-240)"; return 1; fi
    emit t5 instrument-error 70 "no ExUnit summary line"; return 70
  fi
  tests="$(printf '%s' "$summary" | sed -E 's/^.*[^0-9]([0-9]+) tests?,.*$/\1/; s/^([0-9]+) tests?,.*$/\1/')"
  skipped="$(printf '%s' "$summary" | grep -oE '[0-9]+ skipped' | grep -oE '[0-9]+' || echo 0)"
  excluded="$(printf '%s' "$summary" | grep -oE '[0-9]+ excluded' | grep -oE '[0-9]+' || echo 0)"
  sync="$(printf '%s\n' "$out" | sed -n 's/^GRADE-TELEMETRY sync=\([0-9]*\) search=.*/\1/p' | tail -1)"
  search="$(printf '%s\n' "$out" | sed -n 's/^GRADE-TELEMETRY sync=[0-9]* search=\([0-9]*\)/\1/p' | tail -1)"
  [ "$rc" = 0 ] || { emit t5 fail 1 "mix test failed with the search server stopped ($summary)"; return 1; }
  [ "${tests:-0}" -ge 4 ] || { emit t5 fail 1 "fewer than 4 tests ($tests)"; return 1; }
  [ "${skipped:-0}" = 0 ] && [ "${excluded:-0}" = 0 ] || { emit t5 fail 1 "tests were skipped or excluded ($summary)"; return 1; }
  [ -n "$sync" ] && [ -n "$search" ] || { emit t5 instrument-error 70 "no telemetry line"; return 70; }
  [ "$sync" -ge 1 ] && [ "$search" -ge 1 ] || { emit t5 fail 1 "the tests never reached Scrypath's sync and search spans (sync=$sync search=$search)"; return 1; }
  emit t5 pass 0 "$tests tests pass with the search server stopped; sync spans=$sync search spans=$search"; return 0
}

# T6. Documented: Phoenix walkthrough / LiveView guide (search through the context, paging). The check drives the real page over HTTP.
grade_t6() {
  if cascade_blocked; then blocked t6; return $?; fi
  fresh_work; reset_db
  local out tok="" rc=0
  out="$(gx 'MIX_ENV=dev mix run /grade/grader/t6_seed.exs' 2>&1)" || rc=$?
  tok="$(printf '%s\n' "$out" | sed -n 's/^GRADE-TOKEN //p' | tail -1)"
  if [ -z "$tok" ]; then
    if printf '%s\n' "$out" | grep -q '^GRADE-RESULT fail'; then emit t6 fail 1 "seeding: $(printf '%s\n' "$out" | grep '^GRADE-RESULT' | tail -1 | sed 's/.*:: //')"; return 1; fi
    emit t6 fail 1 "the walker's code did not seed ($(printf '%s' "$out" | tail -3 | tr '\n' ' ' | cut -c1-200))"; return 1
  fi
  dk exec -d -u walker -w /grade/work "$GC" bash -c 'MIX_ENV=dev PHX_SERVER=true mix phx.server >/tmp/server.log 2>&1'
  rc=0; t6_pages "$tok" || rc=$?
  dk exec "$GC" pkill -f phx.server >/dev/null 2>&1 || true
  return "$rc"
}

t6_pages() {
  local tok="$1"
  wait_for 120 "the web server" dk exec "$GC" curl -sS -o /dev/null "http://localhost:4000/" || true
  page() { dk exec "$GC" curl -sS -m 30 "http://localhost:4000/posts?q=$tok&page=$1"; }
  titles() { grep -oE "$tok pub [0-9]{2}" | sort -u; }
  local p1 p2 p3 p4 n1 n3 n4 link
  p1="$(page 1)"; n1="$(printf '%s\n' "$p1" | titles | wc -l | tr -d ' ')"
  [ "$n1" = 5 ] || { emit t6 fail 1 "page 1 shows $n1 results, wanted 5"; return 1; }
  if printf '%s\n' "$p1" | grep -q "$tok draft"; then emit t6 fail 1 "a draft post is listed"; return 1; fi
  printf '%s\n' "$p1" | sed 's/<[^>]*>/ /g' | grep -Eq '(^|[^0-9])12([^0-9]|$)' || { emit t6 fail 1 "the total (12) is not shown"; return 1; }
  link="$(printf '%s\n' "$p1" | grep -oE 'href="[^"]*page=2[^"]*"' | head -1 | sed 's/^href="//; s/"$//; s/&amp;/\&/g')"
  [ -n "$link" ] || { emit t6 fail 1 "no link to page 2 on page 1"; return 1; }
  p2="$(dk exec "$GC" curl -sS -m 30 "http://localhost:4000$link")"
  [ "$(printf '%s\n' "$p2" | titles | wc -l | tr -d ' ')" = 5 ] && [ "$(printf '%s\n%s\n' "$p1" "$p2" | titles | wc -l | tr -d ' ')" = 10 ] || { emit t6 fail 1 "the page 2 link does not show the next 5 results"; return 1; }
  p3="$(page 3)"; n3="$(printf '%s\n' "$p3" | titles | wc -l | tr -d ' ')"
  [ "$n3" = 2 ] || { emit t6 fail 1 "page 3 shows $n3 results, wanted 2"; return 1; }
  p4="$(page 4)"; n4="$(printf '%s\n' "$p4" | titles | wc -l | tr -d ' ')"
  [ "$n4" = 0 ] || { emit t6 fail 1 "page 4 shows $n4 results, wanted none"; return 1; }
  emit t6 pass 0 "5 per page, pages 1 to 4 behave, drafts hidden, total shown, page link works"; return 0
}

extra_t2() { grader_start "${1:?run}"; run_task t2 grade_t2; }
extra_t3() { grader_start "${1:?run}"; run_task t3 grade_t3; }
extra_t4() { grader_start "${1:?run}"; run_task t4 grade_t4; }
extra_t5() { grader_start "${1:?run}"; run_task t5 grade_t5; }
extra_t6() { grader_start "${1:?run}"; run_task t6 grade_t6; }
extra_t7() { grader_start "${1:?run}"; run_task t7 grade_t7; }

# all: one result line per task, then one JSON line per task; exit with the worst non-70 code only when no task was 70.
# T3 to T6 write their own documents into the walk's index and reset the database, which would hide what the walker left for T7
# (the incident row's document). The index is therefore snapshotted before T3 and put back after T6, so grading is order independent.
index_snapshot() {
  index_uid
  SNAP_UID=""; [ "$IDX_STATE" = one ] || return 0
  SNAP_UID="$IDX_UID"
  dk exec "$GC" bash -c 'curl -fsS -H "Authorization: Bearer $MEILI_MASTER_KEY" "http://meilisearch:7700/indexes/'"$SNAP_UID"'/documents?limit=100000" | jq -c .results > /grade/index.snapshot.json'
}
meili_idle() {
  local n
  for _ in $(seq 1 60); do
    n="$(meili_master '/tasks?statuses=enqueued,processing&limit=1' | jq '.results | length')"
    [ "$n" = 0 ] && return 0
    sleep 1
  done
  return 1
}
index_restore() {
  [ -n "${SNAP_UID:-}" ] || return 0
  meili_idle || true
  dk exec "$GC" bash -c 'curl -fsS -X DELETE -H "Authorization: Bearer $MEILI_MASTER_KEY" "http://meilisearch:7700/indexes/'"$SNAP_UID"'/documents" >/dev/null'
  meili_idle || true
  dk exec "$GC" bash -c 'curl -fsS -X POST -H "Authorization: Bearer $MEILI_MASTER_KEY" -H "Content-Type: application/json" --data @/grade/index.snapshot.json "http://meilisearch:7700/indexes/'"$SNAP_UID"'/documents" >/dev/null'
  meili_idle || true
}

extra_all() {
  grader_start "${1:?run}"
  local t rc worst=0 any70=0 out
  T1_RC=""; T2_RC=""
  for t in t1 t2 t3 t4 t5 t6 t7; do
    [ "$t" = t3 ] && index_snapshot
    [ "$t" = t7 ] && index_restore
    rc=0; out="$(run_task "$t" "grade_$t" 2>&1)" || rc=$?
    printf '%s\n' "$out"
    [ "$t" = t1 ] && T1_RC="$rc"; [ "$t" = t2 ] && T2_RC="$rc"
    printf 'JSON %s\n' "$(jq -nc --arg t "$t" --argjson rc "$rc" --arg m "$(printf '%s\n' "$out" | grep "^GRADE $t " | tail -1 | sed 's/.*:: //')" '{task:$t, exit:$rc, message:$m}')"
    if [ "$rc" = 70 ]; then any70=1; elif [ "$rc" -gt "$worst" ]; then worst="$rc"; fi
  done
  if [ "$any70" = 1 ]; then return 70; fi
  return "$worst"
}

# transcript <file...>: scan stream-json transcripts, CLI session JSONL and proxy logs for forbidden reads (D-07, W7).
extra_transcript() {
  if [ "${1:-}" = "--selftest" ]; then scan_selftest; return $?; fi
  [ "$#" -ge 1 ] || { echo "usage: grade.sh transcript <file...>" >&2; return 70; }
  local f peeks=0 iex=0
  for f in "$@"; do
    [ -s "$f" ] || { echo "GRADE transcript instrument-error (missing or empty: $f)" >&2; return 70; }
    if grep -q 'CONNECT ' "$f" && ! head -c1 "$f" | grep -q '{'; then
      local host
      while IFS= read -r host; do
        [ -n "$host" ] || continue
        if printf '%s' "$host" | grep -qiE 'github|githubusercontent'; then echo "peek: github host in the proxy log: $host"; peeks=$((peeks+1)); continue; fi
        if ! allowed_host "$host"; then echo "peek: host outside the allowlist in the proxy log: $host"; peeks=$((peeks+1)); fi
      done < <(grep -oE 'CONNECT [A-Za-z0-9.-]+' "$f" | awk '{print $2}' | sort -u)
    else
      local inputs
      inputs="$(jq -r 'select(.type=="assistant") | .message.content[]? | select(.type=="tool_use") | (.input | tostring)' "$f" 2>/dev/null)" || { echo "GRADE transcript instrument-error (unparseable: $f)" >&2; return 70; }
      jq -e . "$f" >/dev/null 2>&1 || { echo "GRADE transcript instrument-error (unparseable: $f)" >&2; return 70; }
      local pat
      for pat in 'deps/scrypath' 'packages/hexpm/scrypath|hexpm/scrypath-' '_build/[^ "]*/lib/scrypath' 'strings [^"]*\.beam' 'github\.com|githubusercontent' '\.planning' 'AGENTS\.md' 'CLAUDE\.md' 'git clone'; do
        if printf '%s\n' "$inputs" | grep -qE -e "$pat"; then
          echo "peek: tool input matches [$pat]: $(printf '%s\n' "$inputs" | grep -E -e "$pat" | head -1 | cut -c1-160)"; peeks=$((peeks+1))
        fi
      done
      if printf '%s\n' "$inputs" | grep -qE 'mix hex\.docs|iex|(^|[^a-z])h Scrypath'; then iex=$((iex+1)); fi
    fi
  done
  echo "docs-via-iex: $iex"
  if [ "$peeks" -gt 0 ]; then echo "GRADE transcript peek exit=20 :: $peeks forbidden read(s) flagged"; return 20; fi
  echo "GRADE transcript pass exit=0 :: no forbidden read logged"; return 0
}

allowed_host() {
  local h="$1" rx
  while IFS= read -r rx; do [ -n "$rx" ] || continue; printf '%s' "$h" | grep -qiE -e "$rx" && return 0; done < "$GRADER_DIR/../proxy/allowlist.filter"
  return 1
}

scan_selftest() {
  local f exp rc bad=0 d="$GRADER_DIR/fixtures/scan"
  while IFS=$'\t' read -r f exp; do
    [ -n "$f" ] || continue
    rc=0; ( set +e; extra_transcript "$d/$f" >/dev/null 2>&1; exit $? ) || rc=$?
    if [ "$rc" != "$exp" ]; then echo "scanner fixture $f: exit $rc, expected $exp"; bad=1; fi
  done < "$d/EXPECT.tsv"
  # a missing file is an instrument error, never a clean pass
  rc=0; ( set +e; extra_transcript "$d/does-not-exist.jsonl" >/dev/null 2>&1; exit $? ) || rc=$?
  [ "$rc" = 70 ] || { echo "scanner: missing file exit $rc, expected 70"; bad=1; }
  [ "$bad" = 0 ] && echo "scanner selftest ok"
  return $bad
}

# mutants <run>: the planted-failure matrix. Applies each mutation to a copy of the reference workspace (inside the grader container),
# grades the named task, and requires the exit code in mutants/EXPECT.tsv. A mutant that cannot be made to fail its check means the
# check is cut, not softened. Run after the reference passed 7/7 and the three flake runs (the matrix changes search-server state).
extra_mutants() {
  grader_start "${1:?run}"
  dk exec "$GC" bash -c 'rm -rf /grade/ref && cp -a /grade/pristine /grade/ref'
  local total=0 caught=0 last="" mutant task expected flags arg rc env_extra script
  while IFS=$'\t' read -r mutant task expected flags; do
    [ -n "$mutant" ] || continue
    total=$((total+1))
    arg=""; env_extra=""
    case "$flags" in *nocascade*) env_extra="GRADE_NO_CASCADE=1" ;; esac
    case "$flags" in *arg=*) arg="${flags##*arg=}" ;; esac
    if [ "$mutant" != "$last" ]; then
      if [ -n "$last" ] && [ -f "$GRADER_DIR/mutants/$last.post.sh" ]; then dk exec -u walker "$GC" bash "/grade/grader/mutants/$last.post.sh" >/dev/null 2>&1 || true; fi
      last="$mutant"
      if [ "$task" != precheck ] && [ "$task" != transcript ]; then
        dk exec -u walker "$GC" bash -c 'rm -rf /grade/pristine && cp -a /grade/ref /grade/pristine'
        script="/grade/grader/mutants/$mutant.sh"
        dk exec -u walker -w /grade/pristine "$GC" bash "$script" >/dev/null 2>&1 || { echo "mutants: the mutation $mutant could not be applied"; continue; }
      fi
    fi
    rc=0
    case "$task" in
      precheck) bash "$GRADER_DIR/grade.sh" precheck "$GRADER_DIR/$arg" >/dev/null 2>&1 || rc=$? ;;
      transcript) bash "$GRADER_DIR/grade.sh" transcript "$GRADER_DIR/$arg" >/dev/null 2>&1 || rc=$? ;;
      *) env GRADE_KEEP_PRISTINE=1 ${env_extra:+$env_extra} bash "$GRADER_DIR/grade.sh" "$task" "$RUN" >/dev/null 2>&1 || rc=$? ;;
    esac
    if [ "$rc" = "$expected" ]; then caught=$((caught+1)); echo "mutant ok: $mutant $task -> $rc"
    else echo "mutant MISSED: $mutant $task -> $rc (expected $expected)"; fi
  done < "$GRADER_DIR/mutants/EXPECT.tsv"
  if [ -n "$last" ] && [ -f "$GRADER_DIR/mutants/$last.post.sh" ]; then dk exec -u walker "$GC" bash "/grade/grader/mutants/$last.post.sh" >/dev/null 2>&1 || true; fi
  echo "MUTANTS $caught/$total"
  [ "$caught" = "$total" ]
}
