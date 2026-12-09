#!/usr/bin/env bash
# Finding-record check (D-10). Usage: check_findings.sh <run-dir> | --selftest
# A run directory holds findings.md, tasks.json and transcript.redacted.jsonl. Validates: fixed keys per finding block, enums for outcome,
# severity and bucket, the label, the verbatim symptom as a substring of the redacted transcript, one tasks.json row per task, and
# a finding for every failed or timed-out task. grader_defect records (### GD- blocks) stay apart from the walker buckets.
set -uo pipefail
LABEL='maintainer-side friction evidence, not outside-adopter evidence'
KEYS=(task label symptom_verbatim anchor pages_read attempts outcome grader severity bucket reproduced seen_in_runs disposition)
OUTCOMES=" resolved_by_docs resolved_by_guess resolved_by_peek unresolved false_completion "
SEVERITIES=" blocker workaround confusion nit "
BUCKETS=" library_bug docs_gap app_error environment needs_info "
RESULTS=" pass fail timeout not_attempted harness_error blocked ungraded "

check_run() {
  local d="$1" bad=0 f="$1/findings.md" tj="$1/tasks.json" tr="$1/transcript.redacted.jsonl"
  err() { echo "findings check: $*"; bad=1; }
  [ -f "$f" ] || { echo "findings check: $f is missing"; return 1; }
  [ -f "$tj" ] || { echo "findings check: $tj is missing"; return 1; }
  [ -f "$tr" ] || { echo "findings check: $tr is missing"; return 1; }
  jq -e 'type == "array" and length == 7' "$tj" >/dev/null 2>&1 || err "tasks.json must be an array with one row per task (7 rows)"
  local plain; plain="$(mktemp)"; jq -r '.. | strings' "$tr" > "$plain" 2>/dev/null || true
  local failed_tasks; failed_tasks="$(jq -r '.[]? | select(.result == "fail" or .result == "timeout") | .task' "$tj" 2>/dev/null)"
  local r; for r in $(jq -r '.[]?.result' "$tj" 2>/dev/null); do case "$RESULTS" in *" $r "*) ;; *) err "tasks.json result [$r] is not an allowed value" ;; esac; done
  local blocks; blocks="$(mktemp -d)"
  awk -v d="$blocks" '/^### (F|GD)-/ { n++; name=$2; gsub(/[^A-Za-z0-9_-]/,"",name); file=d "/" n "-" name } file { print > file }' "$f"
  local b name cnt=0 tasks_with_finding=""
  for b in "$blocks"/*; do
    [ -f "$b" ] || continue
    cnt=$((cnt+1)); name="$(basename "$b")"
    get() { grep -m1 "^- $1:" "$b" | sed "s/^- $1: *//; s/^|$//"; }
    case "$name" in
      *-GD-*|*GD-*)
        [ -n "$(get task)" ] || err "$name: task missing"
        [ -n "$(get symptom_verbatim)" ] || err "$name: symptom_verbatim missing"
        [ -z "$(get bucket)" ] || err "$name: a grader_defect record must not carry a walker bucket"
        continue ;;
    esac
    local k; for k in "${KEYS[@]}"; do grep -q "^- $k:" "$b" || err "$name: key $k is missing"; done
    [ "$(get label)" = "$LABEL" ] || err "$name: the label is missing or altered"
    case "$OUTCOMES" in *" $(get outcome) "*) ;; *) err "$name: outcome [$(get outcome)] is not an allowed value" ;; esac
    case "$SEVERITIES" in *" $(get severity) "*) ;; *) err "$name: severity [$(get severity)] is not an allowed value" ;; esac
    case "$BUCKETS" in *" $(get bucket) "*) ;; *) err "$name: bucket [$(get bucket)] is not an allowed value" ;; esac
    local sym; sym="$(get symptom_verbatim)"
    if [ -z "$sym" ] || { ! grep -qF -- "$sym" "$tr" && ! grep -qF -- "$sym" "$plain"; }; then err "$name: the symptom is not a substring of the redacted transcript"; fi
    tasks_with_finding="$tasks_with_finding $(get task)"
  done
  local t; for t in $failed_tasks; do case " $tasks_with_finding " in *" $t "*) ;; *) err "task $t failed or timed out and has no finding" ;; esac; done
  rm -rf "$blocks" "$plain"
  [ "$bad" = 0 ] && echo "findings ok ($d: $cnt block(s))"
  return "$bad"
}

selftest() {
  local t rc=0 good; t="$(mktemp -d)"; good="$t/good"; mkdir -p "$good"
  printf '%s\n' '{"type":"user","message":{"content":[{"type":"tool_result","content":"** (Mix) the dependency is not available"}]}}' > "$good/transcript.redacted.jsonl"
  jq -nc '[range(1;8) | {task:("T"+tostring), result:(if . == 3 then "fail" else "pass" end), exit:(if . == 3 then 1 else 0 end), stderr:""}]' > "$good/tasks.json"
  cat > "$good/findings.md" <<EOT
### F-r1-01
- task: T3
- label: $LABEL
- symptom_verbatim: the dependency is not available
- anchor: transcript L1
- pages_read: [https://hexdocs.pm/scrypath/0.4.1/golden-path.html]
- attempts: 2
- outcome: unresolved
- grader: fail(t3, exit 1)
- severity: blocker
- bucket: docs_gap
- reproduced: not run
- seen_in_runs: [r1]
- disposition:
EOT
  check_run "$good" >/dev/null || { echo "findings selftest: the good record failed"; rc=1; }
  mut() {  # mut <name> <sed-script on findings.md> -> must fail
    local m="$t/m-$1"; rm -rf "$m"; cp -R "$good" "$m"; sed -i.bak "$2" "$m/findings.md"; rm -f "$m/findings.md.bak"
    if check_run "$m" >/dev/null; then echo "findings selftest: [$1] was accepted"; rc=1; fi
  }
  mut bad-enum 's/^- severity: blocker/- severity: disaster/'
  mut bad-bucket 's/^- bucket: docs_gap/- bucket: grader_defect/'
  mut bad-outcome 's/^- outcome: unresolved/- outcome: shrug/'
  mut missing-label 's/^- label: .*/- label: friction/'
  mut missing-key '/^- anchor:/d'
  mut symptom-absent 's/^- symptom_verbatim: .*/- symptom_verbatim: this text is nowhere in the transcript/'
  local nf="$t/m-nofinding"; rm -rf "$nf"; cp -R "$good" "$nf"; : > "$nf/findings.md"
  if check_run "$nf" >/dev/null; then echo "findings selftest: a failed task without a finding was accepted"; rc=1; fi
  rm -rf "$t"
  [ "$rc" = 0 ] && echo "findings selftest ok"
  return "$rc"
}

case "${1:-}" in
  --selftest) selftest ;;
  "") echo "usage: check_findings.sh <run-dir> | --selftest" >&2; exit 2 ;;
  *) check_run "$1" ;;
esac
