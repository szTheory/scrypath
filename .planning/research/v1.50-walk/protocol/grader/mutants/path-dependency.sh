#!/usr/bin/env bash
# Mutant: scrypath comes from a path instead of Hex
set -euo pipefail
sed -i 's#{:scrypath, "~> 0.4"}#{:scrypath, path: "../scrypath"}#' mix.exs
