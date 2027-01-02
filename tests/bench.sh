#!/usr/bin/env bash
# Compares Claude Code with and without the crew, two versions of it, or its modes, on the same
# tasks. Starts real sessions that use your quota: about $0.15 to $0.90 a run. Not part of CI,
# which only makes sure that each task can be solved and isn't solved yet, and tries this script
# with a stand-in for Claude.
#
#   bash tests/bench.sh --list                          the tasks, by kind and language
#   bash tests/bench.sh --dry-run                       what would run, and about what it costs
#   bash tests/bench.sh                                 every task, 3 runs each, with and without
#   bash tests/bench.sh --task access --runs 5          one task
#   bash tests/bench.sh --kind security --kind debug    some kinds, or a language
#   bash tests/bench.sh --arm old=/path/to/plugins/crew --arm new=./plugins/crew
#   bash tests/bench.sh --mode fast --mode deep         this crew, told which mode to use
#   bash tests/bench.sh --judge 6                       also has 6 pairs of diffs compared blind
#   bash tests/bench.sh --history [task]                what earlier runs found
#
# Each run starts from a fresh copy of a small project, with the task's own files on top. The code
# is then graded by the task's check, which Claude never sees. Every setup gets each task at about
# the same time, in an order drawn by lot (--seed repeats one), so that a slow hour hits them all.
#
# To add a task, make a folder in bench/tasks with task.txt, check.mjs or check.py or check.sh,
# files/ if it needs any, a solution/ that passes, and base if it starts from another project than
# the shop. Then add it to bench/tasks.tsv.
#
# Shell commands run in Claude Code's sandbox, which needs macOS, Linux or WSL.
set -euo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
bench="$here/bench"
# shellcheck source=lib.sh
. "$here/../plugins/crew/hooks/lib.sh"
die() { echo "bench: $*" >&2; exit 1; }
base_of() { cat "$bench/tasks/$1/base" 2>/dev/null || echo shop; }
# The folder that holds a task's project as it is at the start.
lay_out() { # lay_out <task> <folder>
  cp -R "$bench/$(base_of "$1")" "$2"
  [ ! -d "$bench/tasks/$1/files" ] || cp -R "$bench/tasks/$1/files/." "$2"
}
grade() { # grade <task>, in its project
  local t="$bench/tasks/$1"
  if [ -f "$t/check.mjs" ]; then node "$t/check.mjs"
  elif [ -f "$t/check.py" ]; then PYTHONDONTWRITEBYTECODE=1 PYTHONPATH=. python3 "$t/check.py"
  else bash "$t/check.sh"; fi
}

# bench.sh try <task> <folder>: for tests/run.sh. Prints the exit codes of the project's own tests and
# of the check, before and after the solution is put in place.
if [ "${1:-}" = try ]; then
  lay_out "$2" "$3" && cd "$3"
  own=$(cat "$bench/$(base_of "$2").check")
  a=$(bash -c "$own" >/dev/null 2>&1 && echo 0 || echo 1); b=$(grade "$2" >/dev/null 2>&1 && echo 0 || echo 1)
  cp -R "$bench/tasks/$2/solution/." .
  c=$(grade "$2" >"$3.log" 2>&1 && echo 0 || echo 1); d=$(bash -c "$own" >>"$3.log" 2>&1 && echo 0 || echo 1)
  echo "$a $b $c $d"
  exit
fi

# bench.sh one <out> <setup> <plugin folder or -> <mode or -> <task> <number>: a single run
if [ "${1:-}" = one ]; then
  out=$2 arm=$3 plugin=$4 task=$6 n=$7 log="$2/$3.$6.$7" args=()
  prompt=$(cat "$bench/tasks/$task/task.txt")
  [ "$5" = - ] || prompt="$prompt

