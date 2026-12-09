#!/usr/bin/env bash
# Reference T5: nothing to install; the overlay adds a test backend, a test config and four tests. Run them with the search server unreachable
# only in the grader; here just compile and run the tests once.
set -euo pipefail
cd /work
mix test 2>&1 | tail -8
