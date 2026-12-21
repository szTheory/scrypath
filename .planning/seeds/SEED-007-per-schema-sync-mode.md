---
slug: per-schema-sync-mode
title: Per-schema sync mode in Scrypath and ScrypathOps
status: planted
created: 2026-12-21
updated: 2026-12-21
trigger_when: the operator UI's per-schema sync-mode model is judged good, or an adopter needs different write paths for different schemas, or the next backend/API planning pass
planted_during: v1.50 milestone-end review, while tightening Search health and the flow stories
---

# Seed: per-schema sync mode

## Provenance

The maintainer, 2026-12-21, while reviewing Search health in the storybook: the page tied the sync mode to the schema count, and the maintainer asked whether schemas could sync differently. The answer: the UI is ahead of the backend here, and that is acceptable for now.

## Current backend

- `sync_mode` is a runtime option on each Scrypath call (`Scrypath.Options`, default `:inline`), configured in the host's `:scrypath` app config.
- `Scrypath.Schema` has no `sync_mode` key; its declaration is metadata for config, fields, filterable, faceting, sortable, settings, document_id, document_source, backend, tenant_field, fan_outs and preload.
- ScrypathOps passes one mode to every schema. The posture row carries `@status.mode`, but it is that same value, not a per-schema override.

## Target

- `Scrypath.Schema` accepts an optional `sync_mode:` override, with the app config as the default; queue and attempt settings could follow.
- ScrypathOps reads the effective mode per schema and shows it in that schema's evidence group.
- Production cases: high-volume schemas through Oban, small or reference schemas inline, manual for migrations — without forcing one write path on the whole installation.

## What is already ahead

- Search health's evidence-group title uses the per-schema mode (`@status.mode`).
- The storybook flow can render a two-schema fixture with different modes, marked render-only until the backend supports it.

## Revisit trigger

Open this when the operator UI's per-schema model is judged good, when an adopter needs different write paths, or when the backend/API surface is next planned.
