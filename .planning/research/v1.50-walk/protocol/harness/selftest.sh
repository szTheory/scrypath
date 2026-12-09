#!/usr/bin/env bash
# walk.sh selftest <run>: the whole instrument against the reference solution, with no token. Writes runs/selftest/RESULT.md.
# Label: maintainer-side friction evidence, not outside-adopter evidence

selftest_flake_sig() {  # per-task exit codes only, so a changing task id in a message is not a flake
  grep '^JSON ' | sed 's/^JSON //' | jq -r '"\(.task)=\(.exit)"' | tr '\n' ' '
}

selftest_leaks() {  # indexes and canaries left behind by the grader: the grader leaves only the walk's own index
  local r="$1" mk
  mk="$(grep '^MEILI_MASTER_KEY=' "$(raw_dir "$r")/meili.env" | cut -d= -f2-)"
  dk exec "$(n_walker "$r")" true >/dev/null 2>&1 || return 1
  dk run --rm --name "p200-walk-$r-leakcheck" --label "$TASK_LABEL" --network "$(n_net_int "$r")" -e "K=$mk" --entrypoint sh "$IMG_WALKER" -c \
    'curl -fsS -H "Authorization: Bearer $K" http://meilisearch:7700/indexes?limit=100 | jq -r ".results[].uid"' 2>/dev/null | grep -ciE 'canary|grade' || true
}

selftest_stub_launcher() {
  local r="$1" runs ok=1 out
  runs="$(mktemp -d)"
  # 1. a stub walk is refused while protocol/ is dirty (checked without starting anything)
  if [ -n "$(git -C "$REPO" status --porcelain -- "$P")" ]; then echo "stub launcher: protocol is dirty, so a real walk would be refused (expected before the freeze)"; fi
  # 2. a real run refuses the stub
  if WALK_SELFTEST=0 WALK_CLAUDE_STUB=1 bash "$HERE/walk.sh" walk "$r" --check-only >/dev/null 2>&1; then echo "stub launcher: a real run accepted WALK_CLAUDE_STUB"; ok=0; fi
  # 2b. a dirty protocol/ refuses a start (a probe file stands in for an uncommitted change and is removed at once)
  : > "$P/.dirty-probe"
  if WALK_SELFTEST=1 WALK_ALLOW_DIRTY=0 bash "$HERE/walk.sh" walk "$r" --check-only >/dev/null 2>&1; then echo "stub launcher: a dirty protocol was accepted"; ok=0; fi
  rm -f "$P/.dirty-probe"
  # 3. a live object blocks a start
  stack_up "$r" >/dev/null 2>&1 || { echo "stub launcher: stack failed"; rm -rf "$runs"; return 1; }
  if WALK_SELFTEST=1 WALK_ALLOW_DIRTY="${WALK_ALLOW_DIRTY:-0}" bash "$HERE/walk.sh" walk "$r" --check-only >/dev/null 2>&1; then echo "stub launcher: a start was allowed while objects existed"; ok=0; fi
  stack_down "$r" >/dev/null 2>&1
  # 4. the stub walk: capture, redaction, scan, grade
  out="$(WALK_SELFTEST=1 WALK_ALLOW_DIRTY="${WALK_ALLOW_DIRTY:-0}" WALK_CLAUDE_STUB=1 WALK_RUNS_DIR="$runs" bash "$HERE/walk.sh" walk "$r" 2>&1)" || true
  [ -f "$runs/$r/RUN.md" ] || { echo "stub launcher: no RUN.md"; ok=0; }
  [ -s "$runs/$r/transcript.redacted.jsonl" ] || { echo "stub launcher: no redacted transcript"; ok=0; }
  [ -f "$runs/$r/tasks.json" ] || { echo "stub launcher: no tasks.json"; ok=0; }
  grep -q 'maintainer-side friction evidence, not outside-adopter evidence' "$runs/$r/RUN.md" 2>/dev/null || { echo "stub launcher: label missing"; ok=0; }
  [ -z "$(live_objects)" ] || { echo "stub launcher: objects left after the stub walk"; ok=0; }
  # 5. a stub that prints a key-shaped string fails the run and commits nothing
  WALK_SELFTEST=1 WALK_ALLOW_DIRTY="${WALK_ALLOW_DIRTY:-0}" WALK_CLAUDE_STUB=1 STUB_MODE=leak WALK_RUNS_DIR="$runs" bash "$HERE/walk.sh" walk "$r" >/dev/null 2>&1
  [ ! -d "$runs/$r" ] || { echo "stub launcher: a leaking run left a record"; ok=0; }
  # 6. the timeout path and trap teardown
  WALK_SELFTEST=1 WALK_ALLOW_DIRTY="${WALK_ALLOW_DIRTY:-0}" WALK_CLAUDE_STUB=1 STUB_MODE=hang WALK_TIMEOUT_SECONDS=8 WALK_RUNS_DIR="$runs" bash "$HERE/walk.sh" walk "$r" >/dev/null 2>&1
  grep -q '^session_exit: 124' "$runs/$r/RUN.md" 2>/dev/null || { echo "stub launcher: the hang was not cut by the timeout"; ok=0; }
  [ -z "$(live_objects)" ] || { echo "stub launcher: objects left after the timeout run"; ok=0; }
  rm -rf "$runs"
  [ "$ok" = 1 ] || { printf '%s\n' "$out" | tail -5; return 1; }
  echo "stub launcher ok"
}

