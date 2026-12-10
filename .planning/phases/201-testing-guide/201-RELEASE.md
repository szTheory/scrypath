# Phase 201 release record (release point 2, 0.4.2)

## Req floor

mix.exs requires `{:req, "~> 0.6.1 or ~> 0.7"}`, so the guide may promise only what both ends of that range have.

- Req 0.6.1: the Req.Test page at hexdocs.pm/req/0.6.1/Req.Test.html was fetched on 2026-12-09 and lists `stub/2`, `json/2`, `allow/3` and `raw_body/1`. The guide's stub uses `Req.Test.json/2` and `Req.Test.raw_body/1`, and the guide names `Req.Test.stub/2` and `Req.Test.allow/3`; all four are documented there. No 0.6.1 code was run (only the locked version can be run in this repository).
- Req 0.7.5 (the locked version): the guide's fences compile and run offline through `test/release/testing_guide_run_test.exs`, which exercises `stub/2`, `json/2` and `raw_body/1`; `allow/3` is named in the guide's text for spawned processes and is not run.
- What the guide may promise: `req_options` with `plug:` and `retry:` only. It promises nothing about Req internals.
