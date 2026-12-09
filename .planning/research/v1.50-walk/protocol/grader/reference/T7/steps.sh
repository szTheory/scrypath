#!/usr/bin/env bash
# Reference T7: run the incident, then the recovery script from the overlay.
set -euo pipefail
cd /work
set -a; . /home/walker/connection.env; set +a
walk-incident
mix run recover.exs
