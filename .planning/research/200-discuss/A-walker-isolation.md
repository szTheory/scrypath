# 200-A: running the blind walker and keeping it honest

2026-12-09. Decision point: isolation and execution mechanism for the Phase 200 walk. Researched, not run: no container started, no walker tokens spent. Facts marked V were read from `claude --help` (installed 2.1.340), the Claude Code docs (headless, devcontainer, sandboxing, network-config, env-vars) or Hex/Docker output today; U means unverified until the smoke run below.

## 1. Recommendation (confidence 0.8)

Run the walker as `claude -p` inside a throwaway Docker container on a private Docker network, with an allowlisting forward proxy as its only way out, and with Meilisearch and Postgres as sidecars on the same private network. Nothing from the host is mounted except a write-only output directory. The walker gets a dedicated, spend-capped credential, a pinned CLI and model, `--bare`, and a read-only managed-settings file baked into the image.

Why this and not the alternatives:
- **Host `claude -p` with a scratch `HOME`/cwd (rejected).** `--bare` skips CLAUDE.md, memory, hooks and MCP (V), but the process still runs as the maintainer's user: the repo is one `cat` away, `host.docker.internal` and localhost services are reachable, and the macOS Seatbelt sandbox only covers Bash subprocesses, allows host reads by default and does not govern WebFetch (V). Isolation would rest on a prompt rule.
- **Prompt rule plus transcript scan only (rejected as the sole control).** It catches honest peeks, which is the real risk, but it leaves the contamination surface open. Keep it as the second layer, not the first.
- **Docker devcontainer pattern (chosen).** The Claude Code docs describe exactly this: non-root user, `--dangerously-skip-permissions` is acceptable only with the egress restrictions (V). The reference firewall needs `NET_ADMIN`; an internal network plus a proxy sidecar gets the same result with no capabilities.

What would change it: the maintainer declines a dedicated API key (fall back to a `claude setup-token` OAuth token, section 4); the proxy sidecar costs more than one iteration to get Hex working (fall back to open egress, the prompt rule and the egress log alone, and record the weaker claim); a smoke run shows deny rules do not hold under bypass mode (switch to `--permission-mode dontAsk` with an allow list).

## 2. Launch command shape

Per-run id `RUN` (for example `w1`, `w2`, `r1`). All names `p200-walk-$RUN-*`, all objects labelled `scrypath.task=p200-walk`.

```
# harness, on the host (nothing here is visible to the walker)
docker network create --internal --label scrypath.task=p200-walk p200-walk-$RUN-int
docker network create          --label scrypath.task=p200-walk p200-walk-$RUN-ext
docker run -d --name p200-walk-$RUN-proxy  --network p200-walk-$RUN-ext --network-alias proxy ...   # tinyproxy, allowlist file
docker network connect --alias proxy p200-walk-$RUN-int p200-walk-$RUN-proxy
docker run -d --name p200-walk-$RUN-pg     --network p200-walk-$RUN-int --network-alias postgres postgres@sha256:<pin>
docker run -d --name p200-walk-$RUN-meili  --network p200-walk-$RUN-int --network-alias meilisearch \
   --env-file $HOST_SECRETS/meili.env \          # MEILI_ENV=production MEILI_MASTER_KEY=<random> MEILI_NO_ANALYTICS=true
   getmeili/meilisearch@sha256:fe500cf9cca05cb9f027981583f28eccf17d35d94499c1f8b7b844e7418152fc
# one-shot helper (same image as walker, master key via env, --rm) POSTs /keys: actions =
#   search documents.add documents.delete indexes.create indexes.get settings.update settings.get tasks.get
#   indexes ["*"], expiresAt = now+24h. The key and URL go into a file the walker reads (section 4).

docker run --rm --name p200-walk-$RUN-walker --network p200-walk-$RUN-int \
  --user walker --cap-drop ALL --security-opt no-new-privileges --memory 6g --pids-limit 1024 \
  --label scrypath.task=p200-walk \
  --env-file $HOST_SECRETS/walker.env \           # ANTHROPIC_API_KEY only
  -e HTTPS_PROXY=http://proxy:8888 -e HTTP_PROXY=http://proxy:8888 \
  -e NO_PROXY=meilisearch,postgres,localhost,127.0.0.1 \
  -e CLAUDE_CONFIG_DIR=/home/walker/.claude-walk -e DISABLE_AUTOUPDATER=1 \
  -e CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=1 -e CLAUDE_CODE_SUBPROCESS_ENV_SCRUB=1 \
  -e ENABLE_CLAUDEAI_MCP_SERVERS=false -e CLAUDE_CODE_DISABLE_ARTIFACT=1 \
  -v $RUN_DIR/prompt.txt:/in/prompt.txt:ro -v $RUN_DIR/out:/out \
  -w /work p200-walk-image:$TAG \
  timeout 7200 sh -c 'claude --bare -p "$(cat /in/prompt.txt)" \
    --model claude-sonnet-5-5 --effort medium --max-budget-usd 40 \
    --output-format stream-json --verbose --session-id <uuid> \
    --tools "Bash,Read,Write,Edit,Glob,Grep,WebFetch" --disallowedTools WebSearch \
    --strict-mcp-config --disable-slash-commands --dangerously-skip-permissions \
    | tee /out/stream.jsonl'
```

