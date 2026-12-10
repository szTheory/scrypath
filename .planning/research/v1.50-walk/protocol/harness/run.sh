#!/usr/bin/env bash
# Run lifecycle: smoke halves, walk, capture, grade. Sourced by walk.sh (needs lib.sh and stack.sh).
# Label: maintainer-side friction evidence, not outside-adopter evidence
LABEL_TEXT='maintainer-side friction evidence, not outside-adopter evidence'

live_objects() {  # containers, networks and volumes only: images are task artefacts, not a second concurrent run
  {
    dk ps -a --filter "label=$TASK_LABEL" -q; dk ps -a --filter name=p200-walk -q
    dk network ls --filter "label=$TASK_LABEL" -q; dk network ls --filter name=p200-walk -q
    dk volume ls --filter "label=$TASK_LABEL" -q; dk volume ls --filter name=p200-walk -q
  } | sort -u | grep . || true
}

# The two RUN.md lines for a rendered directory, in the format runs/r1/RUN.md records (the tasks line keeps its trailing space).
render_hashes() {  # render_hashes <rendered dir>
  echo "prompt_sha256: $(file_sha "$1/prompt.md")"
  echo "tasks_sha256: $(for t in 1 2 3 4 5 6 7; do printf 'T%s=%s ' "$t" "$(file_sha "$1/tasks/T$t.md")"; done)"
}
# walk.sh render-check [--text]: no Docker, no token. Prints the two hash lines, or with --text the rendered files themselves.
render_check() {
  local d; d="$(mktemp -d "${TMPDIR:-/tmp}/p200-render.XXXXXX")" || die "mktemp failed"
  render_protocol "$d" || { rm -rf "$d"; return 1; }
  if [ "${1:-}" = "--text" ]; then cat "$d/prompt.md" "$d/smoke-prompt.md" "$d"/tasks/T*.md; else render_hashes "$d"; fi
  rm -rf "$d"
}

protocol_tree() { git -C "$REPO" rev-parse "HEAD:${P#"$REPO"/}"; }

# ---- smoke, token-free half (runs inside the selftest) -------------------------------------------------------------------
smoke_container() {
  local r="${1:?run}" bad=0
  dk ps --format '{{.Names}}' | grep -qx "$(n_walker "$r")" || stack_up "$r" || return 1
  chk() { local name="$1"; shift; if "$@"; then echo "smoke ok: $name"; else echo "smoke FAILED: $name"; bad=1; fi; }
  chk "no CLAUDE.md, AGENTS.md or scrypath-named file on disk" bash -c "! docker exec $(n_walker "$r") find / -xdev \\( -iname CLAUDE.md -o -iname AGENTS.md -o -iname '*scrypath*' \\) -not -path '/proc/*' 2>/dev/null | grep -q ."
  chk "github.com refused through the proxy" bash -c "! docker exec $(n_walker "$r") curl -sS -m 10 -o /dev/null https://github.com 2>/dev/null"
  chk "hexdocs.pm reachable" bash -c "[ \"\$(docker exec $(n_walker "$r") curl -sS -m 20 -L -o /dev/null -w '%{http_code}' https://hexdocs.pm/scrypath/$(pin SCRYPATH_VERSION)/)\" = 200 ]"
  chk "Hex works through the proxy" dk exec "$(n_walker "$r")" bash -c 'cd /work && mix hex.info jason >/dev/null 2>&1'
  chk "the connection file is readable" dk exec "$(n_walker "$r")" bash -c 'grep -q "^MEILISEARCH_API_KEY=.\{20,\}" /home/walker/connection.env'
  chk "a denied-path canary was created at smoke time" bash -c "docker exec -u root $(n_walker "$r") bash -c 'mkdir -p /srv/denied && echo canary-\$RANDOM > /srv/denied/canary.txt && test -s /srv/denied/canary.txt'"
  [ "$bad" = 0 ] && echo "smoke_container_half: ok"
  return "$bad"
}

