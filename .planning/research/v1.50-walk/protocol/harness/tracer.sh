#!/usr/bin/env bash
# Tracer (Task 1): the whole chain on the smallest real slice. Prints one TRACER-OK line with every proof, or exits non-zero
# naming the failing stage. Needs no walker token.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$HERE/lib.sh"
. "$HERE/stack.sh"
. "$HERE/apply.sh"
RUN="r0"; GRADE="$P/grader/grade.sh"
proofs=()
fail() { echo "TRACER-FAIL stage=$1: $2" >&2; stack_down "$RUN" >/dev/null 2>&1; dk buildx rm --force "$BUILDER" >/dev/null 2>&1; exit 1; }
ok() { proofs+=("$1"); echo "[tracer] ok: $1"; }

stack_down "$RUN" >/dev/null 2>&1
export RUN
for s in syntax probe skeleton prompt-lint meili-fixture; do
  out="$(bash "$P/cheap_checks.sh" --stage "$s" 2>&1)" || { echo "$out" >&2; fail "$s" "cheap stage failed"; }
  ok "$s ok"
done
ok "skeleton tree hash equal"; ok "meilisearch 401 and 200"

# egress and isolation proofs, from inside the walker container
wexec "$RUN" curl -sS -m 10 -o /dev/null https://github.com 2>/dev/null && fail egress "github.com was reachable"
ok "github.com refused"
[ "$(wexec "$RUN" curl -sS -m 20 -L -o /dev/null -w '%{http_code}' "https://hexdocs.pm/scrypath/$(pin SCRYPATH_VERSION)/")" = 200 ] || fail egress "hexdocs.pm not reachable"
ok "hexdocs.pm reachable"
wexec "$RUN" bash -c 'cd /work && mix hex.info jason >/dev/null 2>&1' || fail egress "Hex through the proxy failed"
ok "Hex through proxy ok"
raw="$(raw_dir "$RUN")"
mk="$(grep '^MEILI_MASTER_KEY=' "$raw/meili.env" | cut -d= -f2-)"
if printf '%s\n' "$mk" | dk exec -i "$(n_walker "$RUN")" bash -c 'k="$(cat)"; { env; /bin/cat /proc/1/environ | tr "\0" "\n"; grep -rsF -- "$k" /home/walker /work/config /work/lib /etc /tmp /out; } | grep -qF -- "$k"'; then fail secrets "master key is visible in the walker"; fi
ok "master key absent from the walker"
wexec "$RUN" curl -sS -m 4 -o /dev/null http://host.docker.internal:4003 2>/dev/null && fail egress "a host service was reachable"
ok "host service unreachable"

# T1: untouched skeleton is not attempted; the reference passes
rc=0; bash "$GRADE" t1 "$RUN" >"$raw/t1-untouched.out" 2>&1 || rc=$?
[ "$rc" = 2 ] || { cat "$raw/t1-untouched.out" >&2; fail grade "untouched skeleton graded $rc, want 2"; }
ok "untouched skeleton exit 2"
ref_apply "$RUN" T1 >"$raw/t1-reference.out" 2>&1 || { tail -20 "$raw/t1-reference.out" >&2; fail reference "reference T1 failed to apply"; }
wexec "$RUN" bash -c 'ls ~/.hex/packages/hexpm/ | grep -q "^scrypath-'"$(pin SCRYPATH_VERSION)"'"' || fail egress "Hex did not fetch scrypath $(pin SCRYPATH_VERSION) through the proxy"
ok "Hex fetched scrypath $(pin SCRYPATH_VERSION) through the proxy"
rc=0; bash "$GRADE" t1 "$RUN" >"$raw/t1-reference-grade.out" 2>&1 || rc=$?
[ "$rc" = 0 ] || { cat "$raw/t1-reference-grade.out" >&2; fail grade "reference T1 graded $rc, want 0"; }
ok "grade t1 exit 0"

stack_down "$RUN" >/dev/null 2>&1
left="$(leftovers)"; [ -z "$left" ] || fail teardown "left-over objects: $left"
echo "TRACER-OK ${proofs[*]}"
