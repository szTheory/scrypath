#!/usr/bin/env bash
# Reference T4: add Oban, migrate, run its queues, switch the sync mode.
set -euo pipefail
cd /work
set -a; . /home/walker/connection.env; set +a
mix deps.get
mix ecto.migrate
mix compile
