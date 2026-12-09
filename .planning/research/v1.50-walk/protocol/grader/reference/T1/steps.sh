#!/usr/bin/env bash
# Reference T1 (adopter steps from the scrypath 0.4.1 golden path), run as the walker user in the walk workspace.
set -euo pipefail
cd /work
set -a; . /home/walker/connection.env; set +a
mix deps.get
mix ecto.create
mix ecto.migrate
mix compile
mix run -e '{:ok, _} = Scrypath.apply_settings(WalkApp.Blog.Post)'
