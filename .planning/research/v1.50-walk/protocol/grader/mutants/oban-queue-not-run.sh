#!/usr/bin/env bash
# Mutant: the queue the jobs use is not run by the application
set -euo pipefail
sed -i 's/queues: \[default: 10, scrypath: 10\]/queues: [default: 10]/' config/config.exs
grep -q 'queues: \[default: 10\]' config/config.exs