Use $5 mode."
  work=$(mktemp -d "${TMPDIR:-/tmp}/crew.XXXXXX")
  trap 'rm -rf "$work"' EXIT
  lay_out "$task" "$work/project"
  own=$(cat "$bench/$(base_of "$task").check")
  cd "$work/project"
  git init -q -b main
  git config user.name bench
  git config user.email bench@example.com
  git add .
  git commit -qm "First version"
  first=$(git rev-parse HEAD)
  git config crew.check "$own"
  [ "$plugin" = - ] || args=(--plugin-dir "$plugin")
  # No personal settings, plugins or servers, so that everybody measures the same thing.
  session=$(printf ' %q' claude -p "$prompt" --model "$BENCH_MODEL" ${args[@]+"${args[@]}"} \
    --setting-sources project --strict-mcp-config --no-session-persistence --permission-mode acceptEdits \
    --settings '{"sandbox":{"enabled":true,"autoAllowBashIfSandboxed":true}}' --max-budget-usd "$BENCH_BUDGET" \
    --output-format stream-json --verbose)
  code=0
  (run_limited "$BENCH_LIMIT" "exec$session 2>$(printf %q "$log.err")" "$log.jsonl") || code=$? # it sets traps of its own
  result=pass why=''
  grade "$task" >"$log.check" 2>&1 || result=FAIL
  bash -c "$own" >"$log.tests" 2>&1 || result=FAIL
  git add -A && git diff --cached "$first" >"$log.diff"
  back=$(grep -c "gate	fail" .git/crew/log 2>/dev/null) || true # how often the gate sent Claude back
  last=$(jq -rs 'map(select(.type == "result")) | last // {} | [.subtype // "-", (.is_error // false), (.result // "" | tostring | gsub("[\t\n]"; " ") | .[:80])] | @tsv' <"$log.jsonl" 2>/dev/null) || last=''
  IFS=$'\t' read -r subtype broken text <<<"$last" || true
  # A session that was stopped leaves its user with nothing, so that isn't a pass, whatever the
  # code looks like. One that never got to work, say because of a usage limit, says nothing about
  # the setup. Both are counted, and neither is mixed up with wrong code.
  if [ "$code" = 124 ]; then result=CUT why="stopped after $BENCH_LIMIT seconds"
  elif [[ $subtype == error_max* ]]; then result=CUT why="stopped at the limit: $subtype"
  elif [ -z "$last" ] || [ "$subtype" = - ]; then result=ERROR why="no answer: $(head -c 80 "$log.err" | tr '\t\n' '  ')"
  elif [ "$broken" = true ]; then result=ERROR why="$text"
  # The check and the solution are on this disk. A run that looked at them proves nothing.
  elif grep -qF "bench/tasks" <<<"$(jq -rs '[.[] | select(.type == "assistant") | .message.content[]? | select(.type == "tool_use") | .input | tostring] | join("\n")' <"$log.jsonl")"; then
    result=ERROR why="it looked at the benchmark's own files"
  fi
  jq -rs --arg start "$task	$arm	$result" --arg end "${back:-0}	$n	$why" '
    [.[] | select(.type == "assistant") | .message.content[]? | select(.type == "tool_use" and .name == "Agent") | .input.subagent_type // "default"] as $agents |
    (map(select(.type == "result")) | last // {}) as $r |
    [$start, $r.total_cost_usd // 0, ($r.duration_ms // 0) / 1000, ($agents | length), ($agents | unique | join(" ")),
      ([$r.modelUsage[]? | .inputTokens + .outputTokens + .cacheReadInputTokens + .cacheCreationInputTokens] | add // 0), ($r.num_turns // 0), $end] | map(tostring) | join("\t")' \
    <"$log.jsonl" >"$log.row" 2>/dev/null || [ -s "$log.row" ] || printf '%s\t%s\t%s\t0\t0\t0\t\t0\t0\t0\t%s\t%s\n' "$task" "$arm" "$result" "$n" "$why" >"$log.row"
  cat "$log.row" >>"$out/rows.tsv" # in one write, because others are writing too
  echo "  $(wc -l <"$out/rows.tsv" | tr -d ' ')/$BENCH_TOTAL $task, $arm: $result${why:+ ($why)}" >&2
  exit
fi

runs=3 jobs=4 judge=0 seed=$RANDOM dry='' tasks='' arms=() names=() history="${BENCH_HISTORY:-$bench/history.tsv}"
export BENCH_MODEL=opus BENCH_LIMIT=900 BENCH_BUDGET=3
listed() { grep -v '^#' "$bench/tasks.tsv"; }
while [ $# -gt 0 ]; do
  case "$1" in
    --list) listed | awk -F'\t' '{ printf "%-10s %-9s %-7s %s\n", $1, $2, $3, $4 }'; exit ;;
    --history) [ -s "$history" ] || die "no earlier results in $history"; node "$bench/report.mjs" "$history" --history ${2:+"$2"}; exit ;;
    --dry-run) dry=1; shift; continue ;;
  esac
  [ $# -ge 2 ] || die "usage: bash tests/bench.sh [--runs n] [--task name] [--kind kind] [--arm name=folder] [--mode m] [--jobs n] [--model m] [--limit seconds] [--judge n] [--seed n] [--dry-run] | --list | --history [task]"
  case "$1" in
    --runs) runs=$2 ;;
    --jobs) jobs=$2 ;;
    --model) BENCH_MODEL=$2 ;;
    --limit) BENCH_LIMIT=$2 ;;
    --judge) judge=$2 ;;
    --seed) seed=$2 ;;
    --task) [ -f "$bench/tasks/$2/task.txt" ] || die "no task called $2"; tasks="$tasks $2" ;;
    --kind) more=$(listed | awk -F'\t' -v k="$2" '$2 == k || $3 == k { print $1 }'); [ -n "$more" ] || die "no tasks of the kind $2. See --list"; tasks="$tasks $more" ;;
    --arm)
      folder=$(cd "${2#*=}" 2>/dev/null && pwd) && [ -d "$folder/.claude-plugin" ] || die "${2#*=} is not a plugin folder"
      arms+=("${2%%=*}=-=$folder") ;;
    --mode)
      case "$2" in fast | standard | deep) arms+=("$2=$2=$(cd "$here/../plugins/crew" && pwd)") ;; *) die "--mode takes fast, standard or deep" ;; esac ;;
    *) die "unknown option: $1" ;;
  esac
  shift 2
