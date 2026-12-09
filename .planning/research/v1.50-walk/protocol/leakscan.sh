#!/usr/bin/env bash
# Leak scan for everything under the walk directory (B1, W10).
#   --no-index   scan the working tree including untracked and modified files (run BEFORE every commit)
#   --committed  scan tracked files (post-commit check)
#   --selftest   plant leaks at run time in a temporary directory outside the repository
# Every secret and home-path shape below is spelled with one bracketed character so this file never matches itself.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WALK_DIR="${LEAKSCAN_DIR:-$(cd "$HERE/.." && pwd)}"
REPO_ROOT="$(git -C "$WALK_DIR" rev-parse --show-toplevel)"

SHAPES=(
  'sk-an[t]-'
  'Beare[r] [A-Za-z0-9._-]{16,}'
  'gh[p]_[A-Za-z0-9]{6,}'
  'AKI[A][A-Z0-9]{8,}'
  '/Use[r]s/[A-Za-z]'
  '/hom[e]/[a-z]'
)

needles() {
  local n url
  n="$(id -un 2>/dev/null)"; [ -n "$n" ] && printf '%s\n' "$n"
  n="$(git config user.name 2>/dev/null)"; [ -n "$n" ] && printf '%s\n' "$n"
  n="$(git config user.email 2>/dev/null)"; [ -n "$n" ] && printf '%s\n' "$n"
  url="$(git -C "$REPO_ROOT" remote get-url origin 2>/dev/null)"
  [ -n "$url" ] && printf '%s\n' "$url" | sed -E 's#.*[:/]([^/]+)/[^/]+$#\1#'
  return 0
}

# scan_dir <dir> <mode:index|tracked> ; prints findings, returns 1 when any
scan_dir() {
  local dir="$1" mode="$2" hits=0 out s n
  local gargs=(-nI)
  local base=(git)
  if [ "$mode" = index ]; then gargs+=(--no-index); fi
  cd "$dir" || return 2
  for s in "${SHAPES[@]}"; do
    out="$("${base[@]}" grep "${gargs[@]}" -E -e "$s" -- . 2>/dev/null | grep -v '/home/walker' )"
    if [ -n "$out" ]; then printf 'LEAK shape [%s]:\n%s\n' "$s" "$out"; hits=1; fi
  done
  while IFS= read -r n; do
    [ -n "$n" ] || continue
    [ "${#n}" -ge 3 ] || continue
    if [ "${#n}" -le 4 ]; then
      out="$("${base[@]}" grep "${gargs[@]}" -iw -F -e "$n" -- . 2>/dev/null)"
    else
      out="$("${base[@]}" grep "${gargs[@]}" -i -F -e "$n" -- . 2>/dev/null)"
    fi
    if [ -n "$out" ]; then printf 'LEAK needle (value not printed): %s hit(s)\n' "$(printf '%s\n' "$out" | grep -c .)"; hits=1; fi
  done < <(needles)
  return $hits
}

selftest() {
  local t rc=0 fail=0
  t="$(mktemp -d)" || return 2
  mkdir -p "$t/clean" "$t/dirty"
  printf 'nothing to see here\nrun as /home/walker\n' > "$t/clean/a.txt"
  scan_dir "$t/clean" index >/dev/null || { echo "selftest: clean file reported"; fail=1; }
  # planted shapes, built at run time from pieces
  printf 'k=%s%s%s\n' 'sk-' 'ant' '-api03-abcdef' > "$t/dirty/key.txt"
  printf 'h: %s%s%s%s\n' 'Bear' 'er ' 'abcdefghijklmnop' 'qrstuv' > "$t/dirty/bearer.txt"
  printf 'g=%s%s%s\n' 'gh' 'p_' 'abcdefghij1234' > "$t/dirty/gh.txt"
  printf 'a=%s%s%s\n' 'AKI' 'A' 'ABCDEFGH12345678' > "$t/dirty/aws.txt"
  printf 'p=/%s%s/%s/x\n' 'Us' 'ers' 'someone' > "$t/dirty/mac.txt"
  printf 'p=/%s%s/%s/x\n' 'ho' 'me' 'someone' > "$t/dirty/linux.txt"
  printf '%s\n' "$(id -un)" > "$t/dirty/needle.txt"
  local f
  for f in key bearer gh aws mac linux needle; do
    mkdir -p "$t/one_$f"; cp "$t/dirty/$f.txt" "$t/one_$f/"
    if scan_dir "$t/one_$f" index >/dev/null; then echo "selftest: planted $f not reported"; fail=1; fi
  done
  rm -rf "$t"
  [ "$fail" = 0 ] && echo "leakscan selftest ok"
  return $fail
}

case "${1:---no-index}" in
  --selftest) selftest; exit $? ;;
  --no-index) scan_dir "$WALK_DIR" index; rc=$? ;;
  --committed) scan_dir "$WALK_DIR" tracked; rc=$? ;;
  *) echo "usage: leakscan.sh --no-index|--committed|--selftest" >&2; exit 2 ;;
esac
[ "$rc" = 0 ] && echo "leakscan ok ($1)"
exit "$rc"
