# Planning retrospective

Living notes across planning milestones. Append new sections at the top.

## Milestone: v1.51 — Agent diagnosis

**Shipped:** 2026-12-28 | **Phases:** 3 (202–204) | **Plans:** 7 | **Requirements:** 16 of 17 satisfied; FLOW-04 partial (review deferred) | **PRs:** #244, #246, #247, #248

### What Was Built
- One read-only, versioned diagnosis shared by `Scrypath.diagnose/2`, the Mix task and the Ops screens, which resolve to the same collector, verdict and encoder.
- A bounded report contract with per-source observation, complete-vs-truncated evidence, closed next checks and no raw, private or executable content.
- Deterministic incident tests, sentinels over logs and telemetry, a packaged-release acceptance, and a tested incident guide whose fences are re-extracted from the shipped artifact.

### What Worked
- The integration check found 7/7 connections and 4/4 flows, with no drift after the later phases changed shared files.
- Re-running the verifiers for the two stale phases produced current evidence cheaply, and the keyed Meilisearch case passed against a disposable server.
- Byte-checked guide fences keep the documentation from drifting away from the shipped task and function.

### What Was Inefficient
- Phase 204's shared-file changes re-staled the Phase 202 and 203 reports, costing two verifier reruns at closeout. Run the verifier once at the milestone end, or keep shared-file changes inside the phase that owns them.
- The CLI default-lane test's fixed timing windows time out on slower machines (196–231 s against a 120 s tag) even though every pre-HTTP assertion passes.
- The advisory browser lane was red for seven of eight nightlies without anyone noticing.

### Patterns Established
- One shared collector and verdict behind every entry point, with the report contract pinned once.
- Guide fences re-extracted from the packaged artifact as a contract.

### Key Lessons
- A stale verification is a real evidence gap, not a formality; re-run it rather than override it.
- A browser lane nobody reads is worse than no lane; fix or delete it before adding another.

## Milestone: v1.50 — Adopter-ready

The published walk caught issues that isolated guide tests missed. The rerun revealed that runtime configuration can overwrite the stub. Exercise the guides together when revisiting this setup.

Later guide and UI changes made Phase 199 verification stale. The refreshed report linked the negative tests but lacked OpenGSD failure fixtures. Record enforcement evidence when designing new checks and keep explicit release consent in the release record.

## Milestone: v1.48 — Discovery and onboarding

**Shipped:** 2026-11-21 | **Phases:** 2 (192, 193) plus a checkpoint | **Plans:** 6 | **Requirements:** 13 of 16 (3 cut) | **PRs:** #160, #163, #164 (Hex 0.3.20 carries Phase 192; the Phase 193 regroup is unreleased)

### What Was Built
- A derived "no shipped doc names a repo-only task" invariant, with the Canonical Adopter Contract text changed in the same commit, and a 590-word single-job README whose quick path ends in a real `Scrypath.search/3` result.
- A built-docs link scan (self-links, dead targets, dead anchors) and a source-level own-docs URL rule; 21 broken or self-referential links fixed at the source.
- The HexDocs sidebar regrouped into six job-named groups (five-item first group, no guide renamed, merged or deleted) and `guides/overview.md` shrunk at the same URL.
- Guards for the install line against the `mix.exs` series, README and golden-path snippet parity, one forbidden-phrase table, and a same-PR rule in `CONTRIBUTING.md`.
- A recorded entry-point checkpoint (14-day GitHub traffic window, hex.pm downloads, live link behavior) that cut the optional website phase on evidence.

### What Worked
- A pin inventory before any pin changed (claim versus wiring, with a fate for each), so no assertion was weakened to reach green.
- Each guard proven both ways: the real files pass and in-memory planted failures fail; a 13-case mutation battery on real files confirmed every guard before merge.
- Plan checker rounds fixed real mistakes (a wrong local-mirror skip reason, an unclaimed GUARD-01 gap) before execution; the code review found three genuine guard weaknesses (a fence regex that could silently mask prose, a guide-coverage hole, a 1.x install-line rule) that were fixed and re-verified.
- The local lane mirror on the final head (pre-push, core, package, repository-contracts, ops suite) caught a real ops copy-rules failure before the push; hosted CI was then green first time.
- Letting the checkpoint decide scope: traffic was nil, so the website rewrite was cut instead of built.

### What Was Inefficient
- The full local lane mirror took about 40 minutes at machine load 9 and found one failure the focused ops mirror had already shown; the Docker lanes stayed hosted-only.
- Execution tooling fought the project: an isolation guard blocks sequential executors unless worktrees are switched off in config, `state.begin-phase` and `phase.complete` rewrite STATE.md focus lines, and a stale `gsd/phase-...` branch pointer had to be deleted by hand.
- Impeccable stop-hook findings fired repeatedly on generated ExDoc pages in the gitignored `doc/` directory; each batch needed per-file ignores that now sit uncommitted in `.impeccable/config.json`.
- `milestone complete` refuses a cut phase without `--force`, so a deliberate cut still reads as an override.

### Patterns Established
- Cut-by-evidence checkpoints: a recorded numbers note with a stated default decides an optional phase.
- A shared pure-scanner module under `test/support/release/` plus untagged contract tests, so a guard adds no CI job and no required check.
- Same-PR rule: a public-surface change updates the surfaces named in `CLAIM-OWNER-MAP.md` in one PR.

### Key Lessons
- Check what a checkpoint number can and cannot tell you (clone and download counts were release-week noise); state that in the record.
- Verify a "live" claim with redirects followed; a plain `curl` read the HexDocs redirect page and nearly recorded a wrong fact.
- Fix findings at the guard (make it fail where the probe passed), never by narrowing the check.

### Cost Observations
- Model mix: Sonnet 5.5 for orchestration and executors, Opus for the planner, Haiku for plan checking.
- Sessions: one long orchestrated run across both phases and the checkpoint.
- Notable: hosted CI about 14 to 19 minutes per code PR and about 9 for a planning-only PR; critical path `ecommerce-mounted`.

## Milestone: v1.47 — Brand completion

**Shipped:** 2026-11-20 | **Phases:** 4 (188.1, 189, 190, 191) | **Plans:** 8 | **Requirements:** 18 of 18 | **PRs:** #149, #152, #153, #154 (no Hex release)

### What Was Built
- An allowlist path classifier that fails open, so planning-only and docs-only PRs skip the browser lanes; the `upload-artifact` pin became a pattern so Dependabot #132 could merge.
- The website in the plum/orchid identity (light default, Light/Dark/System picker), derived at build time from pinned brand files, with a static contract, a rewritten browser check, a deploy smoke step and a documented rollback.
- ScrypathOps copy aligned with the glossary, sentence-case "Control room", one JSON table guarding it in the required `ops-ui` job, and the Cancel-focus pin in the required lane.
- The old brand directory and its readers deleted, the retired-identity allowlist at 0/0, source-level invariants and an unthemed-favicon tripwire.

### What Worked
- Pre-seeded CONTEXT and RESEARCH from the prep notes, so no phase needed a discuss round and no question reached the maintainer.
- A plan checker before every execution: it found real defects each time (a missing validation file, a fixture mechanism that could not render, a forbidden literal that would be red on its first run, gate-skip gaps).
- A code review plus a fix round after verification: it found a rollback that would have failed on the most likely target ref (189), a user-visible regression that hid a Failed status word (190), and CSS paths slipping past the size floor (191). Per-phase verifiers had passed all three.
- Executors in worktrees, fast-forwarded onto the phase branch between waves; fail-open design with explicit negative controls; mutation-testing guards before trusting them.
- Squash-merging on green exact-head checks with deferred-to-ship evidence recorded in `.planning`-only commits afterwards.

