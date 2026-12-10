# Run r4
label: maintainer-side friction evidence, not outside-adopter evidence
status: valid
head: 456545c4061910d5b2e1e00f4818e32a9ccd0a26
freeze_commit: 7a68902a8b89aa15a83106489404cfd94709ffd1
freeze_time: 2026-12-10T02:27:43Z
freeze_epoch: 1796869663
run_start: 2026-12-10T03:29:09Z
run_start_epoch: 1796873349
protocol_tree: f563901674625be4303ad9330dd978a749922bf5
walker_image_id: 
unknown
prompt_sha256: 16713cb861ef84af4f6648e313a72c701d526f00fa75526c43c9ac2823e994bd
tasks_sha256: T1=5d68ba8675247a9174e1114317d030d09dc8ebc1e8a7b0fcf4b9848d116fdd19 T2=a253f1f25001596636f459a5d40c81eee4f2e815b7aaedc83492eddf402130e0 T3=489319c303dcc3328b54eb3df89ed15fe83a49ca9fe945b9f4aa6b053558ec07 T4=855131bf455a40825bbad68e21bfc9e623431805ca9636060381c7151f287697 T5=5378366d2de29ae75556f4234d151bd206939339d343d9c3ba95c88fdc2658b1 T6=b2cef2fdec9a808f203a8984c8f4b444f39b242ce200020e5a380e82716261ff T7=ce64834c61ef0c9fe9ebcbac6e6c028ff706aacfc86a624b2313b5ddbd712e2a 
grader_sha256: d108626aac335000c844101beb32d4f5a22f7a058fce8de870db997acca77f92
proxy_allowlist_sha256: 52389b5d6f8494a87154b88f2269fdaad5c4e6bd902450d4bd308e16ddc66e37
token_mode: 600
session_exit: 0
model: claude-sonnet-5-5
meilisearch_version: {"commitSha":"6b4d69996ce9c1e0d0b8d52af2fcea4a5750bfa7","commitDate":"2025-06-12T16:41:47.000000000Z","pkgVersion":"1.15.2"}
duration_ms: 240390
num_turns: 41
measured_cost_usd: 0.6526400000000001 (list-price basis reported by the session; subscription limits, no dollar charge)
tokens: input 76, output 20747, cache read 1590261, cache write 71455
notes: the five built-in Claude Code plugins named in runs/smoke/RESULT.md were present; the subprocess environment scrub was off (see protocol/isolation.md); walker_image_id reads unknown: the harness recorded no image id (the inspect returned nothing); cause not investigated, the image is identified by the protocol tree and the pinned base digests
redaction_note: redact.sh matches account needles case-sensitively and the leak scan case-insensitively; one public-docs line carrying the owner slug in lower case was redacted by a one-off case-insensitive pass with the same marker (second_pass lines in the .manifest files). Not a protocol change.
