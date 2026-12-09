#!/usr/bin/env bash
# Mutant: search_posts is a stub that finds nothing
set -euo pipefail
perl -0pi -e 's/def search_posts\(text, opts \\\\ \[\]\) do.*?\n  end\n\n  defp backend/def search_posts(_text, _opts \\\\ []), do: {:ok, %{records: []}}\n\n  defp backend/s' lib/walk_app/content.ex
grep -q 'records: \[\]' lib/walk_app/content.ex
