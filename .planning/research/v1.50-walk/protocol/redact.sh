#!/usr/bin/env bash
# Capture-time redaction (D-09). Raw output never enters the repository; this pass is the only permitted edit and leaves visible markers.
#   redact.sh <raw-file> <out-file> <run>     redact one file; appends counts and the raw sha256 to <out-file>.manifest
#   redact.sh --selftest
# Needles are read at run time and never written anywhere: the login, git user name and email, the remote owner slug, the run's master
# key and walker key (host-side files in the raw directory), the OAuth token value, and generic key shapes. A needle of four characters
# or fewer is matched on word boundaries. Shapes below are spelled with one bracketed character so this file never matches itself.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=harness/lib.sh
. "$HERE/harness/lib.sh"

collect_needles() {  # collect_needles <run> -> lines "kind<TAB>value"
  local run="$1" n url
  n="$(id -un 2>/dev/null)"; [ -n "$n" ] && printf 'account\t%s\n' "$n"
  n="$(git config user.name 2>/dev/null)"; [ -n "$n" ] && printf 'account\t%s\n' "$n"
  n="$(git config user.email 2>/dev/null)"; [ -n "$n" ] && printf 'account\t%s\n' "$n"
  url="$(git -C "$REPO" remote get-url origin 2>/dev/null)"
  [ -n "$url" ] && printf 'account\t%s\n' "$(printf '%s' "$url" | sed -E 's#.*[:/]([^/]+)/[^/]+$#\1#')"
  [ -n "${REDACT_EXTRA_NEEDLE:-}" ] && printf 'key\t%s\n' "$REDACT_EXTRA_NEEDLE"
  local raw="$RAW/$run" v
  if [ -f "$raw/meili.env" ]; then v="$(grep '^MEILI_MASTER_KEY=' "$raw/meili.env" | cut -d= -f2-)"; [ -n "$v" ] && printf 'key\t%s\n' "$v"; fi
  if [ -f "$raw/walker.key" ]; then v="$(cat "$raw/walker.key")"; [ -n "$v" ] && printf 'key\t%s\n' "$v"; fi
  if [ -f "$SECRETS_DIR/walker.env" ]; then v="$(grep '^CLAUDE_CODE_OAUTH_TOKEN=' "$SECRETS_DIR/walker.env" | cut -d= -f2-)"; [ -n "$v" ] && printf 'key\t%s\n' "$v"; fi
  return 0
}

redact_file() {  # redact_file <raw> <out> <run>
  local in="$1" out="$2" run="$3" kind val marker tmp counts=""
  [ -f "$in" ] || { echo "redact: no such file $in" >&2; return 2; }
  tmp="$(mktemp)"; cp "$in" "$tmp"
  while IFS=$'\t' read -r kind val; do
    [ -n "$val" ] || continue
    case "$kind" in key) marker='[REDACTED:key]' ;; *) marker='[REDACTED:account]' ;; esac
    local before
    before="$(N="$val" perl -ne 'BEGIN{$n=$ENV{N}; $c=0} $c++ while (length($n)<=4 ? /\b\Q$n\E\b/g : /\Q$n\E/g); END{print $c}' < "$tmp" 2>/dev/null || echo 0)"
    [ "${before:-0}" = 0 ] && continue
    if [ "${#val}" -le 4 ]; then
      N="$val" M="$marker" perl -pi -e 's/\b\Q$ENV{N}\E\b/$ENV{M}/g' "$tmp"
    else
      N="$val" M="$marker" perl -pi -e 's/\Q$ENV{N}\E/$ENV{M}/g' "$tmp"
    fi
    counts="$counts $kind=$before"
  done < <(collect_needles "$run")
  # path and key shapes (bracketed so this script never matches itself)
  perl -pi -e 's{/Use[r]s/(?:\[REDACTED:account\]|[A-Za-z0-9._-]+)}{[REDACTED:home]}g; s{/hom[e]/(?!walker\b)(?:\[REDACTED:account\]|[A-Za-z0-9._-]+)}{[REDACTED:home]}g; s{sk-an[t]-[A-Za-z0-9_-]+}{[REDACTED:key]}g; s{Beare[r] [A-Za-z0-9._-]{16,}}{Bearer [REDACTED:key]}g; s{gh[p]_[A-Za-z0-9]+}{[REDACTED:key]}g; s{AKI[A][A-Z0-9]{8,}}{[REDACTED:key]}g' "$tmp"
  local hits; hits="$(grep -o '\[REDACTED:[a-z]*\]' "$tmp" | sort | uniq -c | tr '\n' ' ')"
  mv "$tmp" "$out"
  { echo "raw_sha256: $(file_sha "$in")"; echo "redactions:${counts:- none} markers=[${hits}]"; } >> "$out.manifest"
}

selftest() {
  local t rc=0 acct; t="$(mktemp -d)"
  acct="$(id -un)"
  # planted at run time, never as literals
  printf 'hello %s at /%s%s/%s/work and key %s%s%s done\n' "$acct" 'Us' 'ers' "$acct" 'sk-' 'ant' '-api03-abcdefghij' > "$t/raw.txt"
  printf 'also /%s%s/someone/x and /home/walker/ok and a clean line\n' 'ho' 'me' >> "$t/raw.txt"
  printf 'planted-run-secret-value-0123456789\n' >> "$t/raw.txt"
  REDACT_EXTRA_NEEDLE="planted-run-secret-value-0123456789" redact_file "$t/raw.txt" "$t/out.txt" selftest-none
  grep -qF -- "$acct" "$t/out.txt" && { echo "redact selftest: the account name survived"; rc=1; }
  grep -qE '/Use[r]s/|/hom[e]/someone' "$t/out.txt" && { echo "redact selftest: a home path survived"; rc=1; }
  grep -qE 'sk-an[t]-' "$t/out.txt" && { echo "redact selftest: a key shape survived"; rc=1; }
  grep -q 'planted-run-secret-value' "$t/out.txt" && { echo "redact selftest: the run key survived"; rc=1; }
  grep -q '/home/walker/ok' "$t/out.txt" || { echo "redact selftest: the container path was wrongly redacted"; rc=1; }
  grep -q '\[REDACTED:account\]' "$t/out.txt" && grep -q '\[REDACTED:home\]' "$t/out.txt" && grep -q '\[REDACTED:key\]' "$t/out.txt" || { echo "redact selftest: markers missing"; rc=1; }
  grep -q '^raw_sha256: [0-9a-f]\{64\}$' "$t/out.txt.manifest" || { echo "redact selftest: raw sha256 not recorded"; rc=1; }
  rm -rf "$t"
  [ "$rc" = 0 ] && echo "redact selftest ok"
  return "$rc"
}

case "${1:-}" in
  --selftest) selftest ;;
  --function) : ;;   # sourced by walk.sh for redact_file
  "") echo "usage: redact.sh <raw> <out> <run> | --selftest" >&2; exit 2 ;;
  *) redact_file "$1" "$2" "${3:?run}" ;;
esac
