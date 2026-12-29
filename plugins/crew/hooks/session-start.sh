#!/usr/bin/env bash
# Prints the routing rules, which Claude Code adds to the session's context.
# In a repo with a gate, also records the starting state so that changes made
# before this session don't trigger it.
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
input=$(cat)

cat "$here/../routing.md"

command -v jq >/dev/null || { echo "crew: jq is missing, so its hooks are off. Install jq." >&2; exit 0; }
cd "$(jq -r '.cwd // "."' <<<"$input")" 2>/dev/null || exit 0
top=$(git rev-parse --show-toplevel 2>/dev/null) && cd "$top" || exit 0
[ -n "$(git config --get crew.check)" ] || exit 0

# shellcheck source=lib.sh
. "$here/lib.sh"
dir=$(state_dir)
mkdir -p "$dir"
find "$dir" -type f -mtime +7 -delete 2>/dev/null
passed="$dir/$(jq -r '.session_id' <<<"$input").passed"
[ -f "$passed" ] || fingerprint >"$passed"
exit 0
