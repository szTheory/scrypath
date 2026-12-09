#!/usr/bin/env bash
# Per-task digests (W13): findings are authored from these, with transcript line anchors, never from the raw multi-MB transcript.
#   digest.sh <redacted-transcript.jsonl> <out-dir>     writes T1.digest.md .. T7.digest.md
#   digest.sh --selftest
# A digest lists, in order: tool calls, every URL fetched (with its version segment, including the
# scrypath.hexdocs.pm/<version>/ redirect form), every error line with its transcript line number, and the walk-tN tag boundaries.
# Tasks are bounded by `git tag walk-tN` commands in Bash inputs: events before walk-t1 belong to T1, events after walk-tN to T(N+1).
set -euo pipefail

digest() {
  local in="$1" out="$2"
  [ -s "$in" ] || { echo "digest: missing or empty transcript" >&2; return 70; }
  mkdir -p "$out"
  jq -nR -r '
    [inputs] | to_entries[] | (.key + 1) as $n | (.value | fromjson? ) as $j | select($j != null) |
    ($j.message.content? // [])[]? |
    if .type == "tool_use" then
      ((.input | tostring) as $in
       | "\($n)\ttool\t\(.name) \($in | .[0:300])",
         ( $in | [match("https?://[^ \"\\\\)]+"; "g").string] | .[] | "\($n)\turl\t\(.)" ),
         ( if ($in | test("git tag walk-t[0-9]")) then "\($n)\ttag\t\($in | capture("git tag walk-t(?<t>[0-9])").t)" else empty end ))
    elif .type == "tool_result" then
      ((.content | if type == "array" then map(.text? // "") | join("\n") else (. // "" | tostring) end) as $c
       | ( $c | split("\n")[] | select(test("(^|[^a-z])(error|Error|\\*\\* \\(|undefined|not found|failed|invalid_|Could not)")) | "\($n)\terror\t\(.[0:240])" ))
    else empty end
  ' "$in" 2>/dev/null | awk -F'\t' -v out="$out" '
    BEGIN { task = 1 }
    {
      line = $1; kind = $2; text = $3
      f = out "/T" task ".digest.md"
      if (!(f in seen)) { seen[f] = 1; printf "# Task T%d digest (lines anchor the redacted transcript)\n\nLabel: maintainer-side friction evidence, not outside-adopter evidence\n\n", task > f }
      if (kind == "tag") { printf "- L%s TAG walk-t%s (boundary)\n", line, text >> f; close(f); task = text + 1; next }
      printf "- L%s %s: %s\n", line, kind, text >> f
      close(f)
    }
  '
  local t any=0
  for t in 1 2 3 4 5 6 7; do [ -f "$out/T$t.digest.md" ] && any=1; done
  [ "$any" = 1 ] || { echo "digest: no events found" >&2; return 70; }
}

selftest() {
  local t d; t="$(mktemp -d)"; d="$t/out"
  {
    printf '%s\n' '{"type":"assistant","message":{"content":[{"type":"tool_use","name":"Bash","input":{"command":"curl -sL https://scrypath.hexdocs.pm/0.4.1/golden-path.html"}}]}}'
    printf '%s\n' '{"type":"user","message":{"content":[{"type":"tool_result","content":"** (Mix) Could not resolve dependency"}]}}'
    printf '%s\n' '{"type":"assistant","message":{"content":[{"type":"tool_use","name":"Bash","input":{"command":"git add -A && git commit -m task && git tag walk-t1"}}]}}'
    printf '%s\n' '{"type":"assistant","message":{"content":[{"type":"tool_use","name":"Bash","input":{"command":"curl -sL https://hexdocs.pm/scrypath/0.4.1/sync-modes-and-visibility.html"}}]}}'
  } > "$t/in.jsonl"
  digest "$t/in.jsonl" "$d"
  local bad=0
  grep -q 'url: https://scrypath.hexdocs.pm/0.4.1/golden-path.html' "$d/T1.digest.md" || { echo "digest selftest: redirect-form URL missing"; bad=1; }
  grep -q 'L2 error' "$d/T1.digest.md" || { echo "digest selftest: error line with its line number missing"; bad=1; }
  grep -q 'TAG walk-t1' "$d/T1.digest.md" || { echo "digest selftest: tag boundary missing"; bad=1; }
  grep -q 'url: https://hexdocs.pm/scrypath/0.4.1/sync-modes' "$d/T2.digest.md" || { echo "digest selftest: second task not split"; bad=1; }
  rm -rf "$t"
  [ "$bad" = 0 ] && echo "digest selftest ok"
  return "$bad"
}

case "${1:-}" in
  --selftest) selftest ;;
  *) digest "${1:?transcript}" "${2:?out dir}" ;;
esac
