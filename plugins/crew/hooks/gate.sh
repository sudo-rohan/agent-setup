#!/usr/bin/env bash
# When Claude is about to stop, runs the repo's own check if files have changed
# since it last passed. A failure sends Claude back to work with the output.
#
#   Turn on:   git config crew.check "npm test"
#   Turn off:  git config --unset crew.check     (or set CREW_GATE=off)
#   Allow it less time:  git config crew.timeout 120     (in seconds, at most 570)
#   Files that can't break it:  git config --add crew.ignore "*.md"
#
# The command lives in .git/config, which a clone never carries, so opening
# someone else's repo cannot make this run anything.
input=$(cat) # read first: leaving early would break the sender's pipe
[ "${CREW_GATE:-}" = off ] && exit 0
# Without jq, none of these hooks work. Say it here, because this is where the user sees it: Claude
# was asked to pass it on and didn't, and a message from SessionStart didn't show up.
command -v jq >/dev/null || {
  echo '{"systemMessage":"crew: jq is not installed, so the quality gate, the guard on risky commands and the formatter are all off. Install jq to turn them on."}'
  exit 0
}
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
passed="$dir/$id.passed" tries="$dir/$id.tries" told="$dir/$id.told"
tell() { jq -n --arg m "crew: $1: $check" '{systemMessage: $m}'; } # the user, not Claude

now=$(fingerprint)
[ "$(cat "$passed" 2>/dev/null)" = "$now" ] && exit 0
key=$(result_key "$now" "$check")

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
code=1 flaky=''
if has_passed "$key"; then code=0; log_check gate reused 0 "$key"
elif [ "$(cat "$told" 2>/dev/null)" = "$key" ]; then
  # The user knows that this code fails. Another round on the same code would only hold them up.
  tell "nothing has changed since the check failed, so it was not run again"
  exit 0
else
  SECONDS=0
  run_limited "$limit" "$check" "$out"; code=$?
  result=fail
  case "$code" in 0) result=pass; ! had_result fail "$key" || flaky=1 ;; 124) result="timeout" ;; esac
  log_check gate "$result" "$SECONDS" "$key"
fi
if [ "$code" = 0 ]; then
  # A green check proves nothing if tests were switched off to get it. Say so once.
  base=$(cat "$dir/$id.base" 2>/dev/null || git rev-parse -q --verify HEAD)
  weak=$([ -z "$base" ] || weakened_tests "$base")
  if [ -n "$weak" ] && [ "$weak" != "$(cat "$dir/$id.weak" 2>/dev/null)" ]; then
    printf '%s\n' "$weak" >"$dir/$id.weak"
    {
      echo "crew: the check passes, but it now checks less than when this session started:"
      head -n 20 <<<"$weak"
      echo "If that was to get past a failure, undo it and fix the code. If it is right, tell the user what changed and why."
    } >&2
    exit 2
  fi
  after=$(fingerprint)
  echo "$after" >"$passed"
  [ "$after" != "$now" ] || remember_pass "$key"
  rm -f "$tries" "$told"
  [ -z "$flaky" ] || tell "the check passed, but it has failed on this exact code before. So it is flaky, or something outside the code changed"
  exit 0
fi

# Let Claude stop and tell the user after three failures on one request, or after two on the same
# code: then Claude has changed nothing, or has gone back to something that didn't work.
[ "$(get '.stop_hook_active // false')" = true ] || rm -f "$tries"
why=''
if [ "$code" = 124 ]; then
  [ ! -s "$tries" ] || why="the check did not finish within $limit seconds, so this code has not been checked" # a third wait is too long
elif grep -qxF -e "$key" "$tries" 2>/dev/null; then why="the check still fails, and Claude has no new fix for it"
fi
echo "$key" >>"$tries" # one line for each attempt
n=$(grep -c . "$tries")
[ -n "$why" ] || [ "$n" -le 3 ] || why="the check still fails after 3 attempts"
if [ -n "$why" ]; then
  rm -f "$tries"
  echo "$key" >"$told"
  tell "$why"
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
