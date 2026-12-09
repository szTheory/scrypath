# Frozen protocol

Label: maintainer-side friction evidence, not outside-adopter evidence

This directory is frozen by the commit titled `docs(200): freeze walk protocol`. The last commit that touches it must be that
commit. A walk records the protocol tree hash it ran against; `check_record.sh` compares it with this tree. A change after the
freeze is an `amendments/NN-*.md` file naming the runs it affects, not an edit made quietly.

Before a walk: `walk.sh selftest r0` must have written `runs/selftest/RESULT.md` carrying this tree's hash, and the model-bound
smoke must have passed on it.
