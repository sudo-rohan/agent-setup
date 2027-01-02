#!/usr/bin/env bash
# Measures crew:tester: how many of the 15 planted bugs in browser/app.mjs it finds, what it reports
# that isn't one, and what that costs. Starts real sessions that use your quota: about $0.10 to $0.30
# a run with Haiku, and $1 to $3 with Opus. Not part of CI.
#
#   bash tests/browser.sh                               3 runs on the app with bugs, 1 on the one without
#   bash tests/browser.sh --arm old=<folder> --arm new=./plugins/crew
#   bash tests/browser.sh --runs 5 --clean 2 --model opus
#   bash tests/browser.sh report <rows.tsv>             the summary of an earlier run again
#
# What is found in the app without bugs is a false alarm, or a mistake in the app that nobody knew of.
# Read those. Needs Google Chrome and playwright-cli. node tests/browser/verify.mjs proves the bugs.
set -euo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=lib.sh
. "$here/../plugins/crew/hooks/lib.sh"
die() { echo "browser: $*" >&2; exit 1; }

report() { # report <rows.tsv>: setup, app, ok or ERROR, dollars, seconds, bugs found, number and text of the rest, browsers left open
  sort "$1" | awk -F'\t' -v list="$here/browser/bugs.tsv" '
    BEGIN { while ((getline line < list) > 0) if (line !~ /^#/) { split(line, part, "\t"); id[++m] = part[1]; kind[part[1]] = part[2] } }
    { if (!($1 in seen)) { order[++k] = $1; seen[$1] = 1 } }
    $3 == "ERROR" { broke[$1]++; next }
    { cost[$1] += $4; time[$1] += $5; runs[$1]++; open[$1] += $9 }
    $2 == "none" { clean[$1]++; alarms[$1] += $7; said[$1] = said[$1] "\n    " $8; next }
    { n[$1]++; c = split($6, f, " "); each[$1] = each[$1] (each[$1] ? ", " : "") c; total[$1] += c; for (i in f) hit[$1, f[i]]++; other[$1] += $7 }
    END {
      for (i = 1; i <= k; i++) { a = order[i]; r = n[a] ? n[a] : 1; d = runs[a] ? runs[a] : 1
        printf "%s: %.1f of %d bugs on average (%s). $%.2f and %d s a run", a, total[a] / r, m, each[a], cost[a] / d, time[a] / d
        if (clean[a]) printf ". Without bugs, %.1f reports", alarms[a] / clean[a]
        if (open[a]) printf ". Left %.1f browsers open", open[a] / d
        if (broke[a]) printf " (%d could not run)", broke[a]
        print "" }
      printf "\n%-12s %-11s", "bug", "kind"; for (i = 1; i <= k; i++) printf " %-8s", order[i]; print ""
      for (j = 1; j <= m; j++) { printf "%-12s %-11s", id[j], kind[id[j]]; for (i = 1; i <= k; i++) printf " %-8s", (hit[order[i], id[j]] + 0) "/" (n[order[i]] + 0); print "" }
      print "\nReported in the app without bugs, so look at each one"
      for (i = 1; i <= k; i++) print "  " order[i] ":" said[order[i]]
    }'
}
if [ "${1:-}" = report ]; then report "$2"; exit; fi

# browser.sh one <out> <setup> <plugin folder> <all or none> <number>: a single run
if [ "${1:-}" = one ]; then
  out=$2 arm=$3 plugin=$4 bugs=$5 log="$2/$3.$5.$6"
  work=$(mktemp -d "${TMPDIR:-/tmp}/crew.XXXXXX"); cd "$work"
  mkdir .playwright # makes this folder a workspace, so that only its own browsers are counted and closed
  BUGS=$bugs node "$here/browser/app.mjs" >"$log.app" 2>&1 &
  app=$!
  trap '{ playwright-cli close-all >/dev/null; kill "$app"; wait "$app"; rm -rf "$work"; } 2>/dev/null' EXIT
  for _ in $(seq 50); do [ -s "$log.app" ] && break; sleep 0.1; done
  url=$(head -n 1 "$log.app")
  brief="Test the booking of classes, which is new, at $url. It is a copy for testing on this machine. Sign in as mia, with the password yoga1234.

What a customer can touch:
- Classes: for each class the price, the seats left and the button Book
- The booking box: one seat less, one seat more, the total, the name on the booking, a note for the teacher, Confirm booking and Close
- My bookings: for each booking the seats, the name and the price, the note with Save note, Add to calendar, and a button to cancel it
- On top of each page: Classes, My bookings and Sign out"
  session=$(printf ' %q' claude -p "$brief" --agent crew:tester --plugin-dir "$plugin" ${TESTER_MODEL:+--model "$TESTER_MODEL"} \
    --setting-sources project --strict-mcp-config --no-session-persistence --allowedTools 'Bash(playwright-cli *)' Read \
    --max-budget-usd 6 --output-format json)
  (run_limited 1800 "exec$session 2>$(printf %q "$log.err")" "$log.json") || true
  open=$(playwright-cli list 2>/dev/null | grep -c 'status: open') || true
  report=$(jq -r 'select(.is_error != true) | .result // empty' <"$log.json" 2>/dev/null) || report=''
  cost=$(jq -r '.total_cost_usd // 0' <"$log.json" 2>/dev/null) || cost=0
  time=$(jq -r '(.duration_ms // 0) / 1000 | floor' <"$log.json" 2>/dev/null) || time=0
  if [ -z "$report" ]; then printf '%s\t%s\tERROR\t%s\t%s\t\t0\t\n' "$arm" "$bugs" "$cost" "$time" >>"$out/rows.tsv"; exit; fi # no report
  printf '%s\n' "$report" >"$log.report.md"
  # Another model holds the report against the list. It sees neither the setup nor the app.
  grade=$({
    echo "Below are a list of bugs that were planted in an app, and the report of somebody who tested it. Which of the planted bugs does the report describe? Only count one if the report says that this fault happened. A mention in passing, a guess, or a box in a table without a fault doesn't count, and nor does a different fault in the same place. Then list every other thing that the report calls a bug or a problem, one short sentence each."
    printf '\n<planted>\n%s\n</planted>\n\n<report>\n%s\n</report>\n' "$(grep -v '^#' "$here/browser/bugs.tsv" | cut -f1,3)" "$report"
  } | claude -p --model sonnet --tools '' --setting-sources project --strict-mcp-config --no-session-persistence --max-budget-usd 1 --output-format json \
    --json-schema '{"type":"object","properties":{"found":{"type":"array","items":{"type":"string","description":"the first word of the line of a planted bug"}},"other":{"type":"array","items":{"type":"string"}}},"required":["found","other"],"additionalProperties":false}' 2>/dev/null |
    jq -r '.structured_output | [(.found | unique | join(" ")), (.other | length), (.other | map(gsub("[\t\n]"; " ")) | join(" / "))] | @tsv' 2>/dev/null) || grade=''
  [ -n "$grade" ] || { printf '%s\t%s\tERROR\t%s\t%s\t\t0\tno grade\n' "$arm" "$bugs" "$cost" "$time" >>"$out/rows.tsv"; exit; }
  printf '%s\t%s\tok\t%s\t%s\t%s\t%s\n' "$arm" "$bugs" "$cost" "$time" "$grade" "${open:-0}" >>"$out/rows.tsv"
  exit
fi

runs=3 clean=1 jobs=4 arms=()
export TESTER_MODEL=''
while [ $# -gt 0 ]; do
  [ $# -ge 2 ] || die "usage: bash tests/browser.sh [--runs n] [--clean n] [--arm name=folder] [--model m] [--jobs n]"
  case "$1" in
    --runs) runs=$2 ;;
    --clean) clean=$2 ;;
    --jobs) jobs=$2 ;;
    --model) TESTER_MODEL=$2 ;;
    --arm) folder=$(cd "${2#*=}" 2>/dev/null && pwd) && [ -d "$folder/.claude-plugin" ] || die "${2#*=} is not a plugin folder"; arms+=("$2" "$folder") ;;
    *) die "unknown option: $1" ;;
  esac
  shift 2
done
case "$runs$clean$jobs" in *[!0-9]*) die "--runs, --clean and --jobs need a number" ;; esac
for t in claude jq node playwright-cli; do command -v "$t" >/dev/null || die "$t is not installed"; done
[ "${#arms[@]}" -gt 0 ] || arms=("crew=" "$(cd "$here/../plugins/crew" && pwd)")
out=$(mktemp -d "${TMPDIR:-/tmp}/crew-browser.XXXXXX")
echo "Running. Reports are kept in $out"
for ((n = 1; n <= runs || n <= clean; n++)); do
  for ((i = 0; i < ${#arms[@]}; i += 2)); do
    [ "$n" -gt "$runs" ] || printf '%s\0' "$out" "${arms[i]%%=*}" "${arms[i + 1]}" all "$n"
    [ "$n" -gt "$clean" ] || printf '%s\0' "$out" "${arms[i]%%=*}" "${arms[i + 1]}" none "$n"
  done
done | xargs -0 -n 5 -P "$jobs" bash "$here/browser.sh" one || true

echo
report "$out/rows.tsv"
