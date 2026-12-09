# Phase 200 discuss C: the record, the findings schema, evidence labelling and the adversarial pass

2026-12-09. Read-only research; the walk was not run. V = verified in a file or primary source this session, J = judgment, U = not verified. Inputs: AGENTS.md, ROADMAP Phase 200 and 201, [prep note C](../v1.50-prep/C-adopter-ready.md), SYNTHESIS, [intake guide](../../../guides/outside-adopter-intake.md), [scope policy](../../../guides/scope-and-reopen-policy.md), [199-FINDINGS](../../phases/199-documented-path-works/199-FINDINGS.md).

## 0. Recorded owner decisions touched (AGENTS.md rule)

Searched `.planning/adr/` (0001 storybook, 0002 shared fixtures: unrelated), the v1.50 prep notes and ROLLING-ROADMAP (V). The maintainer adopted SYNTHESIS on 2026-11-25, so these are recorded: protocol committed first, grader separate from walker, **two independent baselines then a rerun of failed tasks**, label "maintainer-side friction evidence", no repo or `deps/scrypath` reads. Nothing below reverses one. Four are additions (grader self-test, canary and provenance check, redaction check, record check), all inside the single plan. Two are flagged as possible changes in section 6 (parallel baselines, plan count).

## 1. Recommendations per sub-decision

