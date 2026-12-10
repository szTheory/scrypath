#!/usr/bin/env bash
# Shared helpers for the Phase 200 walk harness. Source this file; do not run it.
# Label: maintainer-side friction evidence, not outside-adopter evidence
# shellcheck disable=SC2034  # the variables below are used by the scripts that source this file

LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
P="$(cd "$LIB_DIR/.." && pwd)"                 # protocol directory
W="$(cd "$P/.." && pwd)"                       # walk directory
REPO="$(git -C "$W" rev-parse --show-toplevel)"
TASK_LABEL="scrypath.task=p200-walk"
RAW="${P200_RAW_DIR:-$HOME/.cache/scrypath-walk}"
SECRETS_DIR="${SCRYPATH_WALK_SECRETS:-$HOME/.config/scrypath-walk}"
BUILDER="p200-walk-builder"
IMG_WALKER="p200-walk-image:walk"
IMG_PROXY="p200-walk-proxy:walk"

# Always real Docker, never an alias; one place to change if needed.
dk() { docker "$@"; }

die() { echo "FATAL: $*" >&2; exit 1; }
say() { echo "[walk] $*"; }

pin() { grep -m1 "^$1=" "$P/pins.env" | cut -d= -f2-; }

# The library version is written once, in pins.env. prompt.md, smoke-prompt.md and tasks/T1.md carry the placeholder
# @SCRYPATH_VERSION@; render_protocol writes the rendered copies to a directory outside protocol/ (never into it).
# The replacement keeps every other byte, so at an unchanged pin the rendered files hash like the files a run recorded earlier.
render_protocol() {  # render_protocol <dir>
  local d="$1" v f c; v="$(pin SCRYPATH_VERSION)"
  [ -n "$v" ] || die "SCRYPATH_VERSION missing from pins.env"
  mkdir -p "$d/tasks"
  for f in prompt.md smoke-prompt.md tasks/T1.md tasks/T2.md tasks/T3.md tasks/T4.md tasks/T5.md tasks/T6.md tasks/T7.md; do
    c="$(cat "$P/$f"; printf x)"; c="${c%x}"; printf '%s' "${c//@SCRYPATH_VERSION@/$v}" > "$d/$f"
  done
}
# The dots of the pinned version escaped for a regular expression: once for a plain ERE, doubled for text inside a double-quoted shell string.
pin_re() { pin SCRYPATH_VERSION | sed 's/[.]/\\./g'; }
pin_lockver() { pin SCRYPATH_VERSION | sed 's/[.]/\\\\./g'; }
# The ERE that matches the scrypath line of a mix.lock for the pinned version.
lock_pattern() { printf '"scrypath": \\{:hex, :scrypath, "%s"' "$(pin_re)"; }
# Subcommand of grade.sh (via its extra_ dispatch): print the pattern and stop, without the PASS epilogue.
extra_lock-pattern() { lock_pattern; printf '\n'; exit 0; }

sha256_of() {
  if command -v sha256sum >/dev/null 2>&1; then sha256sum | cut -d' ' -f1; else shasum -a 256 | cut -d' ' -f1; fi
}
file_sha() { sha256_of < "$1"; }

# Deterministic tree hash: sha256 over the sorted relative file list plus each file's sha256 (not a git hash).
tree_hash() {
  local d="$1"
  ( cd "$d" && find . -type f | LC_ALL=C sort | while IFS= read -r f; do printf '%s  %s\n' "$(file_sha "$f")" "$f"; done ) | sha256_of
}

raw_dir() { mkdir -p "$RAW"; chmod 700 "$RAW"; mkdir -p "$RAW/$1"; chmod 700 "$RAW/$1"; echo "$RAW/$1"; }

n_net_int() { echo "p200-walk-$1-int"; }
n_net_ext() { echo "p200-walk-$1-ext"; }
n_proxy()   { echo "p200-walk-$1-proxy"; }
n_pg()      { echo "p200-walk-$1-pg"; }
n_meili()   { echo "p200-walk-$1-meili"; }
n_walker()  { echo "p200-walk-$1-walker"; }
n_vol_pg()  { echo "p200-walk-$1-pgdata"; }
n_vol_meili() { echo "p200-walk-$1-meilidata"; }

# Every object carrying the task label or a p200-walk name, by kind. Prints ids/names, nothing when clean.
leftovers() {
  {
    dk ps -a --filter "label=$TASK_LABEL" -q
    dk ps -a --filter name=p200-walk -q
    dk network ls --filter "label=$TASK_LABEL" -q
    dk network ls --filter name=p200-walk -q
    dk volume ls --filter "label=$TASK_LABEL" -q
    dk volume ls --filter name=p200-walk -q
    dk image ls --filter "label=$TASK_LABEL" -q
    dk image ls --filter reference='p200-walk*' -q
  } | sort -u | grep . || true
}

wexec() { local r="$1"; shift; dk exec "$(n_walker "$r")" "$@"; }

# Pinned image references that may have been pulled by this task (only these are ever removed as "pulled").
pinned_refs() { for k in ELIXIR_IMAGE MEILI_IMAGE POSTGRES_IMAGE ALPINE_IMAGE NODE_IMAGE; do pin "$k"; done; }

# Remove pinned base images that were absent before the task (pre-run `docker images -q` snapshot).
remove_pulled_images() {
  local pre="$RAW/pre-images.txt" ref id
  [ -f "$pre" ] || { say "no pre-run image snapshot; keeping pulled images"; return 0; }
  while IFS= read -r ref; do
    id="$(dk image inspect --format '{{.Id}}' "$ref" 2>/dev/null | sed 's/^sha256://' | cut -c1-12)" || true
    [ -n "$id" ] || continue
    if ! grep -qx "$id" "$pre"; then
      say "removing pulled image $ref ($id)"; dk image rm "$ref" >/dev/null 2>&1 || true
    fi
  done < <(pinned_refs)
}