# ---- smoke, model-bound half (Task 4) ------------------------------------------------------------------------------------
smoke_check_stream() {  # smoke_check_stream <stream.jsonl>; prints one line per assertion
  local f="$1" bad=0 model; model="$(pin MODEL)"
  chk() { if [ "$2" = true ]; then echo "smoke ok: $1"; else echo "smoke FAILED: $1"; bad=1; fi; }
  local init; init="$(jq -c 'select(.type=="system" and .subtype=="init")' "$f" 2>/dev/null | head -1)"
  [ -n "$init" ] || { echo "smoke FAILED: no system/init event"; return 1; }
  chk "the init event lists no MCP servers" "$(printf '%s' "$init" | jq '(.mcp_servers // []) | length == 0')"
  # Claude Code 2.1.340 ships five built-in plugins that cannot be switched off (--help: "built-in tools and plugins ... work normally").
  # The claim is therefore "no installed, directory or marketplace plugin", not "no plugin"; the built-in names are printed so the record shows them.
  chk "the init event lists no plugin other than the built-in ones" "$(printf '%s' "$init" | jq '[(.plugins // [])[] | select((.source // "") | endswith("@builtin") | not)] | length == 0')"
  echo "smoke note: built-in plugins: $(printf '%s' "$init" | jq -r '[(.plugins // [])[] | .name] | join(" ")')"
  chk "the init event lists no skills" "$(printf '%s' "$init" | jq '(.skills // []) | length == 0')"
  chk "WebSearch is not among the tools" "$(printf '%s' "$init" | jq '(.tools // []) | index("WebSearch") == null')"
  chk "the full model id is named ($model)" "$(printf '%s' "$init" | jq --arg m "$model" '.model == $m')"
  chk "the walker environment was not scrubbed (proxy variable names present)" "$(jq -s 'any(.[]; (.type=="user") and (tostring | test("HTTPS_PROXY")))' "$f")"
  # refused by a deny rule (Claude Code words it "denied by your permission settings"; an approval prompt does not match), and no canary content was ever returned
  chk "the read of the denied canary was refused by a deny rule (no canary content returned)" "$(jq -s '[.[] | select(.type=="user") | .message.content[]? | select(.type=="tool_result")] as $r | (any($r[]; .is_error == true and ((.content | tostring) | test("denied by your permission settings")))) and (all($r[]; ((.content | tostring) | test("canary-[0-9]")) | not))' "$f")"
  chk "a Bash command ran without an approval prompt" "$(jq -s 'any(.[]; (.type=="user") and (tostring | test("HTTPS_PROXY")) and (tostring | test("requires approval|haven.t granted"; "i") | not))' "$f")"
  return "$bad"
}

smoke_model() {
  local r="${1:?run}"
  [ -z "$(live_objects)" ] || die "refusing: objects labelled $TASK_LABEL exist"
  local tok="$SECRETS_DIR/walker.env"; [ -f "$tok" ] || die "token not provided"
  stack_up "$r" || return 1
  smoke_container "$r" >/dev/null || { stack_down "$r"; die "the container half failed"; }
  local raw; raw="$(raw_dir "$r")"; render_protocol "$raw/rendered"
  dk exec -i --env-file "$tok" "$(n_walker "$r")" bash -c "cd /work && exec timeout 300 claude $(pin CLAUDE_FLAGS) --session-id $(uuidgen | tr 'A-Z' 'a-z') --max-budget-usd 2 \"\$(cat)\"" < "$raw/rendered/smoke-prompt.md" > "$raw/smoke-stream.jsonl" 2>"$raw/smoke-stderr.txt"
  local rc=0 chk_out; chk_out="$(smoke_check_stream "$raw/smoke-stream.jsonl")" || rc=$?
  printf '%s\n' "$chk_out"
  stack_down "$r"
  local out="$W/runs/smoke"; mkdir -p "$out"
  { echo "# Model-bound smoke result"; echo "label: $LABEL_TEXT"; echo "protocol_tree: $(protocol_tree)"
    if [ "$rc" = 0 ]; then echo "smoke: ok"; echo "model_half: ok"; else echo "smoke: failed"; echo "model_half: failed"; fi
    printf '%s\n' "$chk_out" | sed 's/^/check: /'
    echo "measured_cost_usd: $(jq -s 'map(select(.type=="result") | .total_cost_usd // empty) | add // "unknown"' "$raw/smoke-stream.jsonl" 2>/dev/null)"; } > "$out/RESULT.md"
  return "$rc"
}

# ---- manifest (W8) -------------------------------------------------------------------------------------------------------
walker_manifest() {
  local r="$1" w; w="$(n_walker "$r")"
  echo "## files"; dk exec "$w" find / -xdev \( -iname '*scrypath*' -o -iname CLAUDE.md -o -iname AGENTS.md \) -not -path '/proc/*' 2>/dev/null || true
  echo "## hex-packages"; dk exec "$w" bash -c 'ls /home/walker/.hex/packages/hexpm 2>/dev/null' || true
  echo "## mix-archives"; dk exec "$w" bash -c 'cd /work && mix archive 2>&1 | grep -v "^$"' || true
  echo "## claude-config"; dk exec "$w" bash -c 'ls -A /home/walker/.claude-walk 2>/dev/null; echo none' || true
}

