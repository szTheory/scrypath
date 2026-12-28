# Phase 203: Shared Adapters and Ops Parity - Discussion Log

> Audit trail only. Decisions are in CONTEXT.md.

**Date:** 2026-12-24
**Phase:** 203
**Areas discussed:** public interfaces, Search health, lifecycle, parity

## Public interfaces

| Option | Description | Selected |
| --- | --- | --- |
| Shared JSON return | One library function and one Mix task use the same contract | ✓ |
| Separate structured result | Adds a second compatibility contract | |

**User’s choice:** Approve the recommended interfaces.

## Search health

| Option | Description | Selected |
| --- | --- | --- |
| Shared observations | Retain evidence from each source and show gaps | ✓ |
| Existing status only | Loses sibling evidence on errors | |

**User’s choice:** Approve shared verdict and visible gaps.

## Decided autonomously

[auto] [CLI] — Use existing modules only and reject extra arguments without echoing.
[auto] [Lifecycle] — Leave host startup to the caller.
[auto] [Ops] — Preserve layout, bounded fleet scans and recovery links.
[auto] [Verification] — Compare matching evidence across entry points and rendered screens.

## Deferred Ideas

Phase 204 owns full packaged proof. Repair actions remain outside v1.51.
