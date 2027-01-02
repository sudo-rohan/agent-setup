#!/usr/bin/env bash
# Compares Claude Code with and without the crew, or two versions of it, on the same small
# tasks. Starts real sessions that use your quota: about $0.15 to $0.50 a run. Not part of CI.
#
#   bash tests/bench.sh                                 every task, 3 runs each, with and without
#   bash tests/bench.sh --task access --runs 5          one task
#   bash tests/bench.sh --arm old=/path/to/plugins/crew --arm new=./plugins/crew
#
# Each run starts from a fresh copy of bench/shop. The code is then graded by the task's
# check.mjs, which Claude never sees. Shell commands run in Claude Code's sandbox, which
# needs macOS, Linux or WSL.
set -euo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
die() { echo "bench: $*" >&2; exit 1; }

# bench.sh one <out> <arm> <plugin folder or -> <task> <number>: a single run
if [ "${1:-}" = one ]; then
  out=$2 arm=$3 plugin=$4 task=$5 log="$2/$3.$5.$6" args=()
  work=$(mktemp -d)
  trap 'rm -rf "$work"' EXIT
  cp -R "$here/bench/shop" "$work/shop"
  cd "$work/shop"
  git init -q -b main
  git config user.name bench
  git config user.email bench@example.com
  git add .
  git commit -qm "First version"
  git config crew.check "npm test"
  [ "$plugin" = - ] || args=(--plugin-dir "$plugin")
  # No personal settings, plugins or servers, so that everybody measures the same thing.
  claude -p "$(cat "$here/bench/tasks/$task/task.txt")" --model "$BENCH_MODEL" ${args[@]+"${args[@]}"} \
    --setting-sources project --strict-mcp-config --no-session-persistence --permission-mode acceptEdits \
    --settings '{"sandbox":{"enabled":true,"autoAllowBashIfSandboxed":true}}' --max-budget-usd 3 \
    --output-format stream-json --verbose </dev/null >"$log.jsonl" 2>"$log.err" || true
  result=pass
  node "$here/bench/tasks/$task/check.mjs" >"$log.check" 2>&1 || result=FAIL
  npm test >"$log.tests" 2>&1 || result=FAIL
  git add -A && git diff --cached >"$log.diff"
  jq -rs --arg arm "$arm" --arg task "$task" --arg result "$result" '
    [.[] | select(.type == "assistant") | .message.content[]? | select(.type == "tool_use" and .name == "Agent") | .input.subagent_type // "default"] as $agents |
    (map(select(.type == "result")) | last) as $r |
    if $r == null or $r.total_cost_usd == null then error("no result") else
    [$task, $arm, $result, $r.total_cost_usd, $r.duration_ms / 1000, ($agents | length), ($agents | unique | join(" "))] | @tsv end' \
    "$log.jsonl" >>"$out/rows.tsv" 2>/dev/null || printf '%s\t%s\tERROR\t0\t0\t0\t\n' "$task" "$arm" >>"$out/rows.tsv"
  exit
fi

runs=3 jobs=4 tasks='' arms=()
export BENCH_MODEL=opus
while [ $# -gt 0 ]; do
  [ $# -ge 2 ] || die "usage: bash tests/bench.sh [--runs n] [--task name] [--arm name=folder] [--jobs n] [--model m]"
  case "$1" in
    --runs) runs=$2 ;;
    --jobs) jobs=$2 ;;
    --model) BENCH_MODEL=$2 ;;
    --task) [ -f "$here/bench/tasks/$2/task.txt" ] || die "no task called $2"; tasks="$tasks $2" ;;
    --arm)
      folder=$(cd "${2#*=}" 2>/dev/null && pwd) && [ -d "$folder/.claude-plugin" ] || die "${2#*=} is not a plugin folder"
      arms+=("${2%%=*}=$folder") ;;
    *) die "unknown option: $1" ;;
  esac
  shift 2
done
case "$runs$jobs" in *[!0-9]*) die "--runs and --jobs need a number" ;; esac
for t in claude jq node npm; do command -v "$t" >/dev/null || die "$t is not installed"; done
[ -n "$tasks" ] || tasks=$(ls "$here/bench/tasks")
[ "${#arms[@]}" -gt 0 ] || arms=(alone=- "crew=$here/../plugins/crew")

out=$(mktemp -d "${TMPDIR:-/tmp}/crew-bench.XXXXXX")
echo "Running. Logs, diffs and answers are kept in $out"
for ((n = 1; n <= runs; n++)); do
  for t in $tasks; do
    for a in "${arms[@]}"; do printf '%s\0' "$out" "${a%%=*}" "${a#*=}" "$t" "$n"; done
  done
done | xargs -0 -n 5 -P "$jobs" bash "$here/bench.sh" one

# A run that could not be finished is an error, not a failed task, and is left out of the averages.
sort "$out/rows.tsv" | awk -F'\t' '
  { k = $1 "\t" $2; if (!(k in n)) { order[++m] = k; n[k] = 0 } }
  $3 == "ERROR" { errors[k]++; next }
  { n[k]++; ok[k] += $3 == "pass"; cost[k] += $4; time[k] += $5; agents[k] += $6; split($7, a, " "); for (i in a) if (index(names[k], a[i]) == 0) names[k] = names[k] " " a[i] }
  END {
    printf "%-9s %-8s %-7s %-8s %-7s %s\n", "task", "setup", "passed", "cost", "time", "agents per run"
    for (i = 1; i <= m; i++) { k = order[i]; split(k, p, "\t"); d = n[k] ? n[k] : 1
      printf "%-9s %-8s %-7s $%-7.2f %-7s %.1f%s%s\n", p[1], p[2], ok[k] + 0 "/" n[k], cost[k] / d, int(time[k] / d + 0.5) "s", agents[k] / d, names[k], errors[k] ? "  (" errors[k] " could not run)" : "" }
  }'
