#!/usr/bin/env bash
# Mutant: search_posts returns a hard-coded post
set -euo pipefail
perl -0pi -e 's/def search_posts\(text, opts \\\\ \[\]\) do.*?\n  end\n\n  defp backend/def search_posts(_text, _opts \\\\ []), do: {:ok, %{records: [%Post{id: 0, title: "hard coded", status: "published"}]}}\n\n  defp backend/s' lib/walk_app/content.ex
grep -q 'hard coded' lib/walk_app/content.ex
