# Diagnosis report format 0.1

This internal contract defines one JSON object per schema. The encoder returns `{outcome, json}`, where outcome is `:clear`, `:problem`, `:incomplete` or `:error`. The future command maps these to exit statuses 0, 2, 3 and 1 respectively; an invocation or tool error is also 1. This phase does not add a command or a public API.

Successful documents have exactly these top-level fields:

| Field | Type and meaning |
| --- | --- |
| `format` | string `"0.1"` |
| `scrypath_version` | bounded application version string, or `"unknown"` |
| `schema` | loaded searchable module name, at most 255 bytes |
| `mode` | `"inline"`, `"manual"`, or `"oban"` |
| `observed_at` | UTC ISO 8601 timestamp |
| `environment` | explicit `"dev"`, `"test"`, `"prod"`, `"staging"`, `"preview"`, or `"unknown"`; never inferred |
| `outcome` | `"clear"`, `"problem"`, or `"incomplete"` |
| `priority` | `"failed"`, `"retrying"`, `"pending"`, or null |
| `sources` | object with `backend` and `queue` source objects |
| `references` | array of `{source, id, state, reason}` objects |
| `checks` | array of `{code, explanation}` objects |

Each source contains exactly `state`, `unavailable_reason`, `visibility`, `cuts`, `success_cuts`, `counts`, `reason_counts` and `details_omitted`. State is `observed`, `unused`, `unread` or `error`; visibility is `verified` or `unverified`. Unavailable reason is null for observed sources, `sync_mode` for unused, `oban_not_available`, `no_running_instance` or `unsupported_engine` for unread, and `read_failed` for errors. Relevant `cuts` contain only `failed`, `retrying`, `pending`; `success_cuts` contain `succeeded` or `older_completed` and do not by themselves make the verdict incomplete.

For observed sources, `counts` contains `failed`, `retrying` and `pending`, each with nonnegative integer `value` and boolean `lower_bound`. An absent source has null counts and reason counts, not zero. `reason_counts` counts all observed work by the closed classes `transport`, `validation`, `backend_rejected`, `queue_exhausted` and `unknown`; absent classes are omitted. Pending and retrying work without a recognized error uses `unknown`. The categories preserve the collector's classification, including cancelled backend tasks as failed. Counts and reason counts describe the retained observation, not global totals. The lower-bound flag identifies a cut in that category.

Each reference identifies `backend` or `queue`, a canonical decimal string ID, the work category (`failed`, `retrying`, `pending`), and one of the reason classes above. Nonnegative integers and fully consumed ASCII decimal strings of at most 20 digits qualify. IDs are canonicalized, deduplicated per source, sorted numerically descending, and limited to 20 per source. Invalid IDs, duplicates and sampling set `details_omitted` independently of list cuts and do not change counts or verdict. Equal IDs from different sources remain distinct.

Check codes are `inspect_failed`, `inspect_retrying`, `inspect_pending`, `inspect_backend` and `inspect_queue`. Their explanations are fixed text describing a read-only investigation and its purpose. They contain neither commands nor repair instructions. A problem takes priority over missing evidence, and the relevant gap check remains present. Clear requires no work and complete, verified required evidence; otherwise an observation without work is incomplete.

The complete encoded document is limited to 32,768 bytes. Serialization failure, an oversized document, invalid invocation or unsupported format returns the fixed object `{"format":"0.1","outcome":"error","error":"report_unavailable"}`. No raw exception, input record, payload, credential, URI, index name or recovery data is included. A consumer must check the version, required fields, types and closed codes before interpreting evidence and reject unsupported values. Format 0.1 is closed: changes to fields or code meanings require a versioned compatibility decision. The current internal encoder checks its input and emits these fixed values; a future external consumer must implement its own validation at its boundary.

For example, a failed backend task ID 9 with validation classification and a failed queue read produces `outcome: "problem"`, `priority: "failed"`, one backend reference, `backend.state: "observed"`, `queue.state: "error"` with null counts, and checks `inspect_failed` and `inspect_queue`. The incident test decodes this shape and checks the error text is absent.

Reads are independent, non-atomic observations of retained history. A returned task scoped to the target index is a tested witness for the examined keyed backend behavior; an empty history is not a witness. History retention and authorization can limit what is observable. Neither dispatch nor task completion proves current document visibility. Host applications own their logging, credentials and deployment permissions; this report does not sanitize logs produced elsewhere.
