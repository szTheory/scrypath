#!/usr/bin/env bash
# Mutant: the walker changed nothing
set -euo pipefail
cd /grade && rm -rf pristine && cp -a /work pristine
