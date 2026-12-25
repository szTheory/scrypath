# Roadmap: Scrypath

## Milestones

- 🚧 **v1.51 Agent diagnosis** — Phases 202–204 (seven estimated plans, approved 2026-12-24)
- ✅ **v1.50 Adopter-ready** — Phases 199, 199.1, 200 and 201 (10 plans, 22 requirements, Hex 0.4.0 through 0.4.2, 2026-12-24, verification override) — [archive](milestones/v1.50-ROADMAP.md)
- ✅ **v1.49 Catalog foundation** — Phases 195–197 (3 phases, 13 plans, 20 of 23 requirements; Phase 198 and SCALE-01 to SCALE-03 cut by the maintainer; shipped to `main` via PRs #171, #174, #177 and review PRs #180 to #186 plus the closeout; `tech_debt`; not released to Hex) — [archive](milestones/v1.49-ROADMAP.md)
- ✅ **v1.48 Discovery and onboarding** — Phases 192–193 (2 phases, 6 plans, 13 of 16 requirements; Phase 194 and SITE-07 to SITE-09 cut at the entry-point checkpoint; shipped to `main` 2026-11-21 via PRs #160, #163, #164; `tech_debt`; Hex 0.3.20 carries Phase 192, the Phase 193 regroup waits for the next release) — [archive](milestones/v1.48-ROADMAP.md)
- ✅ **v1.47 Brand completion** — Phases 188.1, 189–191 (4 phases, 8 plans, 18 of 18 requirements; shipped to `main` 2026-11-20 via PRs #149, #152, #153, #154; `tech_debt`; not released to Hex; website deployed) — [archive](milestones/v1.47-ROADMAP.md)
- ✅ **v1.46 Brand foundation and re-skin** — Phases 186–188 (3 phases, 16 plans, 27 of 29 requirements; shipped to `main` 2026-11-19 via PRs #137, #138, #139, #143; `tech_debt`; not released to Hex; Phases 189 and 190 landed in v1.47) — [archive](milestones/v1.46-ROADMAP.md)
- ✅ **v1.45 Foundation and CI** — Phases 182–185 (archived locally 2026-11-01; qualified `tech_debt` closeout; final-source acceptance external; merge/publication separate) — [archive](milestones/v1.45-ROADMAP.md)
- ✅ **v1.44 Sync correctness** — Phases 178–181 (4 phases, 17 plans, 45 tasks; archived locally 2026-10-26; `tech_debt` carried forward; PR #122 merge/publication pending) — [archive](milestones/v1.44-ROADMAP.md)
- ✅ **v1.43 ScrypathOps UI refinement** — Phases 173–177 (5 phases, 21 plans; archived 2026-10-25; first shipped in `scrypath` 0.3.16) — [archive](milestones/v1.43-ROADMAP.md)
- ✅ **v1.42 ScrypathOps operator/admin UI** — Phase 172 (1 phase, 8 plans; archived2026-10-04) — [archive](milestones/v1.42-ROADMAP.md)
- ✅ **v1.41 Readiness Gate Follow-Through** — Phases 168–171 (4 phases, 19 plans; archived 2026-10-02; `tech_debt` accepted; original Phase 170 decision remains NOT READY at its cutoff; later separate readiness assessment is READY) — [archive](milestones/v1.41-ROADMAP.md)
- ✅ **v1.40 Readiness Evidence Closure** — Phases 165–167 (archived locally 2026-09-27; no Hex release; assessment remains NOT READY) — [archive](milestones/v1.40-ROADMAP.md)
- ✅ **v1.39 Pre-Operator UI Quality Readiness Ratchet** — Phases 162–164 (archived locally 2026-09-26) — [archive](milestones/v1.39-ROADMAP.md)
- ✅ **v1.38 Packaged Adopter Proof** — Phases 160–161 (shipped 2026-09-25; `scrypath 0.3.13`) — [archive](milestones/v1.38-ROADMAP.md)
- ✅ **v1.37 Code Quality Ratchet** — Phases 148–159 (shipped 2026-08-26) — [archive](milestones/v1.37-ROADMAP.md)
- ✅ **v1.36 Dependency Security Remediation** — Phases 144–147 (shipped 2026-08-25) — [archive](milestones/v1.36-ROADMAP.md)
- ✅ **v1.35 Brand System & Logo Identity** — Phases 137–143 (shipped 2026-06-24) — [archive](milestones/v1.35-ROADMAP.md)
- ✅ **v1.34 Both-Themes Perfection — Dark Signature + AA Gate** — Phases 128–136 (shipped 2026-06-29) — [archive](milestones/v1.34-ROADMAP.md)

## Current Posture

The maintainer approved the v1.51 roadmap on 2026-12-24. v1.50 is archived. The [audit](milestones/v1.50-MILESTONE-AUDIT.md) records the Phase 199 verification exception and the testing guide configuration conflict. The open promotion and review findings carry forward.

v1.49 Catalog foundation is closed and archived ([audit](milestones/v1.49-MILESTONE-AUDIT.md), `tech_debt`, closed with a recorded override: the phase reports predate the review changes). The adopted order after v1.50 is v1.51 agent diagnosis, v1.52 catalog breadth ([rolling roadmap](reference/ROLLING-ROADMAP.md)).

v1.48 Discovery and onboarding is archived ([audit](milestones/v1.48-MILESTONE-AUDIT.md), `tech_debt`, no unsatisfied requirement; the optional website phase was cut at the entry-point checkpoint, see [research/v1.48-prep/CHECKPOINT.md](research/v1.48-prep/CHECKPOINT.md)).

`deep-quality` is an advisory red. Besides the known cause (cloak and cloak_ecto via optional sigra, until sigra ships without a hard `cloak_ecto` requirement), the flop, db_connection and phoenix advisories listed in the v1.49 audit were patched on 2026-11-25, and the retired sigra 1.20.0 release is reported too. The audit stays fail-closed. The v1.45 archive keeps its documented debt and historical verification overrides.

## v1.51 — Agent diagnosis

## Phases

The [research](research/v1.51/SUMMARY.md) proposes six plans, two per phase. The evidence contract comes first so both entry points and Search health can use the same verdict rules. The final phase tests the packaged release and the incident guide together.

- [x] **Phase 202: Evidence Model and Contract** - An operator can tell what each source observed, which work needs attention and what to inspect next. (completed 2026-12-24)
- [x] **Phase 203: Shared Adapters and Ops Parity** - Operators get the same diagnosis from Mix and a deployed host, and Search health agrees for the same schema. (completed 2026-12-24)
- [x] **Phase 204: Incident and Packaged Acceptance** - An operator can follow a tested incident guide and interpret a bounded diagnosis in a clean release. (completed 2026-12-24)

## Phase Details

### Standing rules

The four standing requirements map to Phase 202 for traceability and apply throughout the milestone.

- Limit the public change to the diagnosis function, command and report contract. Keep existing dependencies and the separate fixtures project. Ask before extending scope or exceeding seven plans. Each phase has a five-plan cap.
- Use scoped commits and preserve local config and state edits. Run local mirrors of required lanes before pushing, record skips and require green hosted checks on the PR head. Exercise keyed external contracts. For affected Ops screens, follow the [Ops review route](../examples/scrypath_ecommerce/e2e/UI-REVIEW.md).
- A release PR merge or Hex publication requires explicit maintainer approval. Test the local package first. If published, verify the published release.
- After Phase 204, offer the maintainer a review on the refreshed storybook and record feedback before audit and archival.

### Phase 202: Evidence Model and Contract

**Goal**: An operator can tell what each source observed, which work needs attention and what to inspect next.
**Depends on**: Nothing
**Requirements**: OBS-01, OBS-02, OBS-03, OBS-04, RPT-01, RPT-02, FLOW-01, FLOW-02, FLOW-03, FLOW-04
**Success Criteria** (what must be TRUE):

1. Source tests distinguish an unused queue, an unread queue, a failed read and truncated history. Failing either source preserves the other’s evidence. Empty cut windows, scoped keys that hide tasks and unavailable Oban instances exercise the missing-evidence paths.
2. Verdict tests distinguish an invocation error, incomplete observation and an observed problem. A known problem survives missing evidence. Clear requires sufficient evidence for each required source in the selected sync mode. Existing status and failed-work contract tests pass.
3. Incident tests check bounded counts, reason classes and source-qualified references for overlapping IDs. Each permitted next check explains what to inspect and why. Dispatch and completion alone never establish document visibility.
4. Contract tests pin format and library versions, schema, sync mode, observation time, environment, types, enumerations, error shapes, compatibility and unknown-version handling. An unset environment reports unknown.
5. Boundary tests enforce field, list and total output limits and signal omissions. Only allowlisted fields appear. Raw records, payloads, credentials, URI userinfo, arbitrary backend messages and executable repairs are excluded.

**Plans**: 2 estimated

### Phase 203: Shared Adapters and Ops Parity

**Goal**: Operators get the same diagnosis from Mix and a deployed host, and Search health agrees for the same schema.
**Depends on**: Phase 202
**Requirements**: CLI-01, CLI-02, OPS-01
**Success Criteria** (what must be TRUE):

1. Process tests parse exactly one JSON document on stdout for a single schema and check documented exit outcomes for clear, problem, incomplete and tool error. Diagnostics go to stderr.
2. With identical evidence and clock, the Mix task and the Mix-free library function produce equivalent reports. The function returns normally without starting the host application or workers or halting the node.
3. Automated checks compare Search health with the report on affected screens, including partial history. Fleet and recovery regression tests pass alongside `mix verify.ops_ui`.

**Plans**: 3
**UI hint**: yes

### Phase 204: Incident and Packaged Acceptance

**Goal**: An operator can follow a tested incident guide and interpret a bounded diagnosis in a clean release.
**Depends on**: Phase 203
**Requirements**: EVAL-01, EVAL-02, REL-01, DOC-01
**Success Criteria** (what must be TRUE):

1. Deterministic incidents and held-out cases assert verdicts, source states, work references and next checks for unread queues, pending reindex, overlapping IDs, missing history and hostile text. Model scores remain advisory.
2. Sentinel tests detect leaks in reports, failures, stdout, stderr, library logs and telemetry. Read-path checks fail on mutations or unexpected calls.
3. A clean consumer builds a release from the package and runs the fixed host wrapper with keyed Meilisearch and read-only database access. Permission tests establish the minimum grants and process tests check output and exit behavior.
4. Fresh release evaluation without a running queue reports the actual evidence available. A live-node invocation returns and the node remains running.
5. Executable guide examples exercise Mix and the release wrapper with the test stub intact after runtime configuration. The guide covers schema allowlisting, credential scope, evidence limits, missing observations, exits, host logging and instrumentation limits, and unrestricted shell authority.

**Plans**: 2

## Progress

| Phase | Plans Complete | Status | Completed |
|-------|----------------|--------|-----------|
| 202. Evidence Model and Contract | 2/2 | Complete    | 2026-12-24 |
| 203. Shared Adapters and Ops Parity | 3/3 | Complete    | 2026-12-24 |
| 204. Incident and Packaged Acceptance | 2/2 | Complete    | 2026-12-24 |
