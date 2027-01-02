#!/usr/bin/env bash
# When Claude is about to stop, runs the repo's own check if files have changed
# since it last passed. A failure sends Claude back to work with the output.
#
#   Turn on:   git config crew.check "npm test"
#   Turn off:  git config --unset crew.check     (or set CREW_GATE=off)
#   Allow it less time:  git config crew.timeout 120     (in seconds, at most 570)
#
# The command lives in .git/config, which a clone never carries, so opening
# someone else's repo cannot make this run anything.
input=$(cat) # read first: leaving early would break the sender's pipe
[ "${CREW_GATE:-}" = off ] && exit 0
command -v jq >/dev/null || exit 0
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=lib.sh
. "$here/lib.sh"
get() { jq -r "$1" <<<"$input"; }

[ "$(get '.permission_mode // ""')" = plan ] && exit 0
cd "$(get '.cwd // "."')" 2>/dev/null || exit 0
top=$(git rev-parse --show-toplevel 2>/dev/null) && cd "$top" || exit 0
check=$(git config --get crew.check)
[ -n "$check" ] || exit 0

# Subagents still working means the code is half-written. Check when they finish.
[ "$(get '[.background_tasks[]? | select((.type // "") | test("agent|teammate|workflow"))] | length')" -gt 0 ] 2>/dev/null && exit 0

dir=$(state_dir)
mkdir -p "$dir"
id=$(get '.session_id')
passed="$dir/$id.passed" tries="$dir/$id.tries"

now=$(fingerprint)
[ "$(cat "$passed" 2>/dev/null)" = "$now" ] && exit 0

# Claude Code cancels a hook after the 600 seconds in hooks.json and then lets Claude stop, as if
# all were well. So stop the check before that, and say so.
limit=$(git config --get crew.timeout)
case "$limit" in '' | *[!0-9]*) limit=570 ;; esac
limit=$((10#$limit)) # or 090 would be read as octal
[ "$limit" -le 570 ] || limit=570
out="$dir/$id.out"
: >"$out"

# No need to run it if "crew check" has just passed on the same code. Starts as failed, so that an
# error in this script can't look like a pass.
code=1
if [ "$(cat "$dir/checked" 2>/dev/null)" = "$(pass_key "$now" "$check")" ]; then code=0
else run_limited "$limit" "$check" "$out"; code=$?; fi
if [ "$code" = 0 ]; then
  # A green check proves nothing if tests were switched off to get it. Say so once.
  base=$(cat "$dir/$id.base" 2>/dev/null || git rev-parse -q --verify HEAD)
  weak=$([ -z "$base" ] || weakened_tests "$base")
  if [ -n "$weak" ] && [ "$weak" != "$(cat "$dir/$id.weak" 2>/dev/null)" ]; then
    printf '%s\n' "$weak" >"$dir/$id.weak"
    {
      echo "crew: the check passes, but tests were deleted or switched off in this session:"
      head -n 20 <<<"$weak"
      echo "If that was to get past a failure, put them back and fix the code. If it is right, tell the user which tests and why."
    } >&2
    exit 2
  fi
  after=$(fingerprint)
  echo "$after" >"$passed"
  [ "$after" != "$now" ] || remember_pass "$(pass_key "$now" "$check")"
  rm -f "$tries"
  exit 0
fi

# Three failures in a row on one request: let Claude stop and tell the user.
[ "$(get '.stop_hook_active // false')" = true ] || rm -f "$tries"
n=$(($(cat "$tries" 2>/dev/null || echo 0) + 1))
[ "$code" != 124 ] || [ "$n" = 1 ] || n=4 # waiting for it a third time would take too long
echo "$n" >"$tries"
if [ "$n" -gt 3 ]; then
  rm -f "$tries"
  why="still fails after 3 attempts"
  [ "$code" != 124 ] || why="did not finish within $limit seconds, so this code has not been checked"
  jq -n --arg c "$check" --arg w "$why" '{systemMessage: ("crew: the check " + $w + ": " + $c)}'
  exit 0
fi

{
  if [ "$code" = 124 ]; then
    echo "crew: the check did not finish within $limit seconds, so it was stopped, and this code has not been checked: $check"
    echo "Find out why: a loop that never ends, a test that waits for something, or a test runner that stays open to watch files. If the check is just slow, tell the user."
  else
    echo "crew: the check failed (attempt $n of 3): $check"
    echo "Fix the cause, without weakening the check. If it was already broken or needs the user, say so plainly and stop."
  fi
  echo
  tail -n 60 "$out"
} >&2
exit 2
