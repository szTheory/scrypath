# 201 discuss A: content and test design of `guides/testing-your-app.md`

Decision point: what the guide teaches with no new public API, how it is proven offline, and what it promises. Lenses: adopter,
API steward, QA, docs writer, security, OSS maintainer. Evidence labels: **R** = ran in a scratch copy (Elixir 1.19.0/OTP 28, locked
Req 0.7.5, Oban 2.24.2, Plug 1.20.4, SQLite), **V** = read in code or vendored docs, **U** = not verified.

## 1. What I ran (scratch copy under the session scratchpad, nothing in the repo changed)

One ExUnit file on a SQLite sandbox repo, Oban `testing: :manual` (Lite engine), the golden-path schema and context, and a 22-line
Req.Test plug. All green (**R**):

- Inline `publish_post` (upsert, task poll), `search_posts` with `result.records` hydrated from the Repo, inline `delete_record`.
- `sync_mode: :oban` enqueues; `assert_enqueued worker: Scrypath.Oban.UpsertWorker, queue: :search, args: %{operation: "upsert", schema: "Elixir.MyApp.Blog.Post", document_ids: [id]}` matches although the job carries 9 keys (subset match).
- `perform_job(Scrypath.Oban.UpsertWorker, job.args)` and `DeleteWorker` return `:ok` and hit the stub. The worker gets its config from
  `config :scrypath, :defaults`, so `req_options` set in `config/test.exs` reaches workers; job args never carry `req_options` (**V**).
- Stub returning 500: inline gives `{:error, {:http_error, 500, body}}` (the row is already saved); a POST is not retried.
- Task route removed from the stub: the plug raises `CaseClauseError` inside the code under test, so the test fails loudly. A
  catch-all that raises with the route in the message is better (below).
- `use Oban.Testing, repo: MyApp.Repo` without `engine:` also works on SQLite, so the harness needs no rewrite of that line.
- `mix run --no-start` starts in 1.2 s; an ExUnit run inside it that calls `System.halt/1` is a clean subprocess (**R**).
- Nested `ExUnit.run()` inside a test also works but prints the planted failure into the real log. Not recommended.

## 2. Decisions

### (a) Mechanisms the guide may teach TODAY

| Teach (supported) | Evidence |
| --- | --- |
| `config :scrypath, :defaults, req_options: [plug: {Req.Test, MyApp.Meili}, retry: false], inline_poll_interval: 1, meilisearch_url: "http://meili.test:7700"` in `config/test.exs`; `Req.Test.stub/2` per test; `plug` in test deps (Phoenix apps have it) | R |
| Inline upsert, search with hydration from the Repo, delete, error path (`assert {:error, _}`, never the reason shape) | R |
| Oban `testing: :manual`, `use Oban.Testing`, `assert_enqueued`, `perform_job/2` for upsert and delete, `{:error, _}` on a 500 | R |
| Sandbox ownership: stubs and sandbox belong to the test process; `Req.Test.allow/3` for spawned processes (Req.Test docs) | V |
| One tagged live smoke test against a keyed Meilisearch (a stub proves your logic, not the wire; the 0.4.0 bug is the example) | prep C |

Leave out, and say so in a "not covered" list: `meilisearch_client:` (internal client contract, needs many callbacks; only
`drift-recovery.md` mentions it); custom `backend:` modules or `Scrypath.Backend` (moduledoc says "not a stable extension API");
`testing: :inline` and `Oban.drain_queue` (not run by us; `:inline` skips the unique policy); asserting the full args map, the index
name, `document_count`, or the `Scrypath.Operations.Result` fields; relevance, filters and ranking (a stub cannot show them);
calling `Worker.perform/1` with atom-key args (our own worker tests do; real jobs are JSON, `perform_job` re-encodes: **V**).

**Does teaching `req_options` create an implicit public-API promise? Yes, a small one, and it is not new code.** The key is already
validated config (`Scrypath.Options`, "passed through to Meilisearch transport calls"), forwarded by reindex and the operator tasks,
and used by our own tests, but no HexDocs page names it, and README says the transport is internal. Documenting it turns that into a
promise. Recommendation: teach it, and ask the maintainer to confirm once (it is an authority question under FLOW-02), because the
alternatives are worse: a fake HTTP server needs a listening port and a server dependency (deps has no Bandit or Cowboy; r2 wrote 60
lines); wrapping your own boundary behind a Mox behaviour is good advice but does not run Scrypath at all, so it cannot meet success
criterion 1. Exact promise (one box in the guide, same words in the contract test):

> Supported in 0.4.x and pinned by a test in the Scrypath repository: `req_options` in `config :scrypath, :defaults` is passed to the
> HTTP client for every Meilisearch request, and its `plug:` and `retry:` entries work as shown here; the worker modules
> `Scrypath.Oban.UpsertWorker` and `Scrypath.Oban.DeleteWorker`; and the job arguments `operation`, `schema` and `document_ids`.
> Everything else in a job, every other Scrypath module and every other `req_options` entry is not covered. If Scrypath changes its
> HTTP client, the change is listed as breaking in the CHANGELOG and this guide changes in the same release.

