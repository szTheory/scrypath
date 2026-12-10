#!/usr/bin/env bash
# Phase 200 walk harness. Usage: walk.sh <up|down|build|cleanup|exec|smoke-container|smoke|walk|capture|grade|selftest|render-check> <run> [...]
# Label: maintainer-side friction evidence, not outside-adopter evidence
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
. "$HERE/lib.sh"
# shellcheck source=stack.sh
. "$HERE/stack.sh"
for f in apply.sh run.sh selftest.sh; do
  # shellcheck disable=SC1090
  [ -f "$HERE/$f" ] && . "$HERE/$f"
done

cmd="${1:-}"; run="${2:-}"
case "$cmd" in
  build)    build_images ;;
  up)       [ -n "$run" ] || die "run id required"; stack_up "$run" ;;
  down)     [ -n "$run" ] || die "run id required"; stack_down "$run" ;;
  cleanup)  cleanup_final "${run:-final}" ;;
  exec)     shift 2; wexec "$run" "$@" ;;
  smoke-container) smoke_container "$run" ;;
  smoke)    smoke_model "$run" ;;
  walk)     walk_run "$run" ;;
  capture)  capture_run "$run" ;;
  grade)    shift 2; grade_run "$run" "$@" ;;
  selftest) selftest_run "$run" ;;
  render-check) render_check "${2:-}" ;;
  _walk_inner) _walk_inner "$run" ;;
  *) echo "usage: walk.sh <up|down|build|cleanup|exec|smoke-container|smoke|walk|capture|grade|selftest|render-check> <run>" >&2; exit 2 ;;
esac
