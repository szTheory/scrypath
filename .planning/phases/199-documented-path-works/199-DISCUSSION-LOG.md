# Phase 199: Documented path works - Discussion Log

> **Audit trail only.** Do not use as input to planning, research, or execution agents.
> Decisions are captured in CONTEXT.md — this log preserves the alternatives considered.

**Date:** 2026-11-30
**Phase:** 199-Documented path works
**Areas discussed:** guide path and settings step (A), `sortable:` and set comparison (B), Oban queue
observation (C), long task history (D), PATH-06 leads and neighbors (E), proof, slicing and release (F),
adversarial review (G)

**Method.** The maintainer asked for every area to be considered with a subagent fan-out and a synthesized
recommended set. Six researchers (one per area) ran against a disposable keyed Meilisearch 1.15.2, then one
independent reviewer reran the scope- and risk-changing claims and ruled on conflicts. Per-option tables for
each area are in the notes under `.planning/research/199-discuss/`. Only decisions changing public API,
destructive behavior or scope were put to the maintainer.

---

## Result flags (operator results)

| Option | Description | Selected |
|--------|-------------|----------|
| Yes, add it (Recommended) | Fields and three error reasons; old truncation error retired; plain list errors when queue unread | ✓ |
| No new fields | No partial or not-observed signal; one success criterion reopened | |

**User's choice:** Yes, add it.

## New function

| Option | Description | Selected |
|--------|-------------|----------|
| Yes, add it (Recommended) | `Scrypath.apply_settings/2`; next release 0.4.0 | ✓ |
| No new function | Guide teaches an app module with four internal calls; 0.3.22 | |

**User's choice:** Yes, add it.

## Reindex leftover

| Option | Description | Selected |
|--------|-------------|----------|
| Yes, if not newer (Recommended) | Delete at next run only when no newer than live | ✓ |
| No, never delete | Second reindex keeps failing; manual delete documented | |

**User's choice:** Yes, if not newer.

## Extra fixes

| Option | Description | Selected |
|--------|-------------|----------|
| Add both (Recommended) | Send primary key; create live index on first reindex | ✓ |
| Id fix only | First reindex stays broken | |
| Neither, record them | Findings only | |

**User's choice:** Add both.

## Error rule (follow-up)

The first question described only the empty case; the review recommended a stricter rule.

| Option | Description | Selected |
|--------|-------------|----------|
| Always error (Recommended) | Plain list errors whenever the queue was not read | ✓ |
| Error only if empty | Meilisearch rows returned with nothing saying the queue is missing | |

**User's choice:** Always error.

## Conflicts ruled by the review

- Run only the golden path live; siblings get an offline contract.
- Reindex deletion at next run start, not after swap; unique target names rejected (they break several
  consumers).
- Unrecognized settings passthrough left out of the phase.
- Oban reader limited to Basic and Lite engines, 2 s per query and 5 s total.
- Keyed root `compose.yaml`, retry copy and extra screen copy dropped.

## Claude's Discretion

Internal names and layout; D-39's concurrency guard method within the stated limit; the live-index-absent
rule in D-39 (added during synthesis).

## Deferred Ideas

See CONTEXT.md `<deferred>`.
