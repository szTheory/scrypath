# Run r1
label: maintainer-side friction evidence, not outside-adopter evidence
status: valid
head: 8e254509f7a2a49181abb3ce74073970907e67b0
freeze_commit: 6740672ed96e553f6a7ad5159818f58a455abf6c
freeze_time: 2026-12-09T21:52:23Z
freeze_epoch: 1796853143
run_start: 2026-12-09T22:08:32Z
run_start_epoch: 1796854112
protocol_tree: ec581ec646845a3b55ceaa88ece55d2ea202ed65
walker_image_id: sha256:b707d467d285fe919820a5ea212c63f818f40de87b41bbea9c834c9bf5f9c734
prompt_sha256: 274391cbed20b1064419c20ea5723d87edcda53eb09b41548779beaa9af95092
tasks_sha256: T1=91116e85c68250c66502c119ec4425d036ff4a77af13e23b0b516abe14f5538e T2=a253f1f25001596636f459a5d40c81eee4f2e815b7aaedc83492eddf402130e0 T3=489319c303dcc3328b54eb3df89ed15fe83a49ca9fe945b9f4aa6b053558ec07 T4=855131bf455a40825bbad68e21bfc9e623431805ca9636060381c7151f287697 T5=5378366d2de29ae75556f4234d151bd206939339d343d9c3ba95c88fdc2658b1 T6=b2cef2fdec9a808f203a8984c8f4b444f39b242ce200020e5a380e82716261ff T7=ce64834c61ef0c9fe9ebcbac6e6c028ff706aacfc86a624b2313b5ddbd712e2a 
grader_sha256: 7d34c1f0bd72c757b1a5dbc6dfb8964a219fa1768b4ab601f6cad59a94071e75
proxy_allowlist_sha256: 52389b5d6f8494a87154b88f2269fdaad5c4e6bd902450d4bd308e16ddc66e37
token_mode: 600
session_exit: 0
model: claude-sonnet-5-5
meilisearch_version: {"commitSha":"6b4d69996ce9c1e0d0b8d52af2fcea4a5750bfa7","commitDate":"2025-06-12T16:41:47.000000000Z","pkgVersion":"1.15.2"}
duration_ms: 342008
num_turns: 59
measured_cost_usd: 0.9268 (list-price basis reported by the session; subscription limits, no dollar charge)
tokens: input 114, output 26279, cache read 3121413, cache write 87867
notes: the five built-in Claude Code plugins named in runs/smoke/RESULT.md were present; the subprocess environment scrub was off (see protocol/isolation.md)
redaction_note: redact.sh matches account needles case-sensitively and the leak scan case-insensitively; two public-docs lines carrying the owner slug in lower case were redacted by a one-off case-insensitive pass with the same marker (counts in the .manifest files). Not a protocol change.