Then the harness copies `/work` (the walker's app, as a tarball), `$CLAUDE_CONFIG_DIR/projects/*.jsonl` (second transcript), the proxy log (`docker logs`) and `GET /version` of the server into `$RUN_DIR/out`, and tears everything down (section 6).

The walker image (a short Dockerfile, built per task and removed after) holds: pinned Elixir/OTP, Hex and Rebar pre-installed (so `builds.hex.pm` is never needed), curl, `npm i -g @anthropic-ai/claude-code@2.1.340` (the docs' pin path, V), a non-root `walker` user, `/etc/claude-code/managed-settings.json` (root-owned, so the walker cannot loosen it), and a generated Phoenix app skeleton from a pinned `phx_new` plus a Postgres repo, so the walk tests Scrypath's docs and not Phoenix setup (the app has no search code and no mention of Scrypath).

## 3. Isolation checklist (each item is a contamination route and its control)

| Route | Control | Check (smoke, section 7) |
|---|---|---|
| Host `~/.claude`, global and project CLAUDE.md/AGENTS.md, auto memory | Container has none; `--bare` also skips discovery (V); `CLAUDE_CONFIG_DIR` set to an empty directory | `find / -name 'CLAUDE.md' -o -name 'AGENTS.md'` empty; init event lists no skills or memory |
| MCP servers and claude.ai connectors (Linear, Drive, ...) | `--strict-mcp-config`, `ENABLE_CLAUDEAI_MCP_SERVERS=false`, API-key auth (connectors are for claude.ai logins), proxy blocks `mcp-proxy.anthropic.com` | init event `mcp_servers` is empty |
| Skills, plugins, hooks, custom agents | `--bare`, `--disable-slash-commands`, no plugin dirs | init event `plugins`, tools list |
| Hex cache or Mix archives holding Scrypath source | Fresh image; Hex cache starts empty; no host `~/.hex` or `~/.mix` mount (the host cache is not empty) | `ls ~/.hex/packages` before the walk |
| The repo | Not mounted, not copied into the build context; no git remote reachable | `find / -name 'scrypath*' -not -path '/proc/*'` empty before the walk |
| Network: GitHub, search engines, other docs | Walker is on an `--internal` network; only the proxy reaches out; default-deny host allowlist (section 5) | `curl -x proxy https://github.com` is refused; log shows the attempt |
| WebSearch (server-side, invisible to the proxy) | `--disallowedTools WebSearch` and `--tools` without it, repeated in managed settings | init event tool list |
| Host services (`host.docker.internal`, other containers) | `--internal` network has no route to the host; no Docker socket | `curl host.docker.internal` fails |
| Walker edits its own settings | Managed settings are root-owned and take precedence (V) | write attempt in `~/.claude-walk/settings.json` does not change the tool list |
| Model prior knowledge of Scrypath | Not controllable. Prompt never names the repo or owner; record it as a known limit | none |
| Reading `deps/scrypath` after `mix deps.get` | Cannot be stopped (compilation needs the files). Managed deny rules `Read(./deps/scrypath/**)` for the file tools (U under bypass), prompt rule, then the transcript scan (section 8) | smoke canary read |

Two permitted-but-logged channels, decided here so they are not re-argued: IEx `h Scrypath` and `mix hex.docs` read the same text HexDocs publishes, so they are allowed and tagged `docs-via-iex`; reading package source, the Hex tarball in the Hex cache, or `strings` on a `.beam` is a peek.

## 4. Secrets handling

- **Master key:** random per run, written only to the host-side `meili.env` (mode 600) and the Meilisearch container. The walker container has no Docker socket and no route to the host; the key never enters the walker's environment, files or prompt. The key-issuing helper is a separate `--rm` container.
- **Walker's Meilisearch key:** the golden-path action list (`golden-path.md`), all indexes, 24-hour expiry, deleted with the container. If a documented step needs an action outside that list, that is itself a finding (docs gap or app error); the walker cannot ask for a bigger key. It is delivered as a file (`/home/walker/connection.env`: URL, key, `DATABASE_URL`) named in the prompt, not as an environment variable: the subprocess env scrub strips credential-looking names and values from Bash (V), and would eat a variable named like an API key (U, check in smoke). The key is throwaway, so it may appear in transcripts; the grader checks it and the master key are the only strings from the secrets set present.
- **Anthropic credential:** preferred is a dedicated Console API key in its own workspace with a spend limit, passed via `--env-file` (not `-e`, so it is not in `ps`). It is the only credential `--bare` accepts (V). `CLAUDE_CODE_SUBPROCESS_ENV_SCRUB=1` keeps it out of Bash `env` output (V). Fallback if the maintainer has no API key (none is set on this machine): a `claude setup-token` OAuth token in `CLAUDE_CODE_OAUTH_TOKEN`, run without `--bare` but with the other isolation flags; it spends subscription limits and is revocable. Which one is a cost-and-authority choice for the maintainer.
- **Post-run scan:** grep every output file for the master key, the Anthropic key and `sk-ant-`; any hit fails the run and the file is not committed. Redact only those strings (and `~`-ify paths) before committing; record each redaction mechanically so "unedited" stays true.

## 5. Egress: allowlist proxy, not a prompt rule

A tinyproxy (or squid) sidecar on the external network, default-deny on host (the `Filter` file with `FilterDefaultDeny Yes`, CONNECT to 443 only), logging every CONNECT to stdout. Hosts allowed:

`api.anthropic.com` (inference and the WebFetch safety check; with API-key auth and non-essential traffic off, nothing else Anthropic is needed), `hex.pm`, `repo.hex.pm`, `hexdocs.pm`, `*.hexdocs.pm` (hexdocs.pm redirects to `<pkg>.hexdocs.pm`, V), `www.meilisearch.com`, `meilisearch.com`, `elixir-lang.org`. Phoenix, Ecto, Oban and Elixir docs are all on hexdocs. Everything else is refused, including `github.com`, `raw.githubusercontent.com`, Stack Overflow and search engines. That narrows the walk to docs-only friction, which is the stated label. The proxy log is the egress audit: any denied CONNECT is a logged attempt even if the walker recovers.

WebFetch passes through the same proxy (client side) and its domain rules are a third layer; note WebFetch summarises pages with a small model, so a walker using it sees paraphrases. The walker also has `curl` through the proxy, which returns raw pages (ExDoc serves page text), the closer match to a developer reading the page. Both are allowed; the transcript records which was used.

U to settle in the smoke run: Hex 2.6 honours `HTTPS_PROXY` (documented, expected) and Req inside the walker's own app does not route Meilisearch through the proxy (hence `NO_PROXY`).

## 6. Docker names, labels and cleanup (AGENTS.md "Docker resource cleanup")

- Names `p200-walk-<run>-{proxy,pg,meili,walker}`, networks `-int`/`-ext`, volumes `-work`, images `p200-walk-image:<tag>` and `p200-walk-proxy:<tag>`, all labelled `scrypath.task=p200-walk`.
- Teardown (run on success, failure and interrupt, via `trap`): `docker rm -f` the four containers by label, `docker network rm` both, `docker volume rm` the work volume, `docker image rm` the two task-built images. Pulled Meilisearch/Postgres/Elixir base images are shared; remove them only if absent before the run (record `docker images` first).
- Handoff proof: `docker ps -a --filter label=scrypath.task=p200-walk -q` prints nothing; `docker system df` before and after is recorded. No volumes of other projects are touched; no `docker system prune`.
- Build cache from the two image builds is not label-scoped; record its size delta and clear only that.

## 7. Pins to record (committed with the protocol, `.planning/research/v1.50-walk/`)

- **Package:** `{:scrypath, "== 0.4.1"}` (published 2026-12-09T18:50Z, V via hex.pm API); HexDocs 0.4.1 is the only scrypath documentation.
- **Toolchain:** Elixir 1.19.x on OTP 28 (inside the supported 1.17 to 1.19 / 26 to 28 matrix; local image `elixir:1.19.5-otp-28` exists), `phx_new` and Postgres versions, each image by digest resolved at build time. Meilisearch: the `v1.15` manifest-list digest above (the tag CI uses; resolved 2026-12-09, amd64 and arm64).
- **Meilisearch config:** `MEILI_ENV=production`, a master key, the walker key's action list and index scope, `GET /version` commit recorded per run.
- **Agent:** CLI 2.1.340 (no `--max-turns` exists in this version, V), full model id `claude-sonnet-5-5` (not an alias; confirm against the `system/init` event), `--effort medium`, the exact flags above, the prompt file and its sha256, the managed-settings file, the proxy allowlist file.
- **Budget:** wall clock 120 min (`timeout`), `--max-budget-usd 40` per run (a client-side estimate, V). Planning figure, not measured: a seven-task walk is likely 150 to 300 tool turns on a Sonnet-tier model, roughly $8 to $25 a run with prompt caching, so two baselines about $20 to $50 and one rerun of failed tasks about $5 to $15. Total ceiling $120 for the phase. Calibrate before committing the figure.
- **Cheap checks first (about $0.20, one-minute smoke run before any baseline):** a scripted prompt that prints `env`, runs `find` for CLAUDE.md/Scrypath files, `curl` to `github.com` (must be refused), `hexdocs.pm` (must succeed), `mix hex.info jason` through the proxy, a read of a canary file under a denied path, and `curl` to Meilisearch with and without the key (401 without). Assert the init event shows no MCP servers, plugins, skills or WebSearch. Only a green smoke run unlocks a baseline.

## 8. Transcript capture and the forbidden-read scan

Capture: `--output-format stream-json --verbose` gives every tool call and result as JSON lines (V); tee it to the host output directory. Keep the CLI's own session JSONL as the second source, and the proxy log as the third (network truth the walker cannot edit).

Grader scan (script, run on the host after the run, over `tool_use` inputs and `tool_result` content): `deps/scrypath`, `hexpm/scrypath` (Hex cache tarball), `_build/*/lib/scrypath`, `github.com`, `githubusercontent`, `.planning`, `AGENTS.md`, `CLAUDE.md`, the repo owner slug, `git clone`, `strings `. Plus proxy-log denials. Any hit is recorded as "docs insufficient (peek)" with the task and the quoted line, and flagged; it does not void the run unless the content read was Scrypath source used to make progress. The prompt tells the walker to write `DOCS INSUFFICIENT: <what>` and stop that task rather than peek.

Pages-read list: URLs from WebFetch inputs, `curl` commands and proxy CONNECT hosts, deduplicated per task.

## 9. Risks and footguns

- The scan finds honest peeks, not evasion (`cd deps; cd scrypath`). The agent is not adversarial; the claim is "no logged peek", never "no peek".
- Same model family as the authors, and prior knowledge cannot be removed: passes are weak evidence, failures useful (C-adopter-ready section 7).
- Proxy and `--internal` wiring on Docker Desktop for Mac is the likeliest time sink; the smoke run is there to find it cheaply. Fallback ladder is in section 1.
- `--dangerously-skip-permissions` requires a non-root user and is only defensible with the network controls above (V). Without bypass, `-p` denies anything that would prompt, which distorts friction counts.
- The env scrub may drop the walker's own variables; hence the connection file. `--setting-sources ""` and deny-rule behaviour under bypass are U; the smoke run decides.
- Disabling non-essential traffic also disables feature-flag fetching (V); it may change CLI behaviour slightly from a default install. Record it.
- A pre-generated Phoenix skeleton removes setup noise but is a protocol choice; record it so findings are read as "scrypath docs from an existing app".
- Cost and credential need the maintainer's yes before the first baseline (cost and authority change). Nothing here needs a Hex release.
