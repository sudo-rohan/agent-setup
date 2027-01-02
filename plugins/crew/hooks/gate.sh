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

# No need to run it if "crew check" has just passed on the same code.
if [ "$(cat "$dir/checked" 2>/dev/null)" = "$(pass_key "$now" "$check")" ] || out=$(bash -c "$check" 2>&1); then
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
