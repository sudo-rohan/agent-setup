#!/usr/bin/env bash
# Notes when an agent of the crew starts and ends, for crew stats: which one, its model, and the one
# word that it ends its report with, such as SHIP. Nothing else of what it said or did.
# Runs only when there is an agent, so small work isn't held up by it.
command -v jq >/dev/null || { cat >/dev/null; exit 0; }
# shellcheck source=lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
input=$(cat)
cd "$(jq -r '.cwd // "."' <<<"$input")" 2>/dev/null && git rev-parse --git-dir >/dev/null 2>&1 || exit 0
# The reviewer's verdict is its last line, the tester's and the runner's their first.
line=$(jq -r '
  (.last_assistant_message // "" | split("\n") | map(select(test("[A-Za-z]")))) as $l |
  (.agent_type // "" | sub("^crew:"; "")) as $who |
  [ (if .hook_event_name == "SubagentStart" then "start" else "end" end), $who, (.agent_id // "-"), (.model // "-" | if type == "string" then . else .id // "-" end),
    (if $who == "reviewer" then ($l[-3:] | join(" ") | if test("FIX FIRST") then "fix" elif test("SHIP") then "ship" else "-" end)
     elif $who == "tester" then ($l[:3] | join(" ") | if test("NOT READY") then "fix" elif test("READY") then "ship" else "-" end)
     elif $who == "runner" then ($l[:2] | join(" ") | if test("FAIL") then "fix" elif test("PASS") then "ship" else "-" end)
     else "-" end) ] | map(gsub("[^A-Za-z0-9._\\[\\]-]"; "")) | map(if . == "" then "-" else . end) | @tsv' <<<"$input") || exit 0
f=$(agents_file)
{ mkdir -p "$(dirname "$f")" && printf '%s\t%s\n' "$(date +%s)" "$line" >>"$f"; } 2>/dev/null
exit 0
