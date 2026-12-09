#!/usr/bin/env bash
# Reference T6: the overlay adds the LiveView and the route; compile it.
set -euo pipefail
cd /work
mix compile
