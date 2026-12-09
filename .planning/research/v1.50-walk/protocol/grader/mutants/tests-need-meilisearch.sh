#!/usr/bin/env bash
# Mutant: the tests talk to the real search server
set -euo pipefail
sed -i '/search_backend: WalkApp.FakeBackend/d' config/test.exs
! grep -q FakeBackend config/test.exs
