#!/usr/bin/env bash
# Record check (D-09, D-10, W6, W12). Usage: check_record.sh [--selftest]   (WALK_DIR_OVERRIDE points it at another walk directory)
# Walked mode: at least two runs with `status: valid` and no NOT-RUN.md. Blocked mode: a NOT-RUN.md holding "not run, token not provided"
# or "blocked on subscription limit window" and fewer than two valid runs. Baselines coexisting with NOT-RUN.md fail; so does a history in
# which NOT-RUN.md once existed without amendments/NN-walks-resumed.md.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LABEL='maintainer-side friction evidence, not outside-adopter evidence'
FREEZE_TITLE='docs(200): freeze walk protocol'
STATUSES=" valid invalid-harness invalid-protocol blocked-limit "
FIELDS=(label status head freeze_commit freeze_time freeze_epoch run_start run_start_epoch protocol_tree walker_image_id prompt_sha256 tasks_sha256 grader_sha256 proxy_allowlist_sha256 token_mode)

check_all() {
  local w="${WALK_DIR_OVERRIDE:-$(cd "$HERE/.." && pwd)}" bad=0 valid=0
  err() { echo "record check: $*"; bad=1; }
  local top; top="$(git -C "$w" rev-parse --show-toplevel)" || { echo "record check: not a git checkout"; return 1; }
  local rel; rel="$(cd "$w" && git rev-parse --show-prefix)"; rel="${rel%/}"
  local ptree_head; ptree_head="$(git -C "$top" rev-parse "HEAD:${rel:+$rel/}protocol" 2>/dev/null)" || ptree_head=""
  # leaks: tracked and untracked files
  if [ -z "${WALK_DIR_OVERRIDE:-}" ] || [ -n "${RECORD_SCAN_LEAKS:-}" ]; then
    LEAKSCAN_DIR="$w" bash "$HERE/leakscan.sh" --committed >/dev/null || err "leakscan --committed found a leak"
    LEAKSCAN_DIR="$w" bash "$HERE/leakscan.sh" --no-index >/dev/null || err "leakscan --no-index found a leak"
  fi
  local d run
  for d in "$w"/runs/*/; do
    [ -d "$d" ] || continue
    run="$(basename "$d")"
    case "$run" in selftest|smoke|s[0-9]*) continue ;; esac
    local rm="$d/RUN.md"
    [ -f "$rm" ] || { err "$run: RUN.md is missing"; continue; }
    local k; for k in "${FIELDS[@]}"; do grep -q "^$k:" "$rm" || err "$run: field $k is missing in RUN.md"; done
    fld() { grep -m1 "^$1:" "$rm" | sed "s/^$1: *//"; }
    grep -qF "$LABEL" "$rm" || err "$run: the label is missing in RUN.md"
    local st; st="$(fld status)"
    case "$STATUSES" in *" $st "*) ;; *) err "$run: status [$st] is not allowed" ;; esac
    [ "$st" = valid ] && valid=$((valid+1))
    local fe re; fe="$(fld freeze_epoch)"; re="$(fld run_start_epoch)"
    if [ -n "$fe" ] && [ -n "$re" ] && [ "$fe" -ge "$re" ] 2>/dev/null; then err "$run: the freeze commit time is not earlier than the run start"; fi
    local fc ptree rec; fc="$(fld freeze_commit)"; rec="$(fld protocol_tree)"
    if git -C "$top" cat-file -e "$fc^{commit}" 2>/dev/null; then
      ptree="$(git -C "$top" rev-parse "$fc:${rel:+$rel/}protocol" 2>/dev/null)"
      [ "$ptree" = "$rec" ] || err "$run: the recorded protocol tree differs from the freeze commit's"
    else
      echo "record check: $run: freeze commit not in history (squash merge?); comparing recorded hashes only"
    fi
    if [ -n "$ptree_head" ] && [ "$ptree_head" != "$rec" ]; then
      grep -lsw -- "$run" "$w"/amendments/*.md >/dev/null 2>&1 || err "$run: HEAD's protocol tree differs from the one recorded and no amendment names this run"
    fi
    case "$st" in
      valid|invalid-protocol) bash "$HERE/check_findings.sh" "$d" >/dev/null || err "$run: findings check failed ($(bash "$HERE/check_findings.sh" "$d" 2>&1 | head -2 | tr '\n' ' '))" ;;
    esac
  done
  local f
  for f in PROTOCOL.md FINDINGS.md HANDOFF-201.md; do
    if [ -f "$w/$f" ]; then grep -qF "$LABEL" "$w/$f" || err "$f does not carry the label"; elif [ "$f" = PROTOCOL.md ]; then err "PROTOCOL.md is missing"; fi
  done
  if [ -f "$w/NOT-RUN.md" ]; then
    grep -qE 'not run, token not provided|blocked on subscription limit window' "$w/NOT-RUN.md" || err "NOT-RUN.md holds neither allowed reason"
    [ "$valid" -lt 2 ] || err "baselines and NOT-RUN.md coexist"
    echo "record check: blocked mode"
  else
    if [ -n "$(git -C "$top" log --all --format=%H -- "${rel:+$rel/}NOT-RUN.md" 2>/dev/null | head -1)" ] && ! ls "$w"/amendments/*-walks-resumed.md >/dev/null 2>&1; then
      err "NOT-RUN.md existed in history and no amendments/NN-walks-resumed.md supersedes it"
    fi
    [ "$valid" -ge 2 ] || err "walked mode needs at least two valid runs (found $valid)"
    echo "record check: walked mode"
  fi
  [ "$bad" = 0 ] && echo "record ok"
  return "$bad"
}

selftest() {
  local t rc=0 repo w g; t="$(mktemp -d)"; repo="$t/repo"; mkdir -p "$repo" && git -C "$repo" init -q && git -C "$repo" config user.email test@example.invalid && git -C "$repo" config user.name selftest-user
  w="$repo/walk"; mkdir -p "$w/protocol" "$w/runs/r1" "$w/runs/r2" "$w/amendments"
  printf 'x\n' > "$w/protocol/pins.env"; printf 'Label: %s\n' "$LABEL" > "$w/PROTOCOL.md"
  git -C "$repo" add -A && git -C "$repo" commit -q -m "$FREEZE_TITLE"
  local fc fe tree; fc="$(git -C "$repo" rev-parse HEAD)"; fe="$(git -C "$repo" show -s --format=%ct HEAD)"; tree="$(git -C "$repo" rev-parse HEAD:walk/protocol)"
  mkrun() {  # mkrun <run> <status> <start-epoch>
    local r="$w/runs/$1"; mkdir -p "$r"
    { echo "# Run $1"; echo "label: $LABEL"; echo "status: $2"; echo "head: $fc"; echo "freeze_commit: $fc"; echo "freeze_time: x"; echo "freeze_epoch: $fe"
      echo "run_start: x"; echo "run_start_epoch: $3"; echo "protocol_tree: $tree"; echo "walker_image_id: sha256:x"; echo "prompt_sha256: x"
      echo "tasks_sha256: x"; echo "grader_sha256: x"; echo "proxy_allowlist_sha256: x"; echo "token_mode: 600"; } > "$r/RUN.md"
    printf '%s\n' '{"type":"user","message":{"content":[{"type":"tool_result","content":"ok text"}]}}' > "$r/transcript.redacted.jsonl"
    jq -nc '[range(1;8) | {task:("T"+tostring), result:"pass", exit:0, stderr:""}]' > "$r/tasks.json"; : > "$r/findings.md"
  }
  mkrun r1 valid $((fe+60)); mkrun r2 valid $((fe+120))
  git -C "$repo" add -A && git -C "$repo" commit -q -m "runs"
  WALK_DIR_OVERRIDE="$w" check_all >/dev/null 2>&1 || { echo "record selftest: the good record failed"; WALK_DIR_OVERRIDE="$w" check_all; rc=1; }
  expect_fail() {  # expect_fail <name> <mutation command>
    local snap; snap="$t/snap-$1"; rm -rf "$snap"; cp -R "$repo" "$snap"
    ( cd "$snap/walk" && eval "$2" )
    if WALK_DIR_OVERRIDE="$snap/walk" RECORD_SCAN_LEAKS=1 check_all >/dev/null 2>&1; then echo "record selftest: [$1] was accepted"; rc=1; fi
  }
  expect_fail leak "printf 'p=/%s%s/someone/x\n' Us ers >> runs/r1/RUN.md"
  expect_fail missing-label "sed -i.bak '/^label:/d' runs/r1/RUN.md"
  expect_fail bad-status "sed -i.bak 's/^status: valid/status: great/' runs/r1/RUN.md"
  expect_fail freeze-after-start "sed -i.bak 's/^run_start_epoch: .*/run_start_epoch: 1/' runs/r1/RUN.md"
  expect_fail one-valid-run "sed -i.bak 's/^status: valid/status: invalid-harness/' runs/r2/RUN.md"
  expect_fail protocol-drift "printf 'changed\n' >> protocol/pins.env && git add -A && git commit -q -m drift"
  expect_fail baselines-and-not-run "printf 'not run, token not provided\n' > NOT-RUN.md"
  expect_fail finding-symptom-absent "printf '### F-r1-01\n- task: T1\n- label: %s\n- symptom_verbatim: not in transcript\n' \"$LABEL\" > runs/r1/findings.md"
  # a blocked record is accepted; superseding it needs the walks-resumed amendment
  local b="$t/blocked"; rm -rf "$b"; cp -R "$repo" "$b"; ( cd "$b/walk" && rm -rf runs/r1 runs/r2 && printf 'not run, token not provided\n' > NOT-RUN.md && git add -A && git commit -q -m blocked )
  WALK_DIR_OVERRIDE="$b/walk" check_all >/dev/null 2>&1 || { echo "record selftest: a blocked record was refused"; rc=1; }
  ( cd "$b/walk" && git rm -q NOT-RUN.md && git commit -q -m resumed )
  if WALK_DIR_OVERRIDE="$b/walk" check_all >/dev/null 2>&1; then echo "record selftest: NOT-RUN.md removed without an amendment was accepted"; rc=1; fi
  g="$b/walk"; ( cd "$g" && mkdir -p runs/r1 runs/r2 && cp -R "$repo/walk/runs/r1/." runs/r1/ && cp -R "$repo/walk/runs/r2/." runs/r2/ && printf 'walks resumed; NOT-RUN.md removed\n' > amendments/01-walks-resumed.md && git add -A && git commit -q -m resumed2 )
  WALK_DIR_OVERRIDE="$g" check_all >/dev/null 2>&1 || { echo "record selftest: the resumed record was refused"; WALK_DIR_OVERRIDE="$g" check_all; rc=1; }
  rm -rf "$t"
  [ "$rc" = 0 ] && echo "record selftest ok"
  return "$rc"
}

case "${1:-}" in
  --selftest) selftest ;;
  "") check_all ;;
  *) echo "usage: check_record.sh [--selftest]" >&2; exit 2 ;;
esac
