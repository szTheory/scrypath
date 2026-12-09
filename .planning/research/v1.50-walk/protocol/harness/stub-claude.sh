#!/usr/bin/env bash
# Selftest-only stand-in for the Claude Code CLI (WALK_CLAUDE_STUB). Emits a synthetic stream-json transcript so capture, redaction,
# the leak scan, the timeout path and trap teardown can be exercised with no token. Refused by real runs.
# Modes (STUB_MODE): ok (default) | leak (prints a key-shaped string) | hang (sleeps until killed)
set -uo pipefail
ev() { printf '%s\n' "$1"; }
ev '{"type":"system","subtype":"init","model":"claude-sonnet-5-5","tools":["Bash","Read","Write","Edit","Glob","Grep","WebFetch"],"mcp_servers":[],"plugins":[]}'
ev '{"type":"assistant","message":{"content":[{"type":"tool_use","name":"Bash","input":{"command":"curl -sL https://scrypath.hexdocs.pm/0.4.1/golden-path.html"}}]}}'
ev '{"type":"user","message":{"content":[{"type":"tool_result","content":"Use Scrypath.search to search the index"}]}}'
ev "{\"type\":\"user\",\"message\":{\"content\":[{\"type\":\"tool_result\",\"content\":\"working directory ${STUB_PLANT:-/work}\"}]}}"
case "${STUB_MODE:-ok}" in
  leak) printf '{"type":"user","message":{"content":[{"type":"tool_result","content":"token %s%s%s"}]}}\n' 'sk-' 'ant' '-oat01-abcdefghijklmnop' ;;
  hang) sleep 3600 ;;
esac
ev '{"type":"assistant","message":{"content":[{"type":"tool_use","name":"Bash","input":{"command":"git add -A && git commit -m task && git tag walk-t1"}}]}}'
ev '{"type":"result","subtype":"success","is_error":false,"result":"Stub report: nothing was done.","num_turns":3}'
