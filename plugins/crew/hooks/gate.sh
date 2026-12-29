#!/usr/bin/env bash
# When Claude is about to stop, runs the repo's own check if files have changed
# since it last passed. A failure sends Claude back to work with the output.
#
#   Turn on:   git config crew.check "npm test"
#   Turn off:  git config --unset crew.check     (or set CREW_GATE=off)
#
# The command lives in .git/config, which a clone never carries, so opening
# someone else's repo cannot make this run anything.
input=$(cat) # read first: leaving early would break the sender's pipe
[ "${CREW_GATE:-}" = off ] && exit 0
command -v jq >/dev/null || exit 0
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
get() { jq -r "$1" <<<"$input"; }

[ "$(get '.permission_mode // ""')" = plan ] && exit 0
cd "$(get '.cwd // "."')" 2>/dev/null || exit 0
top=$(git rev-parse --show-toplevel 2>/dev/null) && cd "$top" || exit 0
check=$(git config --get crew.check)
[ -n "$check" ] || exit 0

# Subagents still working means the code is half-written. Check when they finish.
[ "$(get '[.background_tasks[]? | select((.type // "") | test("agent|teammate|workflow"))] | length')" -gt 0 ] 2>/dev/null && exit 0

# shellcheck source=lib.sh
. "$here/lib.sh"
dir=$(state_dir)
mkdir -p "$dir"
id=$(get '.session_id')
passed="$dir/$id.passed" tries="$dir/$id.tries"

[ "$(cat "$passed" 2>/dev/null)" = "$(fingerprint)" ] && exit 0

if out=$(bash -c "$check" 2>&1); then
  fingerprint >"$passed"
  rm -f "$tries"
  exit 0
fi

# Three failures in a row on one request: let Claude stop and tell the user.
[ "$(get '.stop_hook_active // false')" = true ] || rm -f "$tries"
n=$(($(cat "$tries" 2>/dev/null || echo 0) + 1))
echo "$n" >"$tries"
if [ "$n" -gt 3 ]; then
  rm -f "$tries"
  jq -n --arg c "$check" '{systemMessage: ("crew: the check still fails after 3 attempts: " + $c)}'
  exit 0
fi

{
  echo "crew: the check failed (attempt $n of 3): $check"
  echo "Fix the cause, without weakening the check. If it was already broken or needs the user, say so plainly and stop."
  echo
  tail -n 60 <<<"$out"
} >&2
exit 2