| # | Decision | Recommendation | Confidence | What would change it |
|---|---|---|---|---|
| a | Protocol home and freeze | One directory, `.planning/research/v1.50-walk/`, with a **frozen `protocol/`** subtree and an append-only `runs/` subtree. Freeze = one commit, `docs(200): freeze walk protocol`, before any run. Each run record carries that SHA and a tree hash. | 0.85 | A harness that cannot read git (then record file sha256s only). |
| b | Finding schema | Three layers, never mixed: raw (transcript, grader output, walker's own report), observations (findings with transcript line anchors), judgment (severity, bucket, disposition). Redaction is the only permitted edit and leaves visible markers. | 0.85 | The intake guide's buckets change. |
| c | Label | A constant string in every layer, plus a provenance column that Phase 201 and the audit must carry. | 0.9 | n/a |
| d | Flow to 201 | Ordinal ranking (no fake scores), a written small-fix test, library defects listed with the 199 "for the maintainer" block. | 0.8 | Maintainer wants small library fixes decided one by one. |
| e | Design | Keep the roadmap design; add the four cheap additions; keep two baselines. | 0.75 | Section 6. |

### (a) Layout and what is committed before run 1

```
.planning/research/v1.50-walk/
  PROTOCOL.md                  human text: purpose, label, rules, severity rubric, record rules
  protocol/                    FROZEN: edits only through an amendment (below)
    pins.env                   exact Hex version (0.4.1), Elixir/OTP, Phoenix generator version, Meilisearch image by digest,
                               Postgres image digest, model id, harness version, per-task and total time budget, tool allow-list
    prompt.md                  the walker prompt, verbatim, as sent
    tasks/T01..Tnn.md          task text in adopter language (no Scrypath function names: leading tasks are the worst contamination)
    isolation.md               what the container holds and mounts; egress rules; allowed and forbidden reads
    grader/                    grade.sh (per-task exit codes), hidden live smoke, transcript scan, SELFTEST.md
    check_record.sh            record and redaction check (section 1b)
  runs/r1/ r2/ ...             RUN.md, manifest.txt, transcript.redacted.jsonl, grader.json, report.walker.md,
                               findings.md, workspace-src/ (lib, test, config, mix.exs, mix.lock only)
  FINDINGS.md                  merged view across runs; written after both baselines
  amendments/NN-*.md           dated, with reason and which runs it invalidates
```

Before the first run, commit (and prove): pins, prompt, tasks, isolation rules, grader, the redaction and record checks, and the **grader self-test result**. The self-test runs the grader on a maintainer-built reference solution (must pass every task) and on three planted breaks (offline tests need Meilisearch up, no `sortable:` settings step, wrong key action; each must fail the matching check). Without this, a grader failure cannot be told from a grader bug, and a null result cannot be trusted (J, the highest-value cheap addition).

Proof it was committed first: the run script (a) refuses to start if `git status --porcelain protocol/` is not empty, (b) writes into `RUN.md` the `git rev-parse HEAD`, the freeze commit SHA, `git rev-parse <freeze>:.planning/research/v1.50-walk/protocol` and the sha256 of `prompt.md`, each task and `grader/`, and (c) a record check fails if the freeze commit is not an ancestor of the commit that adds `runs/rN/` and its protocol tree hash differs from HEAD's. Every grader check cites the documented promise it tests (page and sentence) in a comment; a check with no documented source is not allowed, or it manufactures failures.
Amendment rule: never edit `protocol/` in place. A new freeze commit plus `amendments/NN` states what changed and which runs it makes non-comparable. A protocol defect (ambiguous task, grader bug) found after a run marks that run `invalid-protocol`. The record stays and is excluded from rankings. The 201 rerun uses the same tasks and grader; only the version pin changes, in an amendment committed before the rerun.

### (b) Finding record

One `### F-<run>-<nn>` block per finding in `runs/<run>/findings.md`, fixed keys (a ~40-line shell or `.exs` check validates keys and enums):

```
### F-r1-03
- task: T04            # a T-id from tasks/, or "setup" or "cross-task"
- label: maintainer-side friction evidence, not outside-adopter evidence
- symptom_verbatim: |  # exact substring of transcript.redacted.jsonl (check uses grep -F); redaction markers allowed
- anchor: transcript L1204-L1262
- pages_read: [urls in order, extracted from the tool calls, with the version segment]
- attempts: 4          # distinct tries on this task before the recorded outcome; one line each below
- outcome: resolved_by_docs | resolved_by_guess | resolved_by_peek | unresolved | false_completion
- grader: pass | fail(<check id>, exit <n>) | not_run
- severity: blocker | workaround | confusion | nit
- walker_bucket / bucket: library_bug | docs_gap | app_error | environment | needs_info   # walker's guess kept; maintainer's assigned
- reproduced: yes | no | not run     # as in 199-FINDINGS; how: ran | read
- seen_in_runs: [r1, r2]             # reproducibility, never prevalence
- disposition: (filled in Phase 201)
```

Severity is by observable criterion, not feel. **blocker**: the task was not completed within budget by the documented path, or finished only after a peek or an unsourced guess. **workaround**: finished, but needed a step no page gives (another library's docs, trial and error over 3 or more attempts). **confusion**: a wrong turn or a re-read that cost attempts, then recovered from the docs. **nit**: wording or a typo, no recovery cost.

Rules that keep it honest:
- `tasks.json` has one row per task per run: `pass | fail | timeout | not_attempted | harness_error` with grader exit code and stderr verbatim. Every `fail` and `timeout` needs at least one finding; if no cause is found, write one with `bucket: needs_info` and say so. No silent failures.
- A walker that reports success while the grader fails is itself a finding (`false_completion`). The walker's own report is stored unedited and is not used to extract findings: agents over-report success and under-report struggle (J). Findings come from the transcript and grader output.
- A harness failure (crash, API error, budget cut) makes the run `invalid-harness`, recorded with its reason. A replacement is a new run id. The invalid one is never deleted, and the count of runs started equals the count of records.
- Grader bugs are `grader_defect` records with the same verbatim rule, never mixed into the walker's buckets. Fix the grader by amendment and regrade the stored `workspace-src/`; do not rerun the agent for a grader bug.
- Bucket words are the intake guide's five (V); the Class A to D letters are **not** assigned: they classify outside reports, and giving a walk finding a class would blur the label.

**Redaction.** Raw output never enters the repo. The harness runs the walker as user `walker` with `HOME=/home/walker` and `/work` as the project directory, so host paths mostly never appear. A capture-time pass replaces needles with markers (`[REDACTED:home]`, `[REDACTED:account]`, `[REDACTED:key]`), counts them in `manifest.txt`, and records the sha256 of the raw file, which stays outside the repo and is deleted after the audit. Needles: the per-run master key and walker key (generated by the harness, so exact), `/Users/<any>` and `/home/<any other than walker>`, the maintainer's login, name and email (read at run time from git config and the remote URL; **the needle list is never committed**), and generic patterns (`Bearer [A-Za-z0-9._-]{16,}`, `ghp_`, `sk-`, `AKIA`, `hex_` auth tokens). Cheap check, run by `check_record.sh` and before each commit under this directory:

```sh
needles="$(printf '%s\n' "$USER" "$(git config user.name)" "$(git config user.email)" \
  "$(git remote get-url origin | sed -E 's#.*[:/]([^/]+)/[^/]+$#\1#')")"
# 1. any needle (non-empty, 3+ chars) in the walk directory
printf '%s\n' "$needles" | awk 'length>=3' | while read -r n; do git grep -nIiF -- "$n" -- .planning/research/v1.50-walk && echo "LEAK: $n" && exit 1; done
# 2. paths and key shapes
git grep -nIE '/Users/[^ ]|/home/[a-z][^ /]*|Bearer [A-Za-z0-9._-]{16,}|ghp_|sk-[A-Za-z0-9]|AKIA[A-Z0-9]' -- .planning/research/v1.50-walk | grep -v '/home/walker' && exit 1
# 3. each exact run key (kept in a local file outside the repo; manifest.txt holds only its sha256) is absent from every file here
```

Run it on untracked files too (`git grep --no-index`), since commits happen after. Scope is this directory only; the 192 older tracked files that carry a path are a known cleanup, not this phase's job.

### (c) The label

Constant: `maintainer-side friction evidence, not outside-adopter evidence`. It appears in `PROTOCOL.md`, the head of each `RUN.md`, each finding, `FINDINGS.md`, and the first line of Phase 201's ranked list. Carry it forward with three small rules, so it survives summarising:
1. 201's ranked list has a `source` column with values `walk | maintainer | outside-adopter`. Every walk row says `walk`, never "adopter".
2. Commits and release notes for walk-driven fixes say `Evidence: walk F-r1-03 (maintainer-side friction evidence)`, not "adopters reported".
3. The milestone audit checklist gets one line, "walk findings are cited with their label", and the audit greps `.planning/phases/201-*` and the milestone audit for the label string wherever `F-r` ids appear (a 5-line check, same script).

Policy consequence, stated once: the walk is a discovery tool. A walk finding does not satisfy "reviewed outside-adopter evidence". It becomes a "concrete production bug" (the first reopen trigger) only when the maintainer reproduces it with a failing test, and then it stands on that reproduction. "Seen in 2 of 2 runs" means a deterministic doc defect, not demand.

### (d) Handoff to Phase 201

Ranking rubric (ordinal; scores would imply precision two runs cannot give): sort by (1) severity, blocker first; (2) seen in both runs before one; (3) earlier task first, because a failure at T02 hides everything after it; (4) cheaper fix first. A grader `fail` with no matching finding is a gap in the record, not a ranking input.

Split rule, applied per finding and written beside it:
- **Small documentation fix, in scope**: changes only guides, README, `@moduledoc` or `@doc`, with no behavior change and no new page beyond the planned testing guide; a few lines to one section; and it has an existing check that can pin it (guide harness, contract tests, `docs --warnings-as-errors`) or a recorded reason none applies. Walk-found docs fixes ship only at release point 2, so the rerun sees them.
- **Small library fix**: a bug fix or error-message change with one red test and one fix commit, no change to public surface. Root `lib/` fixes are in milestone scope (ROADMAP, V), but 199 decision D-42 shows an unlisted defect still needs a scope yes: list it with the 199 block (what the adopter sees, severity, recommendation, yes or no question) and take it only on a yes.
- **Not small, listed for the maintainer**: anything needing new public API, a runtime dependency, highlight or crop support, or a paging guard (FLOW-02: ask first), plus any fix needing a design choice. The same applies where a docs paragraph would only paper over a library defect: record the defect, and the docs workaround as interim, so the workaround does not hide the defect.
- **Rerun** (SC5): only tasks that failed or had a blocker or workaround, same grader and pins except the version. It proves each fix, not general readability; record it as a regression check beside the baselines, not as new evidence.

## 2. Blind spots and risks, ranked

1. **Grader bug read as friction, or grader blindness read as a null result.** Mitigation: the self-test (a), a documented-promise citation per grader check, `grader_defect` records.
2. **Leading tasks and prompt.** Naming Scrypath functions in tasks or prompt measures the prompt, not the docs. Mitigation: adopter-language tasks; the prompt carries no API names; review them in the freeze commit.
3. **Training memory instead of HexDocs.** Scrypath is public and the model may recall earlier versions. The 0.4.x features (`apply_settings/2`, `--batch-size`, the keyed-auth path) are probably absent from memory (J; they postdate public releases the model has seen, U). Detection, cheap: a provenance script extracts every `Scrypath.*` function, Mix task and option from the walker's workspace and transcript and requires it to appear in an earlier fetched page. An identifier with no source is an `unsourced_identifier` flag, recorded and reported; a run with many flags is `contaminated` and excluded from the null-result reading. Plus a canary: at least one task whose correct answer exists only in the 0.4.x docs (the non-master key's action list, the settings step).
4. **Fetch-tool fidelity.** A summarising web-fetch tool can drop warnings or invent content, so "pages read" would not be what a human reads. Pin the tool, use a raw text fetch of `hexdocs.pm/scrypath/<version>/` (versioned URLs only, so `latest` moving to 0.4.2 cannot change a baseline), and record the exact URL per read.
5. **Isolation by detection only.** The container has network access to GitHub unless egress is restricted. Cheap tier: tool allow-list for fetch (hexdocs.pm, hex.pm, repo.hex.pm) plus the transcript scan for `github.com`, `raw.githubusercontent`, `deps/scrypath` reads and `curl`. Building a filtering proxy is not worth it (a dependency-sized cost). If the baseline scan finds a forbidden read, add enforcement then (revisit trigger). A peek into `deps/scrypath` is what many real adopters do; as the roadmap and C say, it is logged as docs-insufficient (`resolved_by_peek`), not hidden.
6. **Hex and mix contamination.** Fresh image, empty `HEX_HOME` and `MIX_HOME`, no host mounts, no agent memory or instructions in its config directory. The manifest lists `$HEX_HOME/packages`, `mix archive` and agent config; the grader fails the run if scrypath, the repo or a memory file is present before the walker starts. The generator archive, if used, is pinned and official.
7. **Same model family as the doc authors** (C and 199 reviews were agent-written). Shared blind spots make passes weak evidence; failures stay informative. Also agents differ from humans: tireless re-reads, no skimming, no ops context. Measure attempts and pages read, not minutes. A second-family walker is out of scope; revisit it only if the baselines come back null or the maintainer wants it.
8. **Greenfield only.** The walker builds a throwaway app; adopters add search to an existing schema, run on Meilisearch Cloud, macOS, Windows, or behind a different Postgres. The record says what the walk cannot see, in `PROTOCOL.md`, so a pass is never read as "adopter-ready".
9. **Walker self-report bias.** Findings come from transcript anchors and the grader (above).
10. **Teaching to the test.** The fixed task list is public in the repo. After 201 fixes, the rerun only shows those fixes work. Do not reuse the task list as the adopter-readiness claim.
11. **Redaction vs "unedited".** Handled with visible markers and a stored hash of the raw file; no other edits.
12. **Resource leaks.** Task-scoped names (`p200-r1`, `p200-r2`) for containers, networks and images; walker network without published ports (the Meilisearch master key never enters the walker's environment: the harness uses it only to create and reset the walker's key); `docker system df` before handoff, per AGENTS.md.

## 3. Nondeterminism, and are two baselines enough or worth it

Two runs cannot give a rate. They give an agreement signal: a defect in the docs is deterministic (same page, same words), so it should recur; a single-run finding may be walker noise or a real rare path. That is all the design claims. Nielsen's guidance is 5 users per qualitative round and several small rounds over one big one, and he allows as few as 2 for very low-overhead studies (V, NN/g "How many test users", fetched). Our case sits at the cheap end: one round of 2 plus a targeted rerun, with sampling variance as the main noise. Marginal cost of run 2 is one more agent session and one more Meilisearch and Postgres stack, which can run beside run 1. Value: it separates deterministic doc defects from walker noise, and it is the only thing that gives a null result any weight. I would keep it (J, 0.7). A third baseline would pass the diminishing-returns test only if the two disagree on a blocker; allow it then, as a new run id, with the reason recorded.

## 4. What a null result means and how to record it

Null = every task `pass`, no blocker or workaround findings in either run. It supports only this: "two walks by one model family, on pinned 0.4.1, following HexDocs only, finished the fixed tasks with at most nits". It does not show the docs are good, that adopters are served, or that the testing guide is unneeded (that need is independent: 201 is planned anyway). Record it as such: a `NULL-RESULT` section in `FINDINGS.md` with the per-task table of attempts and pages read (the effort baseline, not zero), the provenance flags, the grader self-test date, the blind-spots list from section 2, and the nits. Do not pad with invented findings, and do not report "no friction" without the effort table. A "null" also has to pass the false-null checks: no `contaminated` run, grader self-test green, at least one canary task read from the docs. Consequence per prep C and ROLLING-ROADMAP: ship the guide and stop; nothing reopens.

## 5. Patterns, anti-patterns, footguns

- Pattern: think-aloud-style full transcript (V in NN/g practice; U on specifics), tasks not hints, the observer not helping, severity by consequence, fix the worst few and retest (Krug's approach, U, not re-fetched). Reading the walker's reasoning text as proof of confusion is an anti-pattern; only actions, errors and grader output are evidence.
- Anti-patterns: editing tasks or grader between runs; deleting an ugly run; grading with the walker's own tests only; counting nits as findings volume; "2 of 2 runs" quoted as "adopters struggle"; tasks that mirror the guide's headings (a pass then tests copy-paste, not understanding).
- Footguns: `latest` HexDocs moving mid-walk; Meilisearch image tag floating (digest only); a walker given the master key (it would pass the keyed-auth task trivially, the very bug 0.3.21 fixed); the harness leaving a warm Hex cache; a time budget so tight it measures speed; Docker volumes left behind.
- Other ecosystems (U): Rust and Elixir doctests check code, not comprehension; Stripe and Phoenix doc reviews I could not retrieve a primary source for, so I claim nothing from them. The Nielsen page is the one verified source.

## 6. Does anything in the ROADMAP need cutting or changing?

- **Keep** two baselines, the separate grader, the label and the isolation rules (recorded decisions).
- **Suggest (needs the maintainer, since it alters a recorded design)**: run the two baselines in parallel after the grader self-test, instead of strictly one then the other. It saves wall-clock and the self-test replaces a "shakedown run". Cost: a protocol defect hits both. If the maintainer prefers sequential, run 1 may be `invalid-protocol` and the cost is one more run.
- **Suggest (wording)**: SC2 says the scan finds "no forbidden read". Say instead "every forbidden read is flagged and the affected task marked docs-insufficient", since a peek is recorded, not prevented. This keeps C's rule; it only makes the success criterion satisfiable when the walker peeks.
- **Watch the plan budget**: my count is 199 (5) + 199.1 (2) + 200 (1) + 201 (2) = 10, against a "re-ask beyond 7" line and the D-53 acceptance of about 8. The additions here (self-test, provenance script, redaction and record checks, about 150 lines of shell) fit one plan of 3 to 4 tasks, but the planner should confirm the count with the maintainer rather than assume it is covered (J, not verified against STATE).
- Nothing recommended to cut; the lean option (one baseline, no self-test) is cheaper but its null result would mean nothing, so it fails the diminishing-returns test.

## 7. Not verified

Whether the harness exposes a machine-readable transcript with tool-call URLs, and whether a fetch-domain allow-list is supported (U; check at plan time before relying on section 2 items 4 and 5). Whether the model recalls any Scrypath API (U). The current plan count in STATE. Krug and Stripe/Phoenix doc-review practice (U).
