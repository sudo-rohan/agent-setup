#!/usr/bin/env bash
# Prints the routing rules, which Claude Code adds to the session's context,
# and how to use the code graph if graphify is installed and the repo is big.
# In a repo with a gate, also records the starting state so that changes made
# before this session don't trigger it.
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
input=$(cat)

cat "$here/../routing.md"

command -v jq >/dev/null || exit 0 # gate.sh tells the user
# shellcheck source=lib.sh
. "$here/lib.sh"
cd "$(jq -r '.cwd // "."' <<<"$input")" 2>/dev/null || exit 0
top=$(git rev-parse --show-toplevel 2>/dev/null) && cd "$top" || exit 0

# On a small repo, search answers everything that a graph could.
if command -v graphify >/dev/null && [ "$(git ls-files | wc -l)" -ge 300 ]; then
  cat "$here/../graph.md"
fi

check=$(git config --get crew.check)
[ -n "$check" ] || exit 0
printf '\nThis repo has a check: `%s`. Run it as `crew check`, which answers at once if this exact code has already passed. Use that in briefs too.\n' "$check"
full=$(git config --get crew.full) &&
  printf 'Before a pull request, and at the end of deep work, run the longer one too: `crew check --full` (`%s`).\n' "$full"

dir=$(state_dir)
mkdir -p "$dir"
find "$dir" -type f -mtime +7 ! -name log ! -name agents -delete 2>/dev/null
passed="$dir/$(jq -r '.session_id' <<<"$input").passed"
[ -f "$passed" ] || { fingerprint >"$passed"; git rev-parse -q --verify HEAD >"${passed%.passed}.base"; }
exit 0
