#!/usr/bin/env bash
# Phase 201 lib-behavior-equality check (D-13). Compiles the baseline ref and the head ref of this
# repository, each from a clean `git archive` extracted at the same scratch path, and compares the
# compiled abstract code of every module with annotations mapped to zero and map fields sorted.
# Documentation (@moduledoc, @doc) lives in the Docs chunk, so editing it does not change the result.
#
#   run.sh <repo> <baseline-ref> <head-ref> <scratch-dir>
#
# Exit 0: every module equal. Exit 1: a module differs (named in the output), or no module found.
# Needs the repository's `deps/` directory (run `mix deps.get` first). Writes only under <scratch-dir>.
# `HEAD_PLANT` (optional) is a shell command run in the extracted head tree, used by the self-check.
set -euo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo="$1"; base="$2"; head="$3"; s="$4"
export ASDF_ELIXIR_VERSION="${ASDF_ELIXIR_VERSION:-1.19.0-otp-28}" ASDF_ERLANG_VERSION="${ASDF_ERLANG_VERSION:-28.5}"
deps="$repo/deps"
test -d "$deps" || { echo "no-deps-dir: run mix deps.get in $repo first" >&2; exit 2; }
mkdir -p "$s"
for pair in "$base a" "$head b"; do
  read -r ref tag <<<"$pair"
  rm -rf "${s:?}/tree" && mkdir -p "$s/tree"
  git -C "$repo" archive "$ref" | tar -x -C "$s/tree"
  if [ "$tag" = b ] && [ -n "${HEAD_PLANT:-}" ]; then (cd "$s/tree" && bash -c "$HEAD_PLANT"); fi
  rm -rf "${s:?}/build-$tag"
  (cd "$s/tree" && MIX_ENV=dev MIX_DEPS_PATH="$deps" MIX_BUILD_PATH="$s/build-$tag" mix compile >/dev/null 2>&1) || { echo "compile-failed ref=$ref" >&2; exit 2; }
done
rm -rf "${s:?}/tree"
elixir "$here/compare.exs" "$s/build-a/lib/scrypath/ebin" "$s/build-b/lib/scrypath/ebin"
