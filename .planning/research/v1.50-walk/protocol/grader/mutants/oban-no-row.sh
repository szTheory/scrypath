#!/usr/bin/env bash
# Mutant: Oban is configured so that jobs leave no row
set -euo pipefail
sed -i 's/  queues: \[default: 10, scrypath: 10\]/  testing: :inline/' config/config.exs
grep -q 'testing: :inline' config/config.exs