Confidence 0.65. Would change it: maintainer says no (then ship the Mox-your-boundary guide plus the keyed smoke test, say plainly
that Scrypath has no offline seam, and mark criterion 1 as not met); a plan to replace Req in 0.x (then promise only `plug:`);
Req.Test exposing a problem on the 0.6.1 floor (**U**: only 0.7.5 was run; `stub/2` and `json/2` exist since Req 0.4.0).

### (b) Stub shape

Inside the guide, as one copy-paste module, about 25 lines (**R**, under the 30-line ADR line of prep C section 8, and `perform_job` works,
so no `Scrypath.Testing` ADR):

```elixir
defmodule MyApp.MeiliStub do
  def stub(opts \\ []) do
    test = self()
    hits = Keyword.get(opts, :hits, [])
    fn conn ->
      send(test, {:meili, conn.method, conn.request_path, conn.body_params})
      case {conn.method, conn.path_info} do
        {"GET", ["tasks", uid]} -> Req.Test.json(conn, %{"uid" => String.to_integer(uid), "status" => "succeeded"})
        {"POST", ["indexes", _, "documents" | _]} -> Req.Test.json(conn, %{"taskUid" => 1, "status" => "enqueued"})
        {"POST", ["indexes", _, "search"]} -> Req.Test.json(conn, %{"hits" => hits, "page" => 1, "hitsPerPage" => 20, "totalHits" => length(hits)})
        other -> raise "unstubbed Meilisearch call: #{inspect(other)}"
      end
    end
  end
end
```

It lives in `test/support/`, not in the package (no new module, nothing shipped). Rules in the guide: the catch-all raises, never
returns 200; the host is `.test` (RFC 6761), so a leaked request cannot reach a server; no API key in test config (Oban mode rejects
a per-call key anyway); tests assert on `{:meili, "POST", "/indexes/" <> _, _}`, not on the index name. Adding a route for settings,
multi-search or reindex is the adopter's call; the guide says so.

### (c) Extracted-fence root test

Reuse `Scrypath.TestSupport.Guides` (`fences`, `fence!`, `rename`) and the `guide_release_eval.exs` subprocess precedent.

- `test/support/testing_guide_eval.exs`: run as `mix run --no-start` (MIX_ENV=test) by the test. It reads the guide, takes the schema and
  context fences from `golden-path.md` (single source, already byte-pinned to siblings), the config, stub and two test-module fences from
  the testing guide, renames `MyApp`, evaluates the config fence with `Config.Reader.eval!`, starts a SQLite repo with the `posts` and
  `oban_jobs` tables and `Oban` (Lite, `testing: :manual`), defines `MyApp.DataCase` (sandbox checkout, as `phx.gen` writes it), compiles
  the fences, runs `ExUnit.run()` and halts with its exit code. Closed list, stated at the top like `guide_path_live_test.exs`: rename,
  repo and tables, DataCase, Oban start. No guide code is altered.
- `test/release/testing_guide_run_test.exs` (untagged, core lane, no network): (1) green run exits 0 and reports an exact test count
  (guards a vacuous run); (2) planted: the `["tasks", uid]` clause removed from the stub fence in memory, run must exit non-zero with
  `unstubbed Meilisearch call` and `tasks` in the output; (3) planted: the `documents` route removed, the Oban tests fail; (4) the
  harness has no network: the config host is `meili.test`, and a planted run with the `plug:` entry removed must fail on the transport.
  The live smoke fence is compiled and counted as excluded, never run. About 4 subprocess runs at 2 to 4 s.
- A static twin in the style of `guide_harness_contract_test.exs`: the eval script calls only the allowed functions and edits guide text
  only through `Guides.rename`. Keep it small: check call sites, not every literal.

### (d) Worker and job-argument contract

`test/release/testing_guide_contract_test.exs` (untagged, no server). It builds real changesets with
`Scrypath.Oban.Enqueue.upsert_job_changeset/3` and `delete_job_changeset/3` (existing `FakeRepo` and `SearchablePost`, `sync_mode: :oban`)
and asserts `worker` is `"Scrypath.Oban.UpsertWorker"` or `"Scrypath.Oban.DeleteWorker"`, `args["operation"]` is `"upsert"` or `"delete"`,
`args["schema"] == Atom.to_string(schema)`, `args["document_ids"]` is the id list, and that both modules export `perform/1`. It parses
the guide's "Supported" list (names in backticks under one heading) and requires equality with that set in both directions, so a
renamed key or a new promised key fails. Planted cases pass edited maps and guide text to the pure check function (no shipped file
changed). Why this is a light promise: these strings are already persisted in `oban_jobs`, so renaming them would orphan queued jobs
(the code keeps a legacy-snapshot path for the same reason): **V**.

### (e) HexDocs wiring and docs contracts