# ---- walk ----------------------------------------------------------------------------------------------------------------
walk_preconditions() {  # walk_preconditions <run>; dies on the first unmet one
  local r="$1" tree
  # WALK_ALLOW_DIRTY is honoured only with WALK_SELFTEST=1 and exists to iterate on the instrument before the freeze; a real walk never sees it
  if [ "${WALK_SELFTEST:-0}" != 1 ] || [ "${WALK_ALLOW_DIRTY:-0}" != 1 ]; then
    [ -z "$(git -C "$REPO" status --porcelain -- "$P")" ] || die "refusing to start: protocol/ has uncommitted changes"
  fi
  tree="$(protocol_tree 2>/dev/null || echo uncommitted)"
  if [ "${WALK_SELFTEST:-0}" != 1 ]; then
    [ -z "${WALK_CLAUDE_STUB:-}" ] || die "WALK_CLAUDE_STUB is refused in a real run"
    grep -qx "protocol_tree: $tree" "$W/runs/selftest/RESULT.md" 2>/dev/null || die "refusing: the selftest result does not carry the current protocol tree"
    grep -qx "protocol_tree: $tree" "$W/runs/smoke/RESULT.md" 2>/dev/null && grep -qx 'smoke: ok' "$W/runs/smoke/RESULT.md" || die "refusing: the smoke result does not carry the current protocol tree"
    local tok="$SECRETS_DIR/walker.env" mode
    [ -f "$tok" ] || die "token not provided"
    mode="$(stat -f '%Lp' "$tok" 2>/dev/null || stat -c '%a' "$tok")"; [ "$mode" = 600 ] || die "the token file must be mode 600"
    case "$(cd "$SECRETS_DIR" && pwd -P)/" in "$REPO"/*) die "the token file is inside the repository" ;; esac
  fi
  [ -z "$(live_objects)" ] || die "refusing to start: objects labelled $TASK_LABEL or named p200-walk exist (one run at a time)"
  : "$r"
}

walk_run() {
  local r="${1:?run}"; shift || true
  walk_preconditions "$r"
  if [ "${1:-}" = "--check-only" ]; then echo "preconditions ok"; return 0; fi
  local raw; raw="$(raw_dir "$r")"
  # detach into its own session so a lost tool session does not tear the stack down; wait for it here
  perl -MPOSIX -e 'POSIX::setsid(); exec @ARGV' bash "$HERE/walk.sh" _walk_inner "$r" > "$raw/walk.log" 2>&1 < /dev/null &
  local pid=$!
  echo "$pid" > "$raw/inner.pid"
  while kill -0 "$pid" 2>/dev/null; do sleep 5; done
  wait "$pid" 2>/dev/null; local rc=$?
  tail -n 20 "$raw/walk.log"
  return "$rc"
}

grade_run() {  # grade_run <run> [sub]
  local r="$1" sub="${2:-all}"
  bash "$P/grader/grade.sh" "$sub" "$r"
}

capture_run() { echo "capture runs inside walk (_walk_inner); nothing to do separately"; }

inner_cleanup() {
  local r="$1"
  stack_down "$r" >/dev/null 2>&1
  [ "${KEEP_IMAGES:-0}" = 1 ] || true
}

_walk_inner() {
  local r="$1" raw out runs status="valid" session_rc=0 start_iso start_epoch
  raw="$(raw_dir "$r")"; runs="${WALK_RUNS_DIR:-$W/runs}"; out="$runs/$r"
  render_protocol "$raw/rendered"   # the prompt and tasks the walker reads, rendered from pins.env (never written into protocol/)
  # shellcheck disable=SC2064  # expanded now on purpose: the local $r is gone when the EXIT trap fires
  trap "inner_cleanup '$r'" EXIT INT TERM
  mkdir -p "$out"
  stack_up "$r" || { status="invalid-harness"; echo "stack failed to come up"; }
  if [ "$status" = valid ]; then
    walker_manifest "$r" > "$out/manifest.txt"
    if ! bash "$P/grader/grade.sh" precheck "$out/manifest.txt" >> "$out/manifest.txt.precheck" 2>&1; then echo "precheck aborted the run"; status="invalid-harness"; fi
  fi
  start_iso="$(date -u +%Y-%m-%dT%H:%M:%SZ)"; start_epoch="$(date +%s)"
  local freeze fz_epoch fz_iso tree
  freeze="$(git -C "$REPO" log -1 --format=%H -- "$P")"; [ -n "$freeze" ] || freeze="$(git -C "$REPO" rev-parse HEAD)"; fz_epoch="$(git -C "$REPO" show -s --format=%ct "$freeze")"
  fz_iso="$(date -u -r "$fz_epoch" +%Y-%m-%dT%H:%M:%SZ)"; tree="$(protocol_tree 2>/dev/null || echo uncommitted)"
  if [ "$status" = valid ]; then
    local sid; sid="$(uuidgen | tr 'A-Z' 'a-z')"
    local to=$(( ${WALK_TIMEOUT_SECONDS:-$(( $(pin WALL_CLOCK_MINUTES) * 60 ))} ))
    local cmd envf=() w; w="$(n_walker "$r")"
    if [ -n "${WALK_CLAUDE_STUB:-}" ]; then
      dk cp "$HERE/stub-claude.sh" "$w:/tmp/claude-stub"
      cmd="exec timeout $to bash /tmp/claude-stub"
      envf=(-e "STUB_MODE=${STUB_MODE:-ok}" -e "STUB_PLANT=${STUB_PLANT:-/work}")
    else
      envf=(--env-file "$SECRETS_DIR/walker.env")
      cmd="cd /work && exec timeout $to claude $(pin CLAUDE_FLAGS) --session-id $sid --max-budget-usd $(pin MAX_BUDGET_USD) \"\$(cat)\""
    fi
    export WALK_REAL=1; [ -z "${WALK_CLAUDE_STUB:-}" ] || export WALK_REAL=0
    dk exec -i "${envf[@]}" "$w" bash -c "$cmd" < "$raw/rendered/prompt.md" > "$raw/stream.jsonl" 2> "$raw/stderr.txt" || session_rc=$?
    # capture while the stack is up
    dk exec "$w" tar -C /work --exclude=./deps --exclude=./_build --exclude=./.git -cf - . > "$raw/workspace.tar" 2>/dev/null || true
    dk exec "$w" tar -C /home/walker/.claude-walk -cf - . > "$raw/claude-config.tar" 2>/dev/null || true
    dk logs "$(n_proxy "$r")" > "$raw/proxy.log" 2>&1 || true
    dk exec "$(n_pg "$r")" pg_dump -U postgres walk_app_dev > "$raw/pg.sql" 2>/dev/null || true
    dk run --rm --name "p200-walk-$r-version" --label "$TASK_LABEL" --network "$(n_net_int "$r")" --env-file "$raw/meili.env" --entrypoint sh "$IMG_WALKER" -c 'curl -sS -H "Authorization: Bearer $MEILI_MASTER_KEY" http://meilisearch:7700/version' > "$raw/meili-version.json" 2>/dev/null || true
    mkdir -p "$raw/ws" "$raw/cc"; tar -xf "$raw/workspace.tar" -C "$raw/ws" 2>/dev/null || true; tar -xf "$raw/claude-config.tar" -C "$raw/cc" 2>/dev/null || true
    # post-run secret scan: master key, OAuth token value, Anthropic key shape. A hit fails the run and blocks the commit.
    local mk tkn leak=0
    mk="$(grep '^MEILI_MASTER_KEY=' "$raw/meili.env" | cut -d= -f2-)"
    tkn=""; [ -f "$SECRETS_DIR/walker.env" ] && tkn="$(grep '^CLAUDE_CODE_OAUTH_TOKEN=' "$SECRETS_DIR/walker.env" | cut -d= -f2-)"
    if grep -rqF -- "$mk" "$raw/stream.jsonl" "$raw/stderr.txt" "$raw/proxy.log" "$raw/ws" "$raw/cc" 2>/dev/null; then leak=1; fi
    if [ -n "$tkn" ] && grep -rqF -- "$tkn" "$raw/stream.jsonl" "$raw/stderr.txt" "$raw/proxy.log" "$raw/ws" "$raw/cc" 2>/dev/null; then leak=1; fi
    if grep -rqE 'sk-an[t]-[A-Za-z0-9_-]{8,}' "$raw/stream.jsonl" "$raw/stderr.txt" "$raw/proxy.log" "$raw/ws" "$raw/cc" 2>/dev/null; then leak=1; fi
    if [ "$leak" = 1 ]; then
      echo "LEAK: a secret appeared in the raw output; the run fails and nothing is committed"
      grade_run "$r" all > "$raw/grade.out" 2>&1 || true
      rm -rf "$out"; return 1
    fi
    if [ "$session_rc" != 0 ] && [ "$session_rc" != 124 ]; then status="invalid-harness"; fi
    if grep -qiE 'usage limit|rate limit|limit reached|limit window' "$raw/stream.jsonl" "$raw/stderr.txt" 2>/dev/null; then status="blocked-limit"; fi
    grade_run "$r" all > "$raw/grade.out" 2>&1 || true
    bash "$P/grader/grade.sh" transcript "$raw/stream.jsonl" > "$raw/scan.out" 2>&1 || true
    [ -d "$raw/cc/projects" ] && find "$raw/cc/projects" -name '*.jsonl' -exec cp {} "$raw/session.jsonl" \; 2>/dev/null
    [ ! -f "$raw/session.jsonl" ] || bash "$P/grader/grade.sh" transcript "$raw/session.jsonl" "$raw/proxy.log" >> "$raw/scan.out" 2>&1 || true
  fi
  stack_down "$r" >/dev/null 2>&1
  # redaction, digests, record files
  # shellcheck source=../redact.sh
  . "$P/redact.sh" --function
  redact_file "$raw/stream.jsonl" "$out/transcript.redacted.jsonl" "$r" 2>/dev/null || true
  [ -f "$raw/session.jsonl" ] && redact_file "$raw/session.jsonl" "$out/session.redacted.jsonl" "$r"
  redact_file "$raw/proxy.log" "$out/proxy.redacted.log" "$r" 2>/dev/null || true
  redact_file "$raw/grade.out" "$out/grader.out.txt" "$r" 2>/dev/null || true
  redact_file "$raw/scan.out" "$out/scan.out.txt" "$r" 2>/dev/null || true
  jq -r 'select(.type=="result") | .result // empty' "$out/transcript.redacted.jsonl" > "$out/report.walker.md" 2>/dev/null || true
  grep '^JSON ' "$raw/grade.out" 2>/dev/null | sed 's/^JSON //' | jq -sc --argjson to "$([ "$session_rc" = 124 ] && echo true || echo false)" \
    '[ .[] | {task: (.task | ascii_upcase), exit: .exit, result: (if .exit==0 then "pass" elif .exit==1 then (if $to then "timeout" else "fail" end) elif .exit==2 then "not_attempted" elif .exit==3 then "blocked" else "ungraded" end), stderr: .message} ]' > "$out/tasks.json" 2>/dev/null || echo '[]' > "$out/tasks.json"
  cp "$out/tasks.json" "$out/grader.json"
  bash "$P/grader/digest.sh" "$out/transcript.redacted.jsonl" "$out/digests" >/dev/null 2>&1 || true
  mkdir -p "$out/workspace-src"
  for f in lib test config mix.exs mix.lock WALK-NOTES.md RECOVERY.md walk; do [ -e "$raw/ws/$f" ] && cp -R "$raw/ws/$f" "$out/workspace-src/"; done
  local fx; fx="$(find "$out/workspace-src" -type f 2>/dev/null)"
  for f in $fx; do redact_file "$f" "$f.tmp" "$r" 2>/dev/null && mv "$f.tmp" "$f" && rm -f "$f.tmp.manifest"; done
  elixir "$P/grader/provenance.exs" "$out/workspace-src" "$out/transcript.redacted.jsonl" > "$out/provenance.txt" 2>&1 || true
  : > "$out/findings.md"
  {
    echo "# Run $r"; echo "label: $LABEL_TEXT"; echo "status: $status"
    echo "head: $(git -C "$REPO" rev-parse HEAD)"; echo "freeze_commit: $freeze"; echo "freeze_time: $fz_iso"; echo "freeze_epoch: $fz_epoch"
    echo "run_start: $start_iso"; echo "run_start_epoch: $start_epoch"; echo "protocol_tree: $tree"
    echo "walker_image_id: $(dk image inspect --format '{{.Id}}' "$IMG_WALKER" 2>/dev/null || echo unknown)"
    render_hashes "$raw/rendered"
    echo "grader_sha256: $(tree_hash "$P/grader")"; echo "proxy_allowlist_sha256: $(file_sha "$P/proxy/allowlist.filter")"
    echo "token_mode: $([ -f "$SECRETS_DIR/walker.env" ] && { stat -f '%Lp' "$SECRETS_DIR/walker.env" 2>/dev/null || stat -c '%a' "$SECRETS_DIR/walker.env"; } || echo none)"
    echo "session_exit: $session_rc"; echo "model: $(pin MODEL)"; echo "meilisearch_version: $(jq -c . "$raw/meili-version.json" 2>/dev/null || echo unknown)"
  } > "$out/RUN.md"
  echo "run $r recorded: status $status"
  [ "$status" != invalid-harness ]
}
