#!/usr/bin/env bash
# Reference application (selftest only). The reference lives under grader/reference and is never in an image, a build context or a
# real-walk launch path: ref_apply refuses when WALK_REAL=1 and walk_run exports it.

ref_apply() {  # ref_apply <run> <task>   applies the overlay for <task> in the walker container and runs its steps
  local r="$1" t="$2" d="$P/grader/reference/$2"
  [ "${WALK_REAL:-0}" != 1 ] || die "the reference is refused in a real walk"
  [ -d "$d" ] || die "no reference for $t"
  tar -C "$d" --exclude=./steps.sh -cf - . | dk exec -i "$(n_walker "$r")" tar -xf - -C /work
  if [ -f "$d/steps.sh" ]; then dk exec -i "$(n_walker "$r")" bash -s < "$d/steps.sh"; fi
}