### What Was Inefficient
- Wall time: each phase ran planner, checker, revision, executors, verifier, reviewer and a fix round, and the long local gates (about 6 minutes each) duplicated the hosted required lanes. Hosted CI is about 16 minutes per PR, and every phase paid it because every phase changed code.
- Phase verifications read "stale" at milestone close because later phases and review fixes changed shared files (`ci.yml`, `CONTRIBUTING.md`, the wiring test); the close became an override closeout backed by a cross-phase check.
- One flaky required property test (StreamData duplicates) and one Tailwind download flake each cost a re-run.
- A YAML frontmatter slip (an unquoted `#` in a flow list) made one SUMMARY unreadable by the tools until the audit.

### Patterns Established
- Pre-push confidence is a principle: run each required lane's command locally before pushing (recorded in `AGENTS.md`).
- Review-fix commits after verification are gated by the hosted required checks only when the local mirror is cheap to run; prefer running it.
- Deferred-to-ship evidence rows with empty result cells, filled by the orchestrator after merge, so a verifier never routes to `human_needed`.
- Ledgers read live (row count, ceilings, test counts) instead of hard-coded.

### Key Lessons
- Run the review and the fix round before shipping a phase that deploys or gates; a green verifier is not a review.
- Build local mirrors of each required lane first; they are the cheapest way to cut iteration time.
- Close a milestone with a cross-phase read-only check of merged `main`; it found two defects no phase could see.

### Cost Observations
- Model mix: mostly Sonnet 5.5 for orchestration and subagents.
- Sessions: one long orchestrated run across all four phases.
- Notable: CI critical path is `ecommerce-mounted` (842 s) and `repository-contracts` (961 s, two serial halves); a CI speed PR follows this milestone.

## Milestone: v1.46 — Brand foundation and re-skin

**Shipped:** 2026-11-19 (on `main`; no Hex release)
**Phases:** 3 (186-188) | **Plans:** 16 | Phases 189 and 190 deferred to v1.47

### What Was Built
- Offline-pinned brand assets with a fail-closed verifier, a token-parity test and a retired-value deny-list (186).
- ScrypathOps re-skinned in both themes with one sync-status vocabulary, one Plum button per scope and contrast, focus and host-isolation checks (187).
- README header, HexDocs logo, favicon and a docs-owned code stylesheet, proved by a real docs build in the root suite (188).

### What Worked
- Pinning and guarding first (186) meant the 187 recolor failed only on what 187 owned.
- Running the whole ordinary e2e partition once with fix authority found eight rendered defects the earlier gates had passed.
- A read-only cross-phase integration check on `main` found two real defects (black ops favicon from a pinned SVG with no fill; a wrong hex.pm README note) that every per-phase verifier had passed.

