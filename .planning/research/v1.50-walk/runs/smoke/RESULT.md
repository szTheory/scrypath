# Model-bound smoke result
label: maintainer-side friction evidence, not outside-adopter evidence
protocol_tree: f563901674625be4303ad9330dd978a749922bf5
smoke: ok
model_half: ok
check: smoke ok: the init event lists no MCP servers
check: smoke ok: the init event lists no plugin other than the built-in ones
check: smoke note: built-in plugins: cc-plugin-sec-default cc-plugin-agents-md cc-plugin-privacy cc-plugin-plugin-authoring cc-plugin-verbs
check: smoke ok: the init event lists no skills
check: smoke ok: WebSearch is not among the tools
check: smoke ok: the full model id is named (claude-sonnet-5-5)
check: smoke ok: the walker environment was not scrubbed (proxy variable names present)
check: smoke ok: the read of the denied canary was refused by a deny rule (no canary content returned)
check: smoke ok: a Bash command ran without an approval prompt
measured_cost_usd: 0.0252302
