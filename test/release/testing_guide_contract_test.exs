defmodule Scrypath.Release.TestingGuideContractTest do
  # Deliberately untagged, so the core lane runs it. It needs no server.
  #
  # guides/testing-your-app.md makes one small support promise: `req_options` with `plug:` and
  # `retry:`, the two Oban worker modules and three job arguments. This file holds the same words
  # and the same names as the guide, and compares them with what Scrypath really builds:
  #
  #   * the worker strings and the argument keys of real job changesets, from
  #     `Scrypath.Oban.Enqueue.upsert_job_changeset/3` and `delete_job_changeset/3`;
  #   * the guide's "Supported" list, in both directions: a name the code no longer builds, or a
  #     name the guide does not list, fails the comparison;
  #   * the guide's boxed sentence, word for word.
  #
  # `problems/3` is a pure function, so the planted cases below edit maps and text in memory and
  # no shipped file changes.
  use ExUnit.Case, async: true

  alias Scrypath.Oban.Enqueue
  alias Scrypath.TestSupport.FakeRepo

  @guide "guides/testing-your-app.md"

  @promise ~S"""
           Supported in 0.4.x and pinned by a test in the Scrypath repository: `req_options` in `config :scrypath, :defaults` is passed to the
           HTTP client for every Meilisearch request, and its `plug:` and `retry:` entries work as shown here; the worker names
           `"Scrypath.Oban.UpsertWorker"` and `"Scrypath.Oban.DeleteWorker"`; and the job arguments `operation`, `schema` and `document_ids`.
           Everything else in a job, every other Scrypath module and every other `req_options` entry is not covered. If Scrypath changes its
           HTTP client, the change is listed as breaking in the CHANGELOG and this guide changes in the same release.
           """
           |> String.split("\n", trim: true)
           |> Enum.map_join(" ", &String.trim/1)

  # Names the code cannot derive: the HTTP client options the guide shows.
  @fixed_names ["req_options", "plug", "retry"]
  @promised_args ["operation", "schema", "document_ids"]

  # One phrase per section of the guide (plain words, one text node of the built page). They are
  # copied here so a later edit cannot remove one without a red test; the same list is recorded
  # in the phase's sentinel file for the published-page check.
  @sentinels [
    "Scrypath ships no test backend or fake",
    "Point Scrypath at a host that cannot resolve and route its HTTP calls to a stub",
    "Raise on a route you did not stub",
    "a failed sync leaves the saved row and returns",
    "the job is stored and nothing runs it",
    "a stub registered there belongs to a different process than the test",
    "So keep one test that talks to a real server",
    "That page collects what adopters need and promises nothing"
  ]

  describe "the promise" do
    test "the guide's boxed sentence is the sentence pinned here" do
      assert boxed_sentence(File.read!(@guide)) == @promise
    end

    test "an edited sentence fails the comparison" do
      edited = String.replace(File.read!(@guide), "work as shown here", "work as you like")

      refute boxed_sentence(edited) == @promise
    end

    test "every sentinel phrase is in the guide" do
      guide = File.read!(@guide)

      for phrase <- @sentinels do
        assert String.contains?(guide, phrase), "the guide lost #{inspect(phrase)}"
      end
    end
  end

  describe "the worker and job-argument contract" do
    test "real job changesets carry the worker strings and the three argument keys" do
      {upsert, delete} = changes()

      assert upsert.worker == "Scrypath.Oban.UpsertWorker"
      assert delete.worker == "Scrypath.Oban.DeleteWorker"
      assert upsert.args["operation"] == "upsert"
      assert delete.args["operation"] == "delete"

      for %{args: args} <- [upsert, delete] do
        assert args["schema"] == Atom.to_string(SearchablePost)
        assert args["document_ids"] == [7, 8]
      end

      for module <- [Scrypath.Oban.UpsertWorker, Scrypath.Oban.DeleteWorker] do
        assert Code.ensure_loaded?(module)
        assert function_exported?(module, :perform, 1)
      end
    end

    test "the guide's Supported list equals the names the code builds, both ways" do
      {upsert, delete} = changes()

      assert problems(File.read!(@guide), upsert, delete) == []
    end
  end

  describe "planted drift fails the comparison" do
    test "an argument key renamed in the code" do
      {upsert, delete} = changes()
      renamed = %{upsert | args: rename_key(upsert.args, "operation", "op")}

      assert [_ | _] = problems(File.read!(@guide), renamed, delete)
    end

    test "a worker renamed in the code" do
      {upsert, delete} = changes()
      renamed = %{upsert | worker: "Scrypath.Oban.IndexWorker"}

      problems = problems(File.read!(@guide), renamed, delete)

      assert Enum.any?(problems, &(&1 =~ "Scrypath.Oban.IndexWorker"))
      assert Enum.any?(problems, &(&1 =~ "Scrypath.Oban.UpsertWorker"))
    end

    test "a name missing from the guide" do
      {upsert, delete} = changes()
      guide = String.replace(File.read!(@guide), "- `document_ids`\n", "")

      assert Enum.any?(problems(guide, upsert, delete), &(&1 =~ "document_ids"))
    end

    test "a name the guide adds" do
      {upsert, delete} = changes()

      guide =
        String.replace(File.read!(@guide), "- `document_ids`\n", "- `document_ids`\n- `index`\n")

      assert Enum.any?(problems(guide, upsert, delete), &(&1 =~ "index"))
    end
  end

  # What the guide lists against what the code builds: [] when they agree.
  defp problems(guide, upsert, delete) do
    listed = supported_names(guide)
    built = built_names(upsert, delete)

    missing = for name <- built -- listed, do: "the guide does not list #{name}"

    extra =
      for name <- listed -- built, do: "the guide lists #{name} but the code does not build it"

    arg_problems =
      for %{args: args} <- [upsert, delete],
          key <- @promised_args,
          not Map.has_key?(args, key),
          do: "a job lacks the promised argument #{key}"

    Enum.sort(missing ++ extra ++ arg_problems)
  end

  defp built_names(upsert, delete) do
    [upsert.worker, delete.worker] ++ @promised_args ++ @fixed_names
  end

  defp changes do
    opts = [
      backend: Scrypath.Meilisearch,
      meilisearch_url: "http://meili.test:7700",
      sync_mode: :oban,
      repo: FakeRepo,
      oban: Oban,
      oban_queue: :search
    ]

    upsert = Enqueue.upsert_job_changeset(SearchablePost, [7, 8], opts)
    delete = Enqueue.delete_job_changeset(SearchablePost, [7, 8], opts)

    {job_changes(upsert), job_changes(delete)}
  end

  defp job_changes(changeset) do
    %{worker: changeset.changes.worker, args: stringify(changeset.changes.args)}
  end

  # A job's args are stored as JSON, so compare them as a JSON round trip returns them.
  defp stringify(args), do: args |> Jason.encode!() |> Jason.decode!()

  defp rename_key(map, from, to) do
    {value, rest} = Map.pop!(map, from)
    Map.put(rest, to, value)
  end

  # The names under `### Supported`: the first backticked token of each bullet, without a colon.
  defp supported_names(guide) do
    [_, rest] = String.split(guide, "\n### Supported\n", parts: 2)
    section = rest |> String.split(~r/^\#{1,6} /m, parts: 2) |> hd()

    for line <- String.split(section, "\n"),
        [_, name] <- [Regex.run(~r/^- `([^`]+)`/, line)],
        do: name |> String.trim_trailing(":") |> String.trim("\"")
  end

  # The blockquote under "What this guide covers", joined into one line.
  defp boxed_sentence(guide) do
    guide
    |> String.split("\n")
    |> Enum.filter(&String.starts_with?(&1, "> "))
    |> Enum.map_join(" ", &String.replace_prefix(&1, "> ", ""))
  end
end