### What Was Inefficient
- A fixture gap (the lifecycle test's temp repo missed `brand/` files) was only seen on the first hosted run because executors ran one of the five Node test files locally.
- A finding made in 188 (the pinned favicon has no fill) was not propagated back to the 187 asset that used the same file.
- A Draft PR waited on a merge yes while later phases stacked behind it; the standing squash-merge-on-green instruction now removes that wait.
- Phase bookkeeping (ROADMAP, REQUIREMENTS, STATE) lagged the work and had to be reconciled at close.

### Patterns Established
- When a plan changes a file the verifier fixture copies, run the whole CI Node step locally before the final gate.
- When a later phase finds a defect in a pinned asset, grep for every other consumer of that asset before closing the phase.
- A milestone audit should include one independent read-only check of the merged `main`, not only per-phase reports.

### Key Lessons
- A pinned third-party asset can be byte-correct and still wrong; check how it renders, not only that it matches its hash.
- Documentation claims about external services (here, hex.pm README rendering) need one live check before they are written down.

### Cost Observations
- Not measured this milestone.

## Milestone: v1.45 — Foundation and CI

**Archived locally:** 2026-11-01; merge/publication separate.
**Phases:** 4 | **Plans:** 38 | **Planned task blocks:** 79 | **Requirements:** 21

### What Was Built

Full mounted/standalone browser coverage and safe caches; actual package/consumer tooling isolation; explicit lean dependency and independent asset/runtime graphs; deterministic literal, contrast/focus and typed-token checks; exact source-paired preservation and paid/mock judge retirement.

### What Worked

- Raw source/run/attempt/artifact joins separate real browser acceptance from advisory job conclusions and selectors.
- Durable package/path/documentation mutation regressions replaced one-shot obligations.
- Exact matched image/copy/state comparisons and held-out cases enforce preservation while subjective critique stays explicitly bounded/nonblocking.
- Real-input replay and cross-step environment reproduction diagnosed collector/handoff failures before another expensive run.

### What Was Inefficient

- CI prerequisites, artifact containment and cross-step identity defects caused repeated builds and hosted runs.
- Synthetic metadata shapes initially missed real producer nesting; accessibility runtime dominated full-lane timing.
- Inconsistent summaries caused incomplete archive task extraction (CLI 45 versus 79 planned blocks).
- Three historical reports became stale after later phases; this closeout uses the maintainer's explicit qualified override rather than pretending they were refreshed.
- Tests held active-phase paths that needed reconciliation when the archive moved their evidence; unused plan-copy inputs added avoidable coupling.

### Patterns Established

Keep phase report bytes/source identities frozen; make archive navigation and test consumers relocation-safe; prepare all final tracked records before terminal CI; keep receipts externally and tag the exact accepted final source. Obtain destination-specific push approval once if automatic review requires it.

### Key Lessons

Measure the actual slow stage, replay real producer inputs before a long collector rerun, check every caller of a shared identity helper, and checkpoint fixes before snapshot-based contracts. Preserve dependency risk and inherited UI defects without turning scope closure into risk/design acceptance.

### Cost Observations

Model-cost/session totals were not collected. The execution records document expensive calibration/build/browser work, but no model-cost percentage or complete duration estimate is inferred.

## Milestone: v1.44 — Sync correctness

**Archived locally:** 2026-10-26; merge/publication pending.
**Phases:** 4 | **Plans:** 17 | **Tasks:** 45

### What Was Built

Shared-loader indexing parity, full-key keyset paging, bounded work, safe
related-sync jobs, stable worker telemetry and optional hook/no-Oban contracts.

### What Worked

- Shared SQLite/Postgres cases exercise the same paging/loading contracts.
- Real Oban Lite tests prove duplicate collapse and transaction behavior.
- Required core verifies actual optional-dependency absence.
- Reverification restored current fingerprints without replaying implementation.

### What Was Inefficient

- Missing summary completion metadata and later report edits caused stale projections.
- The archive parser returned zero tasks despite 45 explicit task blocks.
- A legacy status stopped the global artifact scan before current scope could be read.
- Advisory browser coverage and required mounted coverage were initially conflated.
- Cached Ops dependency mismatches prevented a local historical-note test run.

### Patterns Established

Keep source-bound receipts immutable, distinguish selectors from executed jobs,
retain original report bodies, and use CLI acknowledgments for unresolved
historical artifacts rather than silently calling them fixed.

### Key Lessons

Validate plan/summary counts before archive; resolve verification freshness
before moving phase directories; keep all final tracking edits before terminal
attestation; disclose deferred risk without claiming broad security readiness.

### Cost Observations

Model-cost and session totals were not collected. Verification report generation
was the longest closeout step; do not infer cost percentages from role routing.

## Milestone: v1.41 — Readiness Gate Follow-Through

**Archived:** 2026-10-02 (planning milestone; Scrypath 0.3.14 was published during the milestone)
**Phases:** 4 (168–171) | **Plans:** 19 | **Plan tasks:** 30 | **Requirements:** 9

### What Was Built

- Four-graph dependency remediation and recurring graph-proof safeguards; tenant/facet contract corrections; updated adopter guidance; and supplemental requirement traceability.
- Scrypath 0.3.14 publication/parity and exact-main closeout evidence, followed by the actual maintainer's dated six-condition **NOT READY** decision.
- A durable verification default: shift recurring integration, seam, smoke, and failure checks left into executable proof and CI when their recurring value justifies the cost; keep routine UAT at zero and hand off only irreducible judgments or external actions.

### What Worked

- Source-bounded receipts allowed publication, exact-main, and dated readiness evidence to be reused without repeating passing workflows.
- The independent integration and flow audit found all six integration paths and three end-to-end flows wired with no requirement gaps.
- Preserving the original preterminal Plan 08 bytes before the explicitly authorized planning-side tracker replacement retained both historical truth and a complete current GSD index.

### What Was Inefficient

- Phase 170's external terminal freeze had no predeclared GSD path for recording the later summary and verifier. This left GSD at 7/8 plans although the frozen snapshot and external receipts were complete.
- The audit found three nonblocking Nyquist validation-record items in Phases 168–170. They remain explicit planning debt; no product tests or UAT were repeated to settle them during archival.

### Patterns Established

- Before a terminal freeze, define the separate planning record path and freeze boundary. If tracker bytes cannot represent the final outcome, preserve them byte-for-byte and use an explicitly authorized, dated planning-side replacement without altering source identity.
- Run GSD milestone audit before archive; distinguish accepted validation-document debt from product gaps and pending human verification.
- Reuse passing evidence within its source and scenario limits. Rerun only when a named invalidator changes; do not replay a completed release or readiness decision to satisfy bookkeeping.
- Keep the dated readiness decision at its original cutoff. A successful release or closeout does not revise a NOT READY assessment or authorize the next product scope.

### Key Lessons

Set up CI and executable acceptance early enough that recurring human checks disappear, but reserve human handoff for semantic product or risk decisions, external credentials/permissions, or physical-world checks. Write freeze/tracker ownership into the plan before attestation so completion metadata does not create a second closeout cycle.

### Cost Observations

- The post-freeze reconciliation, summary/verifier replacement, audit, and archive used existing evidence only. No tests, product/release workflows, or routine UAT were rerun for these bookkeeping steps.
- Session/model cost data were not available.

---

## Milestone: v1.40 — Readiness Evidence Closure

**Shipped and archived:** 2026-09-27 (planning milestone; no package release)
**Phases:** 3 (165–167) | **Plans:** 8 | **Plan tasks:** 16 | **Requirements:** 11

### What Was Built

- Public tenant-scope and facet-filter contracts were verified; two compatible defects were corrected.
- A Phoenix host proved persisted-membership tenant isolation through repository-path and freshly built package dependencies.
- A read-only mismatch report led to ID-bounded manual repair, terminal task success, and visibility through the same search.
- A separate six-condition assessment remains **NOT READY**, with the Mint advisory, condition 6 cutoff, release-reference mismatch, and evidence limits preserved.

### What Worked

- Separating public filter composition, host policy, package use, repair, and dated readiness into bounded claims kept evidence aligned to each layer.
- Refreshing Phase 165/166 reports after their evidence aged restored canonical verification state before final source tracking.
- The exact-SHA retry recorded both outcomes: run 36360456437 exposed a transient mounted-service readiness timeout; same-SHA run 36361116862 passed all required checks, coverage, and attestation.
- Keeping the advisory E2E and Phoenix scenarios independent from required merge gates preserved evidence without broadening branch protection.

### What Was Inefficient

- The first final-source run at `03d8e63` became stale after Phase 165/166 verification and review reports were refreshed, requiring a new hosted run at `343e20b`.
- A transient mounted web-service startup timeout caused one full same-SHA CI retry; it did not reproduce on retry and required no source change.
- GSD's archive helper generated a candidate-only accomplishment line, so the milestone ledger needed reconciliation with final-source and audit outcomes.

### Patterns Established

- Recompute exact-SHA acceptance after tracked verification refreshes and archive commits; keep source-specific receipts distinct and make the last hosted receipt the final tracked source.
- Preserve a failed hosted readiness attempt and its successful same-source retry instead of hiding either result or diagnosing a product defect without evidence.
- Archive the dated readiness limits alongside passing implementation evidence; later CI must not rewrite an earlier assessment cutoff.

### Key Lessons

Finish verification refreshes and archive writes before the final source acceptance. Check generated milestone summaries against phase summaries and the accepted audit, then run exact-SHA CI on the completed archive commit and avoid tracked follow-up edits. Keep the dated readiness cutoff unchanged regardless of later CI results.

### Cost Observations

- The phase-tracking range contained 62 commits, 77 changed files, and 10,725 additions / 75 deletions across 2026-09-26–27.
- Hosted closeout needed one same-SHA retry for the mounted-service startup timeout; both successful final receipts retained immutable artifacts.
- Model mix and session-cost data were unavailable.

---

## Milestone: v1.39 — Pre-Operator UI Quality Readiness Ratchet

**Shipped and archived:** 2026-09-26 (planning milestone; no package release)
**Phases:** 3 (162–164) | **Plans:** 7 | **Plan tasks:** 14 | **Requirements:** 11

### What Was Built

- A 24-claim non-UI readiness baseline with source, freshness, scope, and limitation records.
- Claim-by-claim triage and structural checkers; no material Scrypath-owned finding or qualifying follow-up candidate was established.
- A dated six-condition gate that remains **NOT READY** because conditions 3 and 6 are unknown; it does not authorize operator UI work.

### What Worked

- Keeping evidence gaps separate from behavior defects prevented adjacent proof from being stretched beyond its scenario.
- The baseline, findings checker, and readiness record handed off one canonical claim inventory through assessment, disposition, and the final gate.
- Candidate exact-SHA closeout gave hosted evidence without converting the bounded readiness result into a broader product claim.

### What Was Inefficient

- The milestone archive helper reported 12 tasks although the seven plan summaries each record two; the archive count was corrected to 14 from plan evidence.
- The audit found missing Phase 164 `requirements-completed` frontmatter and incomplete Nyquist metadata for Phases 163–164. These remain documented tech debt rather than silently being reported as full audit coverage.
- Tracking edits after the prior exact-SHA receipt require another hosted closeout for the final archive commit.
- The optional `ecommerce-e2e` lane failed the mounted-web startup-stability probe during candidate closeout. Required closeout jobs passed; the advisory failure is recorded without inferring a product defect from that run alone.

### Patterns Established

- Keep every readiness claim tied to its source, result, date, freshness, applicability, and limits.
- Treat a checker pass as evidence for the structure it validates; keep source truth and semantic judgment bounded by linked evidence.
- Require a passing readiness gate before starting operator UI work.

### Key Lessons

Use per-plan task metadata as the archival count source when generated milestone totals disagree. Include requirement completion frontmatter and validated Nyquist status before phase closeout so an otherwise passing phase does not leave avoidable audit debt.

### Cost Observations

- Model mix and session count were unavailable.
- No local test reruns were needed during archival; the required final exact-SHA hosted closeout runs against the final tracking commit.

## Milestone: v1.38 — Packaged Adopter Proof

**Shipped and archived:** 2026-09-25 (`scrypath 0.3.13`)
**Phases:** 2 (160–161) | **Plans:** 7 | **Plan tasks:** 14 | **Requirements:** 8

### What Was Built

A package-backed Phoenix proof now builds the Hex artifact from the checkout, compiles a clean consumer against it, and runs the existing inline, Oban, and related-data integration flows against Postgres and Meilisearch. Maintainer docs and CI order have drift contracts. The 0.3.13 release passed exact-head and main CI, Hex publication, versioned HexDocs, consumer compile, and package-to-tag parity.

### What Worked

- Running the real package proof on an exact candidate SHA established artifact provenance and live adopter behavior before release.
- Reusing the existing Phoenix service lane kept setup and teardown aligned with the normal path-backed example.
- Reopening the generated Release Please PR triggered its suppressed pull-request CI, so the merge remained under branch protection.
- Recording post-publish checks separately from pre-publish package proof made the shipped decision evidence-based.

### What Was Inefficient

- The archive helper reported five tasks although the seven plans declare fourteen; the milestone index was corrected from `phase-plan-index` evidence.
- The open-artifact scanner treats `status: passed` as nonterminal for UAT files; setting completed, zero-pending records to `status: complete` resolved the false blocker without changing their evidence.
- Release summaries preserve the accurate release-ready state from the moment they were written, so the final publication evidence had to supersede that state in current planning records.

### Patterns Established

- Post-implementation software acceptance defaults to automated evidence, with a goal of zero human UAT; only irreducible external actions or unresolved product decisions need handoff.
- Shift checks left into unit, contract, and seam coverage first; add integration, smoke, or E2E where they prove real boundaries and automate recurring checks in CI when their value justifies the cost.
- Keep expensive real-service checks advisory or scheduled unless repeated evidence warrants making them required; CI should own service health, isolation, diagnostics, timeouts, and teardown.
- Tie release claims to exact-SHA CI, post-merge main, Hex/HexDocs, consumer, and package/tag parity evidence.

### Key Lessons

Automated confidence and merge policy are separate decisions: an advisory lane can give useful recurring proof without being a merge blocker, but the audit should state that residual clearly. Machine-generated closeout statistics should be checked against plan metadata before archival.

### Cost Observations

Hosted validation reused existing CI and release runs; no new local test runs were needed during archival. Model and session cost data were unavailable.

## Milestone: v1.37 — Code Quality Ratchet

**Shipped and archived:** 2026-08-26
**Phases:** 12 (148-159) | **Native plans:** 8 (Phase 159) | **Recorded tasks:** 10 | **Requirements:** 31

### What Was Built

Scrypath's non-UI quality floor now includes hardened runtime input/secret/transport/telemetry/task boundaries; an acyclic dependency-leaf core; focused write-result, settings, search, and failed-work modules; capability-named local verification; lean independent CI; immutable least-privilege release proof; reproducible performance baselines; scheduled/manual coverage artifacts; and a two-stage exact-SHA machine closeout authority.

### What Worked

- Evidence-led prioritization kept public behavior stable and stopped the milestone at the diminishing-return boundary instead of manufacturing optimization work.
- Capability-named checks made local, CI, packaging, compatibility, and live-backend proof easier to reason about independently.
- The final candidate/final protocol bound local receipts, hosted runs, artifacts, and branch protection to exact commits, eliminating post-implementation human verification and UAT.
- A canonical 31-row matrix preserved original requirement ownership while making retrospective evidence limitations explicit.

### What Was Inefficient

- Phases 148-158 were executed directly without native PLAN artifacts, so milestone closeout required retrospective SUMMARY, VERIFICATION, and VALIDATION indexes and an owner-approved `override_closeout` artifact-shape exception.
- Four TEST-01 rows asked for characterization-before-extraction chronology that Git history cannot now prove; bounded forensics established the limit but could not recreate contemporaneous evidence.
- The generated milestone accomplishment roll-up treated retrospective index disclaimers as accomplishments and required a manual ledger correction.

### Patterns Established

- Post-implementation acceptance is machine-verifiable; do not create human-verification, `human_needed`, or pending-UAT debt for automatable claims.
- Serious closeout uses a candidate SHA followed by a final metadata-only SHA, with required CI and retained source-SHA-bound artifacts at both stages.
- Branch-protection contexts are runtime release infrastructure and must be reconciled against the workflow contract.
- Direct execution must still create contemporaneous plan/summary metadata when canonical milestone tooling depends on it.

### Key Lessons

Automation can own end-to-end acceptance, but provenance must be designed before implementation. Exact-SHA evidence is strongest when plans, characterization tests, CI contexts, and artifact retention are established at the start; retrospective reconstruction should remain a bounded exception, never a substitute for contemporaneous proof.

---

## Milestone: v1.34 — Both-Themes Perfection

**Shipped (planning):** 2026-06-29
**Archived:** 2026-07-11
**Phases:** 9 (128-136) | **Plans:** 27 | **Requirements:** 10

### What was built

ScrypathOps now has a proven both-theme polish layer: AA contrast hard gates, a true dark surface ramp, seated dark depth, restrained glow/copper accents, purposeful path motion, polished Search/Sync/Playbooks/shell surfaces, and final DUALVERIFY-01 evidence through automated gates, screenshot matrix, before/after gallery, audit, and approved Human UAT.

### What worked

The milestone worked because it made visual quality measurable before tuning pixels. Phase 128's contrast harness and Phase 129's ranked dark audit gave later token and screen work a concrete target, and the final Phase 136 proof avoided stale-server false positives by running source-backed browser lanes.

### What was inefficient

The closeout was manual because the root `REQUIREMENTS.md` had already advanced to v1.35 while v1.34 still needed archival. The generic milestone helper would have archived the wrong requirements file, so the archive had to be reconstructed from the v1.34 appendix, roadmap section, phase summaries, and Phase 136 audit.

### Patterns established

- Treat AA contrast as a hard gate and AAA body text as advisory unless product policy changes.
- Keep dark-theme polish scoped through explicit tokens and browser proof instead of broad light-theme redesign.
- Record generated screenshot evidence with manifest checksums rather than committing bulky browser artifacts.
- Run final browser proof against source-backed servers when stale containers could hide local changes.

### Key lessons

Milestone close tooling assumes the root planning files still describe the milestone being archived. When work interleaves, archive the older milestone before advancing the root requirements file, or explicitly use a targeted closeout that preserves the newer requirements state.

---

## Milestone: v1.32 — Admin UI/UX Design System Cleanup

**Shipped (planning):** 2026-06-01
**Archived:** 2026-06-01
**Phases:** 3 (116-118) | **Plans:** 3 | **Requirements:** 8

### What was built

The existing ScrypathOps `/ops` shell and mounted `/admin/search/*` surface now use project-owned operator tokens, explicit mounted asset hooks, shared LiveView UI primitives, posture-first screen hierarchy, clearer search/playbook workflow ordering, and focused route/component verification.

### What worked

Keeping v1.32 framed as bounded admin proof polish prevented runtime product-scope drift. The final audit was able to trace every requirement through requirements, phase summaries, verification artifacts, and focused test evidence.

### What was inefficient

Earlier phase verification hit local Postgres connection pressure, which made the closeout depend on later sequential reruns. The final focused suites passed, but long-lived local DB pressure remains a recurring verification friction point.

### Key lessons

Mounted admin UI work needs explicit host asset contracts and route-level smoke tests; visual cleanup alone is not enough when the surface is embedded in another Phoenix application.

---

## Milestone: v1.28 — Realistic Demo App & Admin UI Proof

**Shipped (planning):** 2026-05-31
**Archived:** 2026-05-31
**Phases:** 4 (102-105) | **Plans:** 15 | **Requirements:** 15

### What was built

`scrypath_ops` became a mountable router engine, a multi-tenant Phoenix e-commerce example app landed under `examples/`, product search now demonstrates tenant filtering and related category propagation, and the example includes deterministic Playwright coverage for storefront search, operator failed-sync triage, and zero-downtime swap posture against real Postgres and Meilisearch services.

### What worked

Using the realistic demo app as a proof harness exposed integration seams that unit-only work would not have found: router-engine mount configuration, dev/test-only E2E endpoints, related-data visibility in rendered search results, and sanitized operator-state probes.

### What was inefficient

The milestone audit still found process debt: partial Nyquist metadata in older phase validation files, an advisory rather than required E2E lane, and one harness warning where category-filtered readiness probes can replace tenant filters. Those are follow-up hygiene items, not unsatisfied v1.28 requirements.

### Key lessons

Browser proof should stay service-orchestrated by Mix/CI while Playwright owns assertions only. That boundary kept the E2E suite debuggable and avoided hiding operational startup failures inside the browser test runner.

---

## Milestone: v1.24 — Related-Data and Dependency Propagation

**Shipped (planning):** 2026-05-25
**Archived:** 2026-05-25
**Phases:** 3 (89–91) | **Plans:** 9 | **Requirements:** 7 (**DATA-01**–**DATA-03**, **EXEC-01**–**EXEC-02**, **TEST-01**–**TEST-02**) | **Hex:** `scrypath 0.3.4` (in-repo milestone close; no dedicated Hex bump)

### What was built

`Scrypath.sync_related/3` public API with `fan_outs:` metadata validation, inline execution, and `RelatedWorker.enqueue/4` for Oban fan-out. `RelatedWorker.perform/1` with a clear HTTP 4xx/5xx/invalid-args decision matrix. `guides/related-data-and-reindexing.md` rewritten from "temporary workaround" to canonical fan-out story. `mix verify.phase91` hermetic gate (73 tests). Phoenix example app with `Author` schema, arity-safe `Blog.update_author/3`, and inline + Oban smoke tests. One gap-closure plan (91-04) fixed the `use Scrypath, fan_outs:` macro limitation with hand-written accessors and docs-contract regression locks.

### What worked

**Shift-left audit gate** — adding `mix verify.phase91` to the CI `quality` job during the audit pass (rather than as a separate cleanup) meant the milestone closed with zero remaining human UAT items. The audit genuinely found the gap and closed it in the same pass.

**Option A deviation documented quickly** — when the `use Scrypath, fan_outs:` macro limitation surfaced in 91-03, the team moved immediately to hand-written accessors (Option A) rather than debating fixes. Locking it with a docs-contract test and a prose note in the guide means future adopters don't hit the `ArgumentError` silently.

**Arity-safe resolver pattern** — the "records + ids + empty clauses" resolver shape from 91-03 is a reusable pattern worth lifting into guides for future related-data depth.

### What was inefficient

**`gsd-sdk query milestone.complete` still unavailable** — archive + git rm REQUIREMENTS + tag bookkeeping remained manual again (v1.10–v1.24 pattern). The close is reliable but takes deliberate manual steps.

**Phase 89 and 90 VERIFICATION.md produced retroactively** — the audit found both phases had been executed but never formally verified. Producing them from code + CI evidence during the audit works, but the pattern of skipping verification artifacts then reconstructing them costs extra audit time. Prefer creating VERIFICATION.md at plan completion, not at milestone close.

### Patterns established

- **Explicit fan-out contract**: `sync_related/3` is the canonical entry point; contexts invoke it, library executes it. This "contexts own orchestration / library owns execution" line should be maintained in all future related-data depth.
- **Oban error taxonomy**: 4xx → permanent cancel, 5xx/generic → transient retry. Apply this pattern to any future Oban workers in the library.

### Key lessons

When a guide contains "temporary workaround" language, treat it as a milestone-scope signal: that language should ship with a plan to replace it, not carry forward indefinitely. The v1.24 explicit decision to make the workaround a supported default rather than patching around it was the right call.

---

## Milestone: v1.15 — OPSUI second slice

**Shipped (planning):** 2026-04-22  
**Archived:** 2026-04-22  
**Phases:** 3 (62–64) | **Requirements:** 8 (**OPS2-01**–**OPS2-08**) | **Hex:** `scrypath` **0.3.4** (in-repo OPSUI depth; no mandated publish for this planning milestone)

### What was built

Playground **capture → preview → save** into **`playbook_format: 1`**, catalog **rename/duplicate/metadata**, optional **`V1`** title/description/tags, **(A)** team persistence (**`team-playbook-persistence.md`**, **`examples/playbooks/`**, **`mix scrypath_ops.playbooks.validate`**), **`V1` / `PlaybookLive`** security tests, **`operator-ia.md`** alignment for saved playbooks, **`mix verify.opsui`** + doc-contract anchors (**including** playbook validate in contributor docs), and frozen **`milestones/v1.15-*`** close bookkeeping.

### What worked

Choosing **explicit (A) file + GitOps** for **OPS2-04** kept shared playbooks shippable without an **Ecto** catalog fork while still tightening validation and threat-model copy.

### What was inefficient

**`gsd-sdk query milestone.complete`** still errors (**`version required for phases archive`**), so archive + **`git rm` REQUIREMENTS** + tag bookkeeping remained **manual** again (**v1.10–v1.15** pattern).

### Key lessons

After **`audit-open`** is green and **`milestones/v*-MILESTONE-AUDIT.md`** is **`passed`**, finish close with **`git tag v{N}`** in the same pass so planning markers do not lag **`MILESTONES.md`**.

---

## Milestone: v1.14 — Library QoL and operator playbooks

**Shipped (planning):** 2026-04-22  
**Archived:** 2026-04-22  
**Phases:** 5 (57–61) | **Requirements:** 10 (**EVID-01**, **LIB-01**–**LIB-03**, **OPS-PB-01**–**OPS-PB-05**, **SHIP-01**) | **Hex:** `scrypath` **0.3.4** (in-repo playbook surface; no mandated publish)

### What was built

**B1** evidence discipline (**`.planning/milestones/v1.14-EVID-01-b1.md`**), **`Scrypath.Errors`**-shaped actionable failures, **`ScrypathOps.Playbook.V1`** JSON codec with **`SearchPlayground`** ceilings, portable playbook files, **`/ops/playbooks`** operator UX, and stub-backed LiveView proof of **save → list → load → run** plus **`search_many`** runs.

### What worked

Keeping **OPSUI-FUT-01** bounded to **export/import** + explicit env (**`SCRYPATH_OPS_PLAYBOOK_DIR`**) avoided a premature **Ecto** catalog while still shipping replay value.

### What was inefficient

**`gsd-sdk query milestone.complete`** still fails (**`version required for phases archive`**), so milestone close remained **manual** again.

### Key lessons

When the audit verdict is **`tech_debt`**, ship the milestone but keep the audit file attached to **`milestones/`** so hygiene gaps (copy, optional **`docs_contract_test`** anchors, SUMMARY frontmatter) stay discoverable without blocking the archive.

---

## Milestone: v1.13 — Public polish & narrative coherence

**Shipped (planning):** 2026-04-22  
**Archived:** 2026-04-21  
**Phases:** 3 (54–56) | **Requirements:** 5 (**POLISH-01**–**POLISH-05**) | **Hex:** `scrypath` **0.3.4** (narrative + doc polish; no mandated publish)

### What was built

Adopter-facing **`guides/`** voice cleanup (**`guides/per-query-tuning-pipeline.md`**, pitfalls ledger discipline), **Hex `0.3.4`** alignment across **README** and planning files, contributor-first **`AGENTS.md`**, and **`milestone-candidates.md`** refresh toward **Tier B1**.

### What worked

**`audit-open`** stayed green without inventing new stub directories; requirements stayed small and fully traceable to phases **54–56**.

### What was inefficient

**`gsd-sdk query milestone.complete`** still fails (**`version required for phases archive`**), so **`milestones/v1.13-*`**, **`ROADMAP`** collapse, and **`git rm` REQUIREMENTS** were **manual** again (**v1.10–v1.12** pattern).

### Key lessons

When the SDK milestone automation is broken, keep the **manual archive + `docs_contract_test` fallback chain** honest so **AUDT-01** rows remain discoverable without a live root **`.planning/REQUIREMENTS.md`**.

---

## Milestone: v1.12 — Developer onboarding & first-hour QoL

**Shipped (planning):** 2026-04-22  
**Archived:** 2026-04-21  
**Phases:** 3 (51–53) | **Plans:** 9 | **Hex:** `scrypath` **0.3.3** (doc truth, actionable errors, contributor OPSUI verify path in-repo)

### What was built

Contract-true adoption path across README, **`guides/golden-path.md`**, **CONTRIBUTING**, and Phoenix example CI; bounded actionable **`{:error, _}`** messages and **`guides/common-mistakes.md`**; root **`mix verify.opsui`** documented and pinned in **`docs_contract_test`**.

### What worked

Resolving **`audit-open`** with **[R]** surfaced a pure naming mismatch: **`audit.cjs`** only reads **`SUMMARY.md`**, while historical quick tasks only had **`260416-*-SUMMARY.md`**. Adding **`SUMMARY.md`** cleared the gate without re-litigating completed work.

### What was inefficient

`gsd-sdk query milestone.complete` still fails (**`version required for phases archive`** — **`milestoneComplete` → `phasesArchive([])`**), so **`milestones/v1.12-*`**, **`ROADMAP`** collapse, and **`git rm` REQUIREMENTS** were **manual** again.

### Key lessons

When **`audit-open`** and on-disk artifacts disagree, verify the scanner’s expected filenames before treating rows as missing work.

---

## Milestone: v1.11 — Operator shell polish and JTBD verification

**Shipped (planning):** 2026-04-21  
**Phases:** 3 (48–50) | **Plans:** 11 | **Hex:** `scrypath` **0.3.3** (OPSUX polish in-repo **`scrypath_ops`**)

### What was built

**`operator-ia.md`** ↔ **`router.ex`** maintainer contracts, posture **JTBD** next-check list, shared **`/ops`** page scaffold with **system/light/dark** coherence, Phoenix **`ops_shell_contract_test`**, and **`ops_a11y_contract_test`** + **`mix scrypath_ops.opsui.test_a11y`** slice.

### What worked

Reconciling **`.planning/REQUIREMENTS.md`** checkboxes and the traceability table **before** close avoided “pending” rows that phase summaries already satisfied.

### What was inefficient

`gsd-sdk query milestone.complete` failed again (**`version required for phases archive`**), so **`milestones/v1.11-*`**, **`ROADMAP`** collapse, and **`git rm` REQUIREMENTS** were **manual** like **v1.5–v1.10**.

### Key lessons

Treat **REQUIREMENTS.md** as a living contract with **SUMMARY.md** metadata: when **`requirements-completed`** appears in YAML, update the traceability table in the same session.

---

## Milestone: v1.10 — Operator admin UI (OPSUI)

**Shipped (planning):** 2026-04-21  
**Phases:** 4 (44–47) | **Plans:** 14 | **Hex:** `scrypath` **0.3.3** (OPSUI as in-repo **`scrypath_ops`**)

### What was built

Optional **`scrypath_ops`** Phoenix app with JTBD **`operator-ia.md`**, conventional LiveView structure, prod **`OPSUI_AUTH_MODE`** fail-closed boot, posture + **`failed_sync_work/2`** triage + read-only sync/drift, bounded search playground with stubbed backend for CI, federation-honest multi-search inspector, and contract tests pinning IA routes and security copy.

### What worked

Reusing **library-owned structs and guides** as the source of truth kept the UI from inventing merge semantics; **stub adapter** tests gave fast CI without Meilisearch.

### What was inefficient

`gsd-sdk query milestone.complete` still throws **`version required for phases archive`** ( **`milestoneComplete` → `phasesArchive([])`** bug), so **`milestones/v1.10-*`**, **`MILESTONES.md`**, **`ROADMAP`** collapse, and **`git rm` REQUIREMENTS** were **manual** again (**v1.5–v1.9** pattern).

### Key lessons

When **`audit-open`** repeats the same **missing quick-task** rows across milestone closes, **append an explicit v1.N acknowledgment** so **`STATE.md`** stays auditable without pretending the stubs were fixed.

---

## Milestone: v1.9 — Per-query relevance & tuning pipeline

**Shipped (planning):** 2026-04-20  
**Phases:** 2 (42–43) | **Plans:** 5 | **Hex:** `scrypath 0.3.3` (unchanged line; per-query spec + runtime in-repo)

### What was built

Locked **`guides/per-query-tuning-pipeline.md`** plus **Plane B** **`:per_query`** overrides on **`%Query{}`**, Meilisearch projection for ranking-score knobs, **`search_many/2`** inner merge rules, telemetry metadata, focused tests, **`mix verify.phase43`**, and **`docs_contract_test.exs`** pins mirroring the federation gate pattern.

### What worked

Reusing the **spec-first gate** (**TUNE-PIPE-***) before runtime work kept precedence and error shapes legible; **`verify.phase43`** gave **`TUNE-PQ-02`** a named CI home without widening **`verify.phase41`**.

### What was inefficient

`gsd-sdk query milestone.complete` failed again (**`version required for phases archive`**), so **`milestones/v1.9-*`** and **`ROADMAP.md`** collapse were **manual** like **v1.5–v1.8**.

### Key lessons

Sync **`.planning/REQUIREMENTS.md`** checkboxes and the traceability table when phases close so close does not fight “pending” rows that verification already satisfied.

---

## Milestone: v1.8 — Multi-index federation

**Shipped (planning):** 2026-04-20  
**Phases:** 3 (39–41) | **Plans:** 6 | **Hex:** `scrypath 0.3.3` (unchanged line; federation behavior + verify slice in-repo)

### What was built

Weighted **`search_many/2`** rows with Meilisearch **`federationOptions.weight`**, deterministic **`merge_hit_order`**, and **`MultiSearchResult.merge_projection/1`**; **`:all`** expansion with env/config allowlists and explicit **`{:invalid_options, {:all_expansion, _}}`** errors; **`guides/multi-index-search.md`**, **`mix verify.phase41`**, and **`docs_contract_test.exs`** anchors.

### What worked

Tight coupling between **public opts**, **wire JSON**, and **contract tests** kept federation semantics explainable without a UI milestone.

### What was inefficient

`gsd-sdk query milestone.complete` failed again (**`phasesArchive`** / version argument), so archival stayed **manual** like **v1.5–v1.7**.

### Key lessons

Keep **`audit-open`** hygiene items **acknowledged in `STATE.md`** when UAT is **passed** but tooling still counts the row, so close stays honest without inventing new work.

---

## Milestone: v1.7 — Facet depth and catalog search UX

**Shipped (planning):** 2026-04-20  
**Phases:** 3 (36–38) | **Plans:** 7 | **Hex:** `scrypath 0.3.3` (unchanged line; facet APIs + verify gates in-repo)

### What was built

Hierarchical facet declaration and decode path with **`mix verify.phase36`**; disjunctive distribution merge helper + guide + **`mix verify.phase37`**; public **`search_within_facet/4`** with integration tests, LiveView guide sections, **`mix verify.phase38`**, and README / module-doc discoverability.

### What worked

Focused per-phase verify tasks (**36**–**38**) kept CI slices small while encoding the regression coupling (**37** calling **`verify.phase36`**).

### What was inefficient

`gsd-sdk query milestone.complete` still fails (`phasesArchive` invoked without a version argument in the installed SDK), so roadmap/requirements archival remained a manual checklist — same class of issue as **v1.5**/**v1.6**.

### Key lessons

Treat **`audit-open`** totals that include **passed** UAT files and **missing** historical quick-task dirs as **ack-and-close** ledger entries so hygiene tooling does not block shipping real verification.

---

## Milestone: v1.6 — Adoption-grade integration and trust

**Shipped (planning):** 2026-04-19  
**Phases:** 7 (29–35) | **Plans:** 7 | **Hex:** `scrypath 0.3.3` (unchanged line; docs + proof + trust)

### What was built

Golden-path guide and README wayfinding; Oban-shaped example proof; CONTRIBUTING ↔ CI contract tests; **`STATE.md`** triage; three gap-closure phases (**33–35**) locking smoke cwd, README ↔ golden path ↔ **`phoenix-example-integration`**, and sync-guide lifecycle vocabulary.

### What worked

**`docs_contract_test.exs`** as a mechanical seam between maintainer docs and repo layout prevented regression on the exact integration-footgun paths the milestone audit called out.

### What was inefficient

`gsd-sdk query milestone.complete` failed in this environment again; archival and roadmap collapse were performed manually with the same checklist as **v1.5**.

### Key lessons

Ship **`audit-open` acknowledgments** into **`STATE.md`** at close when tooling counts disagree with verification truth, so the ledger stays honest without blocking archive.

---

## Milestone: v1.30 — Release Trust and Evidence Maintenance

**Shipped:** 2026-06-01
**Phases:** 4 (109-112) | **Plans:** 11

### What Was Built

Release-source agreement and package-shape proof were hardened in `mix verify.phase11`; support intake and outside-adopter evidence routing were pinned through `mix verify.adopter`; `phase105-e2e` stayed advisory with explicit promotion thresholds; public website/docs truth was aligned around route-first pages and the canonical scope/reopen policy.

### What Worked

Focused service-free verification kept the milestone auditable without widening required CI. The release/support/proof/public-truth work stayed inside the maintenance lane and preserved the post-v1.29 done posture.

### What Was Inefficient

The closeout audit passed requirements and flows but still surfaced metadata/process debt, especially Phase 111 validation frontmatter and standalone public-truth proof that depends on maintainer discipline rather than required CI.

### Patterns Established

- Maintenance milestones should pin drift-prone public truth with small direct-file contract tests.
- Advisory browser proof can be useful when promotion thresholds, artifact names, and owner-response rules are explicit.
- Website pages should route to canonical authorities instead of becoming a second docs site.

### Key Lessons

Do not reopen feature scope to make proof feel more complete. Accept non-blocking proof/process debt explicitly at close, then require concrete adoption or drift signal before starting another milestone.

---

## Milestone: v1.36 — Dependency Security Remediation

**Shipped:** 2026-08-25
**Phases:** 4 (144-147) | **Plans:** 12 | **Tasks:** 19

### What Was Built

Four graph-local dependency remediations closed the recorded Req/HTTP, legacy Phoenix/Ecto, standalone ScrypathOps, and mounted ecommerce advisories. The milestone also delivered a hermetic Docker verifier that owns service preparation, both asset builds, focused Playwright proof, diagnostics, and cleanup, with `ecommerce-mounted-smoke` enforced as a strict required `main` context.

### What Worked

- Ordered graph ownership and exact-SHA receipts kept dependency causality reviewable.
- Direct boundary tests caught compatibility at public behavior seams instead of relying on compilation alone.
- Separating deterministic, service, focused-browser, and advisory-browser evidence kept closure claims honest.
- The final milestone audit combined phase verification, Nyquist validation, a dedicated integration checker, live branch-protection inspection, and clean-run CI evidence.

### What Was Inefficient

- A warm local Docker cache hid that clean GitHub runners exceeded the original two-minute health budget; the first required run exposed the cold-start timing defect.
- Phase 144 summary attribution and one Phase 145 command environment lagged execution truth and required closeout reconciliation.
- The archival helper undercounted tasks when summaries omitted `tasks_completed`, so the milestone ledger was corrected from plan task nodes.

### Patterns Established

- Give long cold initialization a health-check `start_period`; reserve retry budgets for steady-state health failure.
- Treat branch-protection configuration as runtime release infrastructure and verify it live, not only through workflow YAML.
- Require each independent Mix graph to pass checked-lock plus unsuppressed audit in the same closure window.

### Key Lessons

Local success is insufficient for a required zero-touch gate when the local build cache differs materially from CI. The clean-run required context is the final proof, and planning metadata should be reconciled before verification timestamps to avoid artificial closeout staleness.

---

## Milestone:v1.42 — ScrypathOps operator/admin UI

**Shipped:**2026-10-04 | **Phases:**1 | **Plans:**8 | **Tasks:**17

### What Was Built

Existing six-surface UI consistency, accessible controls/dialogs, exact-schema recovery and guarded promotion; deterministic browser evidence and Scrypath0.3.15 publication.

### What Worked

Use existing tokens/components, fixture isolation, exact job/task/document joins, direct image inspection and meaningful keyboard/geometry assertions. Independent review found real readiness/observation/focus defects before merge. Existing CI and ReleasePlease provided live proof without new recurring lanes or paid visual APIs.

### What Was Inefficient

Old screenshot/depth assertions and the retry-policy wiring test lagged intentional UI/configuration changes. Correct the nearest contract with its owning change. Bot PR checks needed a normal PR event. Final source/evidence reviews took longer than implementation checks; keep future review scopes explicit and reuse valid reports.

### Patterns Established

Unknown observation stays unknown; original failure history remains evidence. Canonical no-retry hosted proof follows focused iteration. Complete all GSD bookkeeping/archive writes before final attestation, with later receipt external.

### Cost Observations

No paid visual judge or added CI lane. Focused local runs invalidated only affected checks; hosted full browser104/104 took5.9 minutes. Model/session spend was not measured and is not estimated here.

## Milestone: v1.49 — Catalog foundation

**Shipped:** 2026-11-25 | **Phases:** 3 (195 to 197; 198 cut) | **Plans:** 13 | **Requirements:** 20 of 23 (3 cut) | **PRs:** #171, #174, #177, review #180 to #186 and the closeout (no Hex release)

### What Was Built
- phoenix_storybook mounted in ScrypathOps for dev and test only, with production-graph, route and tarball absence proofs.
- `fixtures/scrypath_fixtures`: three fictional adopters built from recorded Meilisearch payload shapes.
- The JOB-03 journey, pure view modules shared by the pages and the stories, one catalog contract test and a seeded storybook.

### What Worked
- Writing the mounted journey before extracting components kept the pages unchanged.
- The maintainer's review in the storybook produced specific, quickly fixable feedback.
- An independent integration check at close found defects every earlier check had passed.

### What Was Inefficient
- The contract tests rendered only the iframe route, so a broken Light theme on story pages passed them and the maintainer review.
- A hosted `ops-ui` red came from not running `mix verify.ops_ui` locally.
- Security verification of the phases was skipped until the closeout.
- The advisory quality lane stayed red for a known cause, which hid new dependency advisories.

### Patterns Established
- Plain tier names (Screens, Flows); whole components at full width, code only for primitives.
- Story frames mirror the picked theme and take their content height.

### Key Lessons
- A permanently red advisory lane stops being read: read its findings on every closeout, or make known causes explicit so a new one stands out.

### Cost Observations
- Model mix: not measured.
- Notable: the closeout integration and security checks together used about 840k subagent tokens.

## Cross-Milestone Trends

- v1.51: re-verify a stale phase report instead of overriding it, and check the shared collector behind every entry point before calling the milestone done.

- v1.49: check a review tool in the reviewer's own conditions (a dark OS, the story page and not only the iframe route), and run each required lane's own command before pushing.

- v1.48: prove each guard both ways (real files pass, planted failures fail) and inventory every pin before changing it; let a recorded checkpoint decide optional scope; follow redirects before recording a "live" fact.

- v1.47: run a review and fix round before shipping deploy-path or gate changes; a green verifier is not a review; build cheap local mirrors of each required lane.

- v1.46: pin and guard before recoloring; audit the merged `main` independently, because per-phase verifiers missed two cross-phase defects.

- v1.45: real-input replay, source-bound preservation, relocation-safe contract consumers, and explicit qualified archive/final-source boundaries.

- v1.44: verify canonical status and archive counts before relocation; distinguish path-selector success from executed test proof; keep final tracking before exact-source attestation.

| Milestone | Phases | Dominant theme |
|-----------|--------|------------------|
| v1.51 | 202-204 | One shared diagnosis and bounded report across Mix, releases and Ops; incident, sentinel, packaged and guide proof |
| v1.49 | 195-197 | Dev-only storybook on fictional adopters, one job end to end, maintainer review in the catalog |
| v1.48 | 192-193 | Docs truth, single-job README, HexDocs regroup by job, drift guards with planted failures, evidence-based cut of the website phase |
| v1.47 | 188.1, 189-191 | Website in the new identity, copy guarded by one data table, old identity deleted, path classifier |
| v1.46 | 186-188 | Offline-pinned brand identity, ops re-skin with one status vocabulary, branded README and HexDocs |
| v1.42 | 172 | Existing-system UI repairs, exact recovery proof, automated acceptance and completion-before-attestation |
| v1.40 | 165-167 | Public tenant/facet contract fixes, host-owned tenant and repair evidence, and an honest dated NOT READY decision |
| v1.39 | 162-164 | Claim-level non-UI readiness baseline, evidence-led dispositions, and a fail-closed NOT READY decision |
| v1.38 | 160-161 | Package-backed Phoenix adopter proof, automated release parity, and zero-human verification default |
| v1.37 | 148-159 | Runtime/architecture quality ratchet, lean CI and release trust, exact-SHA zero-human closeout |
| v1.36 | 144-147 | Four-graph dependency security remediation, behavior preservation, and required zero-touch mounted proof |
| v1.30 | 109-112 | Release/package truth, support intake routing, advisory proof stability, and website/docs truth alignment |
| v1.15 | 62–64 | OPSUI second slice: playground capture, playbook catalog/metadata, bounded team persistence + validate Mix |
| v1.14 | 57–61 | B1 evidence gate + operator playbooks: **`Playbook.V1`**, **`/ops/playbooks`**, portable JSON |
| v1.9 | 42–43 | Per-query tuning: locked pipeline spec, `:per_query` runtime, verify.phase43 |
| v1.8 | 39–41 | Multi-index federation: weights, `:all` expansion, docs + verify.phase41 |
| v1.7 | 36–38 | Meilisearch facet depth: hierarchy, disjunctive counts, scoped text search |
| v1.6 | 29–35 | Adoption golden path + doc contracts + verify story for contributors |
| v1.5 | 27–28 | Index contract drift reporting + operator Mix/docs/verify gate |
| v1.4 | 24–26 | Hex package parity + narrow hot settings + operator rollups |
| v1.3 | 18–23 | Meilisearch-native depth + release parity + operator honesty |

---

## Milestone: v1.5 — Operator drift and schema-diff tooling

**Shipped (planning):** 2026-04-18  
**Phases:** 2 | **Plans:** 5 | **Hex:** `scrypath 0.3.3` (in-repo at archive)

### What was built

Structured declared-vs-live index contract drift on **`Scrypath.*`** with optional reconcile attachment; **`mix scrypath.index.contract_drift`**; operator guides and **`mix verify.phase28`** locking ExDoc + focused tests.

### What worked

Reusing **`OperatorTask`** / **`Config.resolve!`** patterns from settings diff kept CLI behavior predictable; a dedicated verify task made the milestone boundary auditable without widening integration scope.

### What was inefficient

`gsd-sdk query milestone.complete` was unavailable in this environment, so archival steps were performed manually once — acceptable for a small milestone, but easy to drift from the canonical GSD automation path.

### Key lessons

Treat **`audit-open` noise** (passed UAT still flagged; missing quick-task stubs) as **defer-at-close** with a dated **`STATE.md`** table so milestone close does not block on historical tooling artifacts.

---

## Milestone: v1.4 — Public package parity & operator depth

**Shipped (planning):** 2026-04-17  
**Phases:** 3 | **Plans:** 8 | **Hex:** `scrypath 0.3.1`

### What was built

Release automation tightened for pre-1.0 semver; post-publish `release_parity` wired on both publish workflows; maintainer docs + README pins; bounded `hot_apply/3` for three live settings keys with Mix integration; failure rollups by `reason_class` with dedicated verify task.

### What worked

Reusing the existing Release Please + Actions path kept the ship mechanical; contract tests on workflow YAML prevented ordering regressions.

### What was inefficient

Milestone bookkeeping briefly lagged the branch (Phases 25–26 landed before Phase 24 SHIP); resolved by explicit SHIP gate + checklist before archive.

### Key lessons

Treat “planning milestone complete” and “Hex artifact live” as separate gates in STATE until both are true, then run **`/gsd-complete-milestone`** immediately after to avoid drift.

---

## Milestone: v1.3 — Search Power That Phoenix Teams Reach For

**Shipped (planning):** 2026-04-17  
**Phases:** 6 | **Plans:** 18 (roadmap accounting)

### What was built (planning + engineering)

Release-parity Mix gates and CI hygiene; relevance tuning and settings drift tools; faceted search and LiveView guide; federated `search_many/2`; operator `FailedWork` depth + drift recovery guide; v1.2 Nyquist validation artifacts.

### What worked

Dedicated terminal phase for VALIDATION closure (Phase 23) kept evidence review separate from feature diffs.

### What was inefficient

`REQUIREMENTS.md` checklist rows lagged traceability until milestone close; resolved during archive sync.

### Key lessons

Keep requirement bullets, traceability table, and roadmap phase status in lockstep to avoid “Executing” table rows after work landed.