- `mix.exs`: add `"guides/testing-your-app.md"` to `extras` and to `groups_for_extras` under **"Guides by task"**, last, after
  `common-mistakes.md` (list order must equal extras order). Not "Operate and recover": that group is production operations. Group name
  and member list are pinned in `test/release/package_metadata_test.exs` (the top table and the extras-order test): edit that pin.
- `test/scrypath/docs_contract_test.exs`: add the path to `@guide_paths` (hygiene scan) and a `assert_docs_extras` line; it runs in the
  `package` lane, so run it by name. `forbidden_phrases_contract_test` already fails an unlisted `guides/*.md` and scans prose: avoid
  "quickly", "in seconds", "real-time", "playbook". Links are checked by `shipped_docs_contract_test`.
- Check before pushing: `mix docs --warnings-as-errors`, `mix test test/scrypath/docs_contract_test.exs test/release`, `mix format --check-formatted`.
- Link from `golden-path.md` "What is next", `sync-modes-and-visibility.md` and one line in `support-and-compatibility.md` (the single
  support authority) so the supported surface is stated where adopters look for it.

### (f) F-02 question: mention a future supported seam?

No. Default confirmed, confidence 0.8. The guide states what exists, lists "not covered", and says "Scrypath ships no test backend or
fake" in plain words. It names no future item (a future promise in shipped docs is a promise; `scope-and-reopen-policy.md` governs
reopening). One line points to `outside-adopter-intake.md` for an adopter who needs more: that collects demand without promising.
Would change it: the maintainer asks for a roadmap line, or the rerun of T5 shows adopters still reach for a fake server.

## 3. Guide outline (about 220 lines of prose and code)

1. **What this guide covers** and the supported-surface box (the exact promise above, plus the "not covered" list).
2. **Setup**: `plug` in test deps; `config/test.exs` fence (`req_options`, `inline_poll_interval`, `meilisearch_url`, `config :my_app, Oban, testing: :manual`).
3. **The stub**: the module above; three rules (raise on unknown routes, `.test` host, no key).
4. **Inline**: test-module fence: publish records an upsert and saves the row; search returns hydrated records from the Repo (stub gives `hits` for the inserted id); delete; error path (500: `{:error, _}`, row saved, so say what that means).
5. **Oban**: test-module fence: `sync_mode: :oban` with `oban_queue`; `assert_enqueued worker:, queue:, args: %{operation:, schema: Atom.to_string(Post), document_ids:}`; `perform_job` upsert and delete; `{:error, _}` on 500; why `:manual`.
6. **Processes and async**: sandbox and `Req.Test` follow the test process; `Req.Test.allow/3`; do not set `Application` env per test.
7. **One live smoke test**: tagged `:integration`, keyed server, points to golden path; what stubs cannot prove.
8. **Not covered** and where to ask.

## 4. Patterns, anti-patterns, lessons

- Patterns: stub at the wire (Req.Test), your own behaviour at your boundary (Mox "explicit contracts", V as general practice), `perform_job` over `perform` (JSON re-encode, V), `testing: :manual` (Oban docs, V), one live smoke.
- Anti-patterns and footguns: catch-all 200 stub; stub that always says "succeeded"; default Req retry makes a failing `GET /tasks` wait seconds (use `retry: false`); default poll interval adds 100 ms per inline call; the golden path hardcodes `sync_mode:` per call, so test config cannot flip it and every writing test needs the stub; stubs in `setup_all` or seeds (other processes); asserting the whole args map; `Application.put_env` in async tests.
- Other libraries (U, from memory and prep C, not re-fetched): Searchkick runs real Elasticsearch and toggles callbacks per test; meilisearch-rails has `synchronous: true`; Scout ships a collection engine; elasticsearch-elixir injects a mock API module. Lesson: a shipped fake engine carries a parity cost forever; a wire stub is cheaper and proves less, so pair it with the live smoke.

## 5. Adversarial pass

- "Documenting `req_options` is new public API." True in effect; hence the one-time confirmation and the narrow `plug:`/`retry:` wording.
- "A stub teaches wire shapes, which Meilisearch can change." The extracted test plus the keyed smoke bound the drift; the stub covers four routes.
- "A subprocess is heavy." About 10 s total, and the precedent exists; nested `ExUnit.run` pollutes logs.
- "The harness's SQLite repo is not Postgres." The guide uses `MyApp.Repo` only; SQL Sandbox and `Oban.Testing` behave the same (**R** on SQLite, **U** on Postgres; the example app's Postgres lane could host a second run later).
- "Group in Operate." No: it is a task page.

## 6. Risks

Confirm-once on `req_options` wording (maintainer); Req 0.6.1 floor unrun; harness drift if `guide_release_eval.exs` and the new script diverge (share a helper only if a third user appears: copy-paste first); `mix run` subprocess needs `MIX_ENV=test` and a built `_build` (same as the golden-path test); the guide must not repeat golden-path code (parity test covers copies).