selftest_run() {
  local r="${1:-r0}" fails=0 res="$W/runs/selftest/RESULT.md" tmp tree rows
  export WALK_SELFTEST=1 KEEP_IMAGES=1
  [ "$(git -C "$REPO" ls-files --error-unmatch "$P/pins.env" >/dev/null 2>&1; echo $?)" = 0 ] || die "protocol is not tracked"
  tmp="$(mktemp -d)"; : > "$tmp/lines"
  rec() { printf '%s\n' "$1" >> "$tmp/lines"; }
  bad() { echo "SELFTEST FAILED: $1"; fails=$((fails+1)); }

  stack_down "$r" >/dev/null 2>&1; stack_up "$r" || die "stack failed"
  # the container half and precheck describe the walker image before the session, so they run before the reference is applied

  if smoke_container "$r" > "$tmp/smoke.out" 2>&1; then rec 'smoke_container_half: ok'; else cat "$tmp/smoke.out"; bad "smoke container half"; fi

  # precheck on a real manifest from this stack
  walker_manifest "$r" > "$tmp/manifest.txt" 2>/dev/null
  if bash "$P/grader/grade.sh" precheck "$tmp/manifest.txt" >/dev/null 2>&1; then rec 'precheck: ok'; else bad "precheck rejected a clean manifest"; fi
  local t
  for t in T1 T2 T3 T4 T5 T6 T7; do ref_apply "$r" "$t" >/dev/null 2>&1 || bad "reference $t did not apply"; done

  # reference and flake: three grading runs in a row on the same containers
  local sigs=() n pass
  for n in 1 2 3; do
    bash "$P/grader/grade.sh" all "$r" > "$tmp/all$n.out" 2>&1 || true
    sigs+=("$(selftest_flake_sig < "$tmp/all$n.out")")
  done
  pass="$(grep -c '^GRADE t[1-7] pass' "$tmp/all1.out")"
  [ "$pass" = 7 ] && rec 'reference: 7/7 pass' || { grep "^GRADE t[1-7] " "$tmp/all1.out" | grep -v " pass " | cut -c1-300; bad "reference passed $pass/7"; }
  [ "${sigs[0]}" = "${sigs[1]}" ] && [ "${sigs[1]}" = "${sigs[2]}" ] && rec 'flake: 3/3 identical' || bad "flake: ${sigs[*]}"
  local line=""; for n in 1 2 3; do line="$line$(grep -c '^GRADE t[1-7] pass' "$tmp/all$n.out")/7 "; done
  rec "flake_runs: ${line% }"
  [ "$(selftest_leaks "$r")" = 0 ] || bad "the grader left canary or grade indexes behind"

  # mutants
  local mout; mout="$(bash "$P/grader/grade.sh" mutants "$r" 2>&1)"; printf '%s\n' "$mout" | grep -E 'MISSED|could not' || true
  rows="$(grep -c . "$P/grader/mutants/EXPECT.tsv")"
  if printf '%s\n' "$mout" | grep -qx "MUTANTS $rows/$rows"; then rec "mutants: $rows/$rows caught"; else bad "mutants: $(printf '%s\n' "$mout" | grep '^MUTANTS')"; fi

  stack_down "$r" >/dev/null 2>&1

  # self-tests that need no stack
  local name cmd
  while IFS='|' read -r name cmd; do
    if bash -c "$cmd" > "$tmp/$name.out" 2>&1; then rec "$name: ok"; else tail -5 "$tmp/$name.out"; bad "$name selftest"; fi
  done <<EOS
scanner|bash $P/grader/grade.sh transcript --selftest
provenance|ELIXIR_ERL_OPTIONS= elixir $P/grader/provenance.exs --selftest
redaction|bash $P/redact.sh --selftest
record|bash $P/check_record.sh --selftest
findings|bash $P/check_findings.sh --selftest
digest|bash $P/grader/digest.sh --selftest
EOS

  if selftest_stub_launcher "$r" > "$tmp/stub.out" 2>&1; then rec 'stub_launcher: ok'; else cat "$tmp/stub.out"; bad "stub launcher"; fi

  stack_down "$r" >/dev/null 2>&1
  KEEP_IMAGES=0 stack_down "$r" >/dev/null 2>&1
  [ -z "$(leftovers)" ] || bad "objects left: $(leftovers | tr '\n' ' ')"

  tree="$(git -C "$REPO" rev-parse "HEAD:${P#"$REPO"/}" 2>/dev/null || echo uncommitted)"
  if [ "$fails" = 0 ]; then
    mkdir -p "$(dirname "$res")"
    {
      echo "# Grader self-test"
      echo "label: maintainer-side friction evidence, not outside-adopter evidence"
      echo "date: $(date -u +%Y-%m-%d)"
      cat "$tmp/lines"
      echo "protocol_tree: $tree"
    } > "$res"
    echo "selftest ok: wrote $res"
  else
    echo "selftest FAILED ($fails); RESULT.md not written"
  fi
  rm -rf "$tmp"
  [ "$fails" = 0 ]
}
