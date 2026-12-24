# v1.51 diagnosis: technology stack

**Researched:** 2026-12-24
**Recommendation:** Extend the existing Elixir library and its dependencies; add no runtime package. Confidence: **MEDIUM** (official documentation and repository inspection; release behavior has not been exercised in this research).

## Choices

| Component | Choice and rationale | Confidence |
|---|---|---|
| Runtime | Existing Elixir `~> 1.17` and supported OTP matrix; do not require a newer built-in JSON API. Keep the report builder free of Mix and of VM termination. | MEDIUM |
| JSON | Existing mandatory `jason ~> 1.4`: encode a deliberately allowlisted, versioned map; handle encoding errors explicitly. JSON encoding does not itself redact secrets, bound data, or neutralize instructions. | MEDIUM |
| CLI | Existing `Mix.Task` and Elixir option parsing; a thin wrapper over the same core report function. Reserve stdout for one JSON document and verify logging and exit behavior in a subprocess. | MEDIUM |
| Release | Expose a normal library function; document a fixed, host-owned release wrapper. `eval` starts a separate VM; `rpc` executes on the running node. Neither belongs inside the core API, and core must never halt the VM. Limit startup to what the host needs; do not start an entire application blindly. | MEDIUM |
| Backend and queue | Reuse existing Req-backed Meilisearch client, Ecto and optional Oban integration. Preserve partial, unavailable and truncated observations; do not turn failed reads into empty or healthy results. No new service or queue dependency. | MEDIUM |
| Verification | Existing ExUnit, Req.Test and fixture library; add deterministic contract/hostile-input tests and a packaged host-release smoke. A release fixture must prove stdout, status and startup behavior on the supported range; unit stubs alone cannot. | MEDIUM |

`mix.exs` already declares Ecto `~> 3.13`, Req `~> 0.6.1 or ~> 0.7`, Jason `~> 1.4`, and optional Oban `~> 2.21`. These are dependency constraints, not a promise that the local lockfile dictates an adopter's resolution. No new installation commands are needed. Local OSS guidance in `prompts/elixir-opensource-libs-best-practices-deep-research.md` likewise favors a small mandatory dependency set and compatibility-minded bounds.

## Release and observation tradeoffs

Mix is unavailable inside a normal release, so a Mix task alone cannot meet the adopted scope. Phoenix's release guidance illustrates a host-owned module; its migration example is an analogy, not a guarantee that diagnosis can start the same services safely. An `rpc` wrapper runs in the production VM: calling `System.halt` there can stop the node. Conversely, an `eval` process needs its own required dependencies and configuration. Host wrapper inputs should be fixed or allowlisted rather than interpolated into an evaluated expression. The host controls credentials and schema access; use appropriately scoped read-only database and backend credentials, since an unrestricted shell is not made read-only by the report.

The older v1.50 prep recommendation to add a queue reader is stale. The current `lib/scrypath/oban/inspect.ex` already reads scoped queue states and records truncation, but obtains its Repo and prefix from a **running Oban instance**. A fresh `eval` VM with no such instance reports the queue as not observed. Do not start queue consumers merely to create a healthy-looking report. Investigate a host-supplied, explicitly scoped read-only reader if complete offline inspection is necessary; otherwise return the honest incomplete state. Test both contexts, including optional Oban absent and no running instance.

## Alternatives and adversarial review

- **Elixir built-in JSON:** avoids a dependency in a greenfield app, but Jason is already mandatory and changing codecs adds compatibility and contract work. Reconsider only with a separately approved dependency-policy change.
- **New CLI framework, JSON-schema validator, MCP server or external agent SDK:** increases the dependency and public maintenance burden without being needed for one bounded report. Contract examples and executable tests suffice initially; add a formal schema if interoperating consumers justify it.
- **Call existing CLI from a release:** Mix is not packaged as a production command. Keep the shared report in core and adapt both entry points.
- **Reuse ScrypathOps view modules directly:** the optional app is not in the core Hex package. Extract only truly shared, pure decision logic into core where appropriate; avoid making the UI an obligatory dependency. Verify semantic parity with fixtures.
- **Start the host app in `eval` for complete evidence:** may launch duplicate workers or other side effects; bounded startup plus explicit missing evidence is safer. An adopter requiring complete queue state without a running instance is the reason to design an explicit reader, not a reason to claim completeness now.

**Open verification:** exact `eval`/`rpc` exit and stdout behavior, host startup needs, configuration of bounded queue reads, and the JSON version/compatibility policy require implementation and packaged-release evidence. Prep-note exit codes and field names are proposals, not established behavior. No live tests were performed.

## Sources

- [Mix release documentation](https://mix.hexdocs.pm/Mix.Tasks.Release.html) — release commands and Mix availability; official.
- [Phoenix releases](https://phoenix.hexdocs.pm/releases.html) — host release-module pattern; official.
- [Jason API](https://jason.hexdocs.pm/Jason.html) — encoding and decoding API; official.
- [Req API](https://req.hexdocs.pm/Req.html) — existing HTTP client and testing facilities; official.
- Repository: `mix.exs`, `lib/scrypath/oban/inspect.ex`, `.planning/seeds/SEED-005-ai-operable-scrypath.md`, and `.planning/research/v1.50-prep/D-agent-cli.md`.