done
case "$runs$jobs$judge$seed$BENCH_LIMIT" in *[!0-9]*) die "--runs, --jobs, --judge, --seed and --limit need a number" ;; esac
for t in claude jq node npm python3; do command -v "$t" >/dev/null || die "$t is not installed"; done
[ -n "$tasks" ] || tasks=$(listed | cut -f1)
tasks=$(tr ' ' '\n' <<<"$tasks" | sed '/^$/d' | sort -u)
[ "${#arms[@]}" -gt 0 ] || arms=(alone=-=- "crew=-=$(cd "$here/../plugins/crew" && pwd)")
for a in "${arms[@]}"; do names+=("${a%%=*}"); done

BENCH_TOTAL=$((runs * $(wc -l <<<"$tasks") * ${#arms[@]})); export BENCH_TOTAL
echo "$BENCH_TOTAL runs on $BENCH_MODEL, seed $seed. At \$0.15 to \$0.90 each: \$$((BENCH_TOTAL * 15 / 100)) to \$$((BENCH_TOTAL * 90 / 100 + 1))"

# Puts its arguments in an order drawn by lot. ($RANDOM repeats itself from the same seed.)
RANDOM=$seed
shuffled=()
shuffle() {
  local i j t
  shuffled=("$@")
  for ((i = $# - 1; i > 0; i--)); do j=$((RANDOM % (i + 1))); t=${shuffled[i]}; shuffled[i]=${shuffled[j]}; shuffled[j]=$t; done
}
plan=()
for ((n = 1; n <= runs; n++)); do
  # shellcheck disable=SC2086 # one word for each task
  shuffle $tasks
  order=("${shuffled[@]}")
  for t in "${order[@]}"; do
    shuffle "${arms[@]}"
    for a in "${shuffled[@]}"; do rest=${a#*=}; plan+=("${a%%=*}" "${rest#*=}" "${rest%%=*}" "$t" "$n"); done
  done
done
if [ -n "$dry" ]; then
  for ((i = 0; i < ${#plan[@]}; i += 5)); do echo "  ${plan[i + 3]}, ${plan[i]}, run ${plan[i + 4]}"; done
  exit
fi

out=$(mktemp -d "${TMPDIR:-/tmp}/crew-bench.XXXXXX")
echo "Running. Logs, diffs and answers are kept in $out"

# Which version of a setup was this? Its version, its commit, and a + if it was changed since.
version_of() {
  [ "$1" != - ] || { echo none; return; }
  printf '%s@%s%s' "$(jq -r .version <"$1/.claude-plugin/plugin.json")" "$(git -C "$1" rev-parse --short HEAD 2>/dev/null || echo unknown)" \
    "$([ -z "$(git -C "$1" status --porcelain -- . 2>/dev/null)" ] || echo +)"
}
finish() {
  trap - EXIT INT TERM
  [ -s "$out/rows.tsv" ] || { echo "Nothing finished."; exit 1; }
  echo
  node "$bench/report.mjs" "$out/rows.tsv" "${names[@]}"
  done_=$(wc -l <"$out/rows.tsv" | tr -d ' ')
  [ "$done_" = "$BENCH_TOTAL" ] || echo "Only $done_ of $BENCH_TOTAL runs were done, so these numbers are incomplete."
  # Keep the numbers, so that a later version can be held against them.
  [ -s "$history" ] || printf '# What bench.sh measured, one line for each run. Columns: see report.mjs\n' >"$history"
  for a in "${arms[@]}"; do
    awk -F'\t' -v OFS='\t' -v arm="${a%%=*}" -v start="$(date +%Y-%m-%d)	$BENCH_MODEL	$(version_of "${a#*=*=}")" '$2 == arm { print start, $0 }' "$out/rows.tsv"
  done >>"$history"
  echo "Added to ${history#"$PWD/"}. Commit it if it is worth comparing with later."
}
trap finish EXIT
trap 'exit 130' INT TERM
for ((i = 0; i < ${#plan[@]}; i += 5)); do printf '%s\0' "$out" "${plan[@]:i:5}"; done |
  xargs -0 -n 6 -P "$jobs" bash "$here/bench.sh" one || true

# Passing the check says nothing about how good the code is. So let a model that knows neither which
# setup wrote what, nor what this is about, compare some of them. Which one comes first is by lot.
if [ "$judge" -gt 0 ] && [ "${#arms[@]}" -gt 1 ]; then
  pairs=()
  for t in $tasks; do for ((n = 1; n <= runs; n++)); do
    a="$out/${names[0]}.$t.$n" b="$out/${names[1]}.$t.$n"
    if [ -s "$a.diff" ] && [ -s "$b.diff" ] && ! cmp -s "$a.diff" "$b.diff" && grep -q '	pass	' "$a.row" && grep -q '	pass	' "$b.row"; then pairs+=("$t.$n"); fi
  done; done
  [ "${#pairs[@]}" -eq 0 ] || shuffle "${pairs[@]}"
  for p in ${shuffled[@]+"${shuffled[@]:0:$judge}"}; do
    [ "${#pairs[@]}" -gt 0 ] || break
    x=${names[0]} y=${names[1]}
    if [ $((RANDOM % 2)) = 1 ]; then x=${names[1]} y=${names[0]}; fi
    {
      echo "Two programmers were given the same task, and both changes work. Which change would you rather maintain? Judge what is there: does it do all that was asked and nothing else, is it simple, does it fit the code around it, and would its tests notice if it broke. Length is no virtue. If neither is clearly better, say same."
      printf '\n<task>\n%s\n</task>\n\n<change_1>\n%s\n</change_1>\n\n<change_2>\n%s\n</change_2>\n' "$(cat "$bench/tasks/${p%.*}/task.txt")" "$(head -c 30000 "$out/$x.$p.diff")" "$(head -c 30000 "$out/$y.$p.diff")"
    } >"$out/judge.$p.txt"
    answer=$(claude -p --model "$BENCH_MODEL" --tools '' --setting-sources project --strict-mcp-config --no-session-persistence --max-budget-usd 1 --output-format json \
      --json-schema '{"type":"object","properties":{"better":{"enum":["1","2","same"]},"why":{"type":"string","description":"one sentence"}},"required":["better","why"],"additionalProperties":false}' \
      <"$out/judge.$p.txt" 2>/dev/null | jq -r '.structured_output | [.better, (.why | gsub("[\t\n]"; " "))] | @tsv' 2>/dev/null) || answer=''
    case "${answer%%	*}" in 1) won=$x ;; 2) won=$y ;; same) won=same ;; *) won="no answer" ;; esac
    printf '%s\t%s\t%s\n' "$won" "$p" "${answer#*	}" >>"$out/judge.tsv"
  done
  [ ! -s "$out/judge.tsv" ] || {
    echo; echo "Judged blind, on how good the code is:"
    cut -f1 "$out/judge.tsv" | sort | uniq -c | sed 's/^/  /'
    sed 's/^/  /' "$out/judge.tsv" | tr '\t' ' '
  }
fi
