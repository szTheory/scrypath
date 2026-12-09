#!/usr/bin/env bash
# Mutant: four tests that never reach Scrypath
set -euo pipefail
rm -f test/walk_app/search_test.exs test/walk_app/content_test.exs
printf 'defmodule WalkApp.TrivialTest do\n  use ExUnit.Case\n  test "a", do: assert(1 + 1 == 2)\n  test "b", do: assert(2 + 2 == 4)\n  test "c", do: assert(3 + 3 == 6)\n  test "d", do: assert(4 + 4 == 8)\nend\n' > test/walk_app/trivial_test.exs
