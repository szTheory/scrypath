# Isolation, as built

Label: maintainer-side friction evidence, not outside-adopter evidence

The walker is `claude -p` inside one throwaway container. What it can reach, and how each limit is built and checked:

| Limit | How it is built | Where it is checked |
| --- | --- | --- |
| No route to the internet except through an allowlist | The walker sits on an `--internal` Docker network with no gateway. The only other member is a tinyproxy sidecar on a second network that does have a route; its filter allows the Anthropic API, Hex, HexDocs and a few public documentation hosts. | `smoke-container`: github.com is refused, hexdocs.pm is reachable, Hex works through the proxy. The proxy log is kept and scanned after the run. |
| The repository and its guides are absent | The image is built from a clean context made from `protocol/` only. No file with the library's name, CLAUDE.md or AGENTS.md exists in it. The reference solutions live under `grader/reference` and are never copied in. | `smoke-container` and the run's filesystem manifest, which `grade.sh precheck` rejects if it names forbidden material. |
| The library source and package files are denied | Managed settings deny reading the library's dependency directory, the Hex package cache and a canary path. WebSearch is not offered. | The model-bound smoke checks that a read of the canary is refused, and the transcript scanner flags any later read. |
| The master search key never reaches the walker | A one-shot helper issues a scoped 24-hour key with eight actions; the walker gets only a connection file. | The tracer proved the walker cannot read the master key; the post-run scan greps raw output for it. |
| The walker cannot touch the host | Containers drop all capabilities, use no-new-privileges, a memory limit and a pids limit. No bind mount except an output directory. | Inspected at build. |
| Grading cannot be influenced by the walker | Grading runs in a separate grader container on a copy of the final workspace, after the session. Canary tokens are fresh random strings. | The mutant matrix. |

Not isolated, and said plainly: the model's prior knowledge of the library cannot be removed; Anthropic's API is reachable by
design; the walker's Hex access is through the proxy and the cache denial is a settings rule, not a filesystem barrier.
No fallback rung was needed: the proxy sidecar worked on the first build.

Docker objects are named `p200-walk-*` and labelled `scrypath.task=p200-walk`; one run at a time. Each run's raw output stays
outside the repository.
