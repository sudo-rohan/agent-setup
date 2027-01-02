#!/usr/bin/env bash
# Tests the hooks and the crew launcher. Needs git and jq. Starts no agents:
# claude, cmux and tmux are replaced by stubs that record their arguments.
set -uo pipefail
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
hooks="$root/plugins/crew/hooks"
crew="$root/plugins/crew/bin/crew"
tmp=$(cd "$(mktemp -d)" && pwd -P)
trap 'rm -rf "$tmp"' EXIT
# shellcheck source=lib.sh
. "$hooks/lib.sh"
ptmp=$tmp basic=/usr/bin:/bin # ptmp is for PATH, where the colon in C:/ would end the entry
if on_windows; then tmp=$(cygpath -ml "$tmp") basic=$PATH; fi # C:/long/name, which is how git prints it
unset CMUX_WORKSPACE_ID TMUX CREW_GATE
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.com GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.com
fails=0 count=0

is() { # is <name> <expected> <actual>
  count=$((count + 1))
  if [ "$2" = "$3" ]; then echo "ok   $1"; else
    fails=$((fails + 1)); printf 'FAIL %s\n  expected: %s\n  actual:   %s\n' "$1" "$2" "$3"
  fi
}
has() { case "$3" in *"$2"*) is "$1" x x ;; *) is "$1" "...$2..." "$3" ;; esac; }

# A path with a space, because macOS has plenty of them.
repo="$tmp/my repo"
mkdir -p "$repo/sub" && cd "$repo" && git init -q -b main
echo one >a.txt && git add . && git commit -qm init

echo "# guard"
guard() {
  local d
  d=$(jq -n --arg c "$1" '{tool_input:{command:$c}}' | bash "$hooks/guard.sh" | jq -r '.hookSpecificOutput.permissionDecision')
  echo "${d:-pass}"
}
while IFS='|' read -r want cmd; do is "$cmd" "$want" "$(guard "$cmd")"; done <<'EOF'
deny|git commit --no-verify -m x
deny|git add . && git push --no-verify
deny|git rebase --no-verify main
deny|git commit -n -m x
deny|git commit -anm x
deny|git commit -m "a message" -n
deny|git -C "/my repo" commit -n
deny|git -c core.hooksPath=/dev/null commit -m x
deny|HUSKY=0 git commit -m x
deny|git commit -m "don't" && git push --no-verify -m "can't"
pass|git commit -m "docs: explain --no-verify"
pass|git commit -m "docs: explain commit -n"
pass|git commit -m 'say "hi" with -n'
pass|git commit -am note
pass|git commit -mn
pass|git commit -uno -m x
pass|git commit --amend --no-edit
pass|git commit -F notes.txt && head -n 5 notes.txt
pass|git log --grep commit -n 5
pass|git push -n
ask|git push origin --delete old
ask|git push origin :old
ask|git push --mirror
pass|git push origin HEAD:main
ask|git -C "/my repo" push --force
ask|git push --force origin main
ask|git push -f
ask|git -C /x push --force-with-lease
ask|git push origin +main
pass|git push -u origin feature
pass|git push origin fix-force-field
ask|git reset --hard HEAD~1
pass|git reset --soft HEAD~1
ask|git clean -fd
pass|git clean -n
ask|git checkout -- .
ask|git restore .
ask|git restore :/
ask|git checkout .
ask|git checkout HEAD .
ask|git checkout -f main
ask|git switch --discard-changes main
pass|git checkout feat/x.y
pass|git switch main
ask|git stash drop
ask|git stash clear
pass|git stash pop
pass|git stash list
ask|git branch -D old
ask|git branch --delete --force old
pass|git branch -d merged
pass|git branch --show-current
ask|git worktree remove --force ../wt
pass|git worktree remove ../wt
ask|git config --unset crew.check
ask|git config unset crew.check
ask|git config crew.check true
ask|git config crew.check "npm test"
ask|git config --remove-section crew
ask|git config core.hooksPath /dev/null
pass|git config crew.check
pass|git config --get crew.check 2>/dev/null
pass|git config --get core.hooksPath
pass|git config user.name x
pass|git checkout -b new
pass|git restore .env.example
ask|rm -rf ~
ask|rm -rf /
ask|rm -rf "$HOME"
ask|rm -r -f .
ask|cd x && rm -rf *
ask|rm --recursive /
ask|rm -rf .git
ask|rm -rf /Users/me
ask|rm -rf /home/me/
pass|rm -rf /Users/me/app/dist
pass|rm -rf .github/old
pass|rm -rf ./dist
pass|rm -rf /tmp/build
pass|rm -rf node_modules
pass|rm file.txt
pass|npm test
EOF
is "a flag on the next line counts" ask "$(guard $'git push \\\n  --force origin main')"
is "so does a command on the next line" deny "$(guard $'git add .\ngit commit -n -m x')"
is "a message of several lines can mention flags" pass "$(guard $'git commit -m "Explain hooks\n\nNever use git commit --no-verify here"')"
is "a new line ends a statement" pass "$(guard $'git commit -F - <<X\nAdd --no-verify to the docs\nX')"

echo "# pre-compact"
note=$(echo '{"trigger":"auto","custom_instructions":null}' | bash "$hooks/pre-compact.sh"); code=$?
is "succeeds, so it can't block a compaction" 0 $code
has "says to keep details from command output" "only seen in command output" "$note"
is "fits the 10,000 character limit" yes "$([ ${#note} -lt 10000 ] && echo yes || echo no)"

echo "# session start"
start_session() { jq -n --arg c "$repo" --arg s "$1" '{cwd:$c,session_id:$s,source:"startup"}' | bash "$hooks/session-start.sh"; }
has "prints the routing rules" "You are the driver" "$(start_session s0)"
is "leaves no state without a gate" no "$([ -d .git/crew ] && echo yes || echo no)"

graph_help='crew graph affected'
stub_graphify() { mkdir -p "$tmp/gbin"; cat >"$tmp/gbin/graphify"; chmod +x "$tmp/gbin/graphify"; }
stub_graphify <<'EOF'
#!/bin/sh
echo "graphify $* out=$GRAPHIFY_OUT" >>"$GLOG"
[ "$1" != update ] || sleep 0.2
EOF
export GLOG="$tmp/glog"
small=$(PATH="$ptmp/gbin:$PATH" start_session s0)
is "says nothing about the graph in a small repo" no "$(grep -q "$graph_help" <<<"$small" && echo yes || echo no)"
mkdir many && (cd many && for i in $(seq 300); do echo "$i" >"f$i"; done) && git add many && git commit -qm many
has "explains the graph in a big repo" "$graph_help" "$(PATH="$ptmp/gbin:$PATH" start_session s0)"
is "but only when graphify is installed" no "$(PATH=$basic start_session s0 | grep -q "$graph_help" && echo yes || echo no)"

echo "# graph"
g() { PATH="$ptmp/gbin:$PATH" "$crew" graph "$@" 2>&1; }
glog() { cat "$GLOG" 2>/dev/null; rm -f "$GLOG"; }
link="$tmp/crew-link"
if on_windows; then link=$crew; else ln -s "$crew" "$link"; fi
gdir="$repo/.git/crew/graph"
PATH="$ptmp/gbin:$PATH" "$link" graph hubs --top 3 >/dev/null 2>&1; code=$?
is "builds, then asks, through a symlink" "0 graphify update . --no-cluster out=$gdir
graphify god-nodes --top 3 out=$gdir" "$code $(glog)"
(cd sub && g cycles >/dev/null); is "does not rebuild when nothing changed" "graphify cycles out=$gdir" "$(glog)"
rounds=''
for r in 1 2 3 4 5 6 7 8; do # several rounds, because a broken lock only shows now and then
  echo "change $r" >>a.txt
  for _ in 1 2 3 4; do g cycles >/dev/null & done; wait
  rounds="$rounds $(grep -c update "$GLOG")/$(grep -c cycles "$GLOG")"; glog >/dev/null
done
is "agents that ask at once cause one rebuild" " 1/4 1/4 1/4 1/4 1/4 1/4 1/4 1/4" "$rounds"
is "leaves no lock behind" "" "$(ls "$gdir".lock* 2>/dev/null)"
sh -c 'exit 0' & dead=$!; wait "$dead"
echo "$dead" >"$gdir.lock"; echo "after a crash" >>a.txt; SECONDS=0
g cycles >/dev/null; is "clears the lock of an agent that crashed" "0 quick" "$? $([ $SECONDS -lt 30 ] && echo quick || echo slow)"; glog >/dev/null
has "warns that callers can be incomplete" "Search before relying" "$(g callers x)"; glog >/dev/null
g install >/dev/null; is "passes on questions only" "1 " "$? $(glog)"
is "keeps the graph out of git status" "" "$(git status --porcelain | grep -v a.txt)"
stub_graphify <<'EOF'
#!/bin/sh
[ "$1" = affected ] || exit 0
echo "Affected nodes for a.txt"
echo "- x.ts [imports_from] src/x.ts:L1"
echo "- a.txt [imports] a.txt:L9"
[ "$4" -lt 2 ] || { echo "- y() [imports] src/y.ts:L4,L7"; echo "- x.ts [imports] src/x.ts:L3"; }
EOF
is "groups affected files by distance and stops when there are no more" "1 import away: 1 files
  src/x.ts
2 imports away: 1 files
  src/y.ts
Total: 2 files" "$(g affected a.txt --depth 5 | sed 's/ import a.txt.*//')"
printf '#!/bin/sh\nexit 1\n' | stub_graphify; echo again >>a.txt
g cycles >/dev/null; is "a failed build is an error, not an empty answer" 1 $?
git checkout -q a.txt; rm -rf .git/crew

echo "# gate"
gate() { # gate <session> <stop_hook_active> [background_tasks] [cwd]
  jq -n --arg c "${4:-$repo}" --arg s "$1" --argjson a "$2" --argjson b "${3:-[]}" \
    '{cwd:$c,session_id:$s,stop_hook_active:$a,background_tasks:$b,permission_mode:"default"}' |
    bash "$hooks/gate.sh" 2>"$tmp/err"
}
echo dirty >b.txt
gate s1 false; is "does nothing when it is off" 0 $?
git config crew.check 'echo ran >>"$(git rev-parse --git-dir)/ran"; ! grep -q broken a.txt'
runs() { cat .git/ran 2>/dev/null | wc -l | tr -d ' '; }
start_session s1 >/dev/null
gate s1 false; is "ignores changes from before the session" "0 0" "$? $(runs)"
echo two >>a.txt
gate s1 false; is "runs after a change" "0 1" "$? $(runs)"
gate s1 false; is "does not repeat a pass" "0 1" "$? $(runs)"
echo new >c.txt
gate s1 false; is "sees new untracked files" "0 2" "$? $(runs)"
echo newer >c.txt
gate s1 false; is "sees edits to untracked files" "0 3" "$? $(runs)"
git add . && git commit -qm more
gate s1 false "[]" "$repo/sub"; is "works from a subfolder" "0 4" "$? $(runs)"
echo broken >>a.txt
gate s1 false '[{"type":"subagent","status":"running"}]'; is "waits for running subagents" "0 4" "$? $(runs)"
gate s1 false '[{"type":"shell","status":"running"}]'; is "a dev server does not switch it off" 2 $?
has "tells Claude what failed" "attempt 1 of 3" "$(cat "$tmp/err")"
gate s1 true; gate s1 true; is "blocks a third time" 2 $?
has "then gives up and tells the user" "still fails after 3" "$(gate s1 true)"
gate s1 false; is "starts again on the next request" 2 $?
has "counts from one again" "attempt 1 of 3" "$(cat "$tmp/err")"
CREW_GATE=off gate s1 false; is "CREW_GATE=off skips it" 0 $?
is "keeps its files out of git status" "" "$(git status --porcelain | grep crew)"
git worktree add -q "$tmp/wt" -b wt 2>/dev/null
echo broken >>"$tmp/wt/a.txt"
gate s2 false "[]" "$tmp/wt"; is "applies in worktrees too" 2 $?
git worktree remove --force "$tmp/wt"
git checkout -q a.txt

echo "# check"
rm -rf .git/crew .git/ran
chk() { "$crew" check "$@" 2>&1; }
out=$(chk); is "runs the check" "0 1" "$? $(runs)"
has "and says that it passed" "crew: passed: echo ran" "$out"
out=$(chk); is "does not repeat a pass" "0 1" "$? $(runs)"
has "and says so" "passed already" "$out"
start_session c1 >/dev/null; rm .git/crew/c1.passed
gate c1 false; is "the gate accepts that pass" "0 1" "$? $(runs)"
chk --again >/dev/null; is "--again runs it anyway" "0 2" "$? $(runs)"
rm .git/ran; chk >/dev/null; TZ=Asia/Kolkata chk >/dev/null; is "a pass in one time zone doesn't count for another" "0 1" "$? $(runs)"
rm .git/crew/c1.passed; gate c1 false; is "not for the gate either" "0 2" "$? $(runs)"
echo three >>a.txt; (cd sub && chk >/dev/null); is "runs again after a change, from any folder" "0 3" "$? $(runs)"
echo four >>a.txt; gate c1 false; chk >/dev/null; is "accepts a pass by the gate" "0 4" "$? $(runs)"
echo broken >>a.txt; out=$(chk); is "reports a failure" "1 5" "$? $(runs)"
has "with the command and exit code" "FAILED with exit code 1: echo ran" "$out"
chk >/dev/null; is "never remembers a failure" "1 6" "$? $(runs)"
git checkout -q a.txt; chk >/dev/null
git config crew.check 'echo "line one"; echo other >>"$(git rev-parse --git-dir)/ran"; exit 3'
out=$(chk); is "a pass doesn't count for a different check" "3 8" "$? $(runs)"
has "shows the output" "line one" "$out"
git config crew.check 'echo ran >>"$(git rev-parse --git-dir)/ran"; echo more >>a.txt'
has "does not trust a pass if files changed meanwhile" "will run it again" "$(chk)"
chk >/dev/null; is "and runs it again" "0 10" "$? $(runs)"
git checkout -q a.txt
has "tells a session about it" "Run it as \`crew check\`" "$(start_session c2)"
git config --unset crew.check
is "but only in a repo with a check" no "$(start_session c3 | grep -q 'crew check' && echo yes || echo no)"
out=$(chk); is "explains itself without a check" 1 $?
has "and how to set one" "git config crew.check" "$out"
chk --fast >/dev/null; is "rejects other options" 1 $?

echo "# weakened tests"
git config crew.check true
mkdir -p test && printf 'it("adds", f);\nit("moves", f);\nit("goes", f);\n' >test/a.test.js && echo x >test/b.test.js && echo y >notes.js && git add . && git commit -qm tests
start_session w >/dev/null
echo 'z.skip(1)' >>notes.js && echo 'it("more", f);' >>test/a.test.js
gate w false; is "ordinary changes to tests are fine" 0 $?
printf 'it.skip("adds", f);\nit("moves", f);\n' >test/a.test.js && git rm -q test/b.test.js
gate w false; is "stops when tests are skipped or deleted" 2 $?
has "names the deleted file" "deleted: test/b.test.js" "$(cat "$tmp/err")"
has "names the skipped test" 'test/a.test.js: it.skip("adds"' "$(cat "$tmp/err")"
rm .git/crew/w.weak; "$crew" check >/dev/null
gate w false; is "even if crew check has already passed" 2 $?
gate w true; is "but says it only once" 0 $?
git add -A && git commit -qm weaker && echo more >>notes.js
rm .git/crew/w.weak; gate w false; is "sees it after a commit too" 2 $?
start_session w2 >/dev/null; echo again >>notes.js
gate w2 false; is "does not blame a later session" 0 $?
git mv test/a.test.js test/c.test.js
gate w2 false; is "moving a test is not deleting it" 0 $?
git reset -q --hard; git config --unset crew.check

echo "# format"
mkdir -p web/node_modules/.bin web/src
printf '#!/bin/sh\necho formatted >"$2"\n' >web/node_modules/.bin/prettier && chmod +x web/node_modules/.bin/prettier
format() { jq -n --arg f "$repo/$1" '{tool_input:{file_path:$f}}' | bash "$hooks/format.sh"; }
echo raw >web/src/x.ts
format web/src/x.ts; is "leaves files alone when the project has no config" raw "$(cat web/src/x.ts)"
echo '{}' >web/.prettierrc
format web/src/x.ts; is "uses the project's prettier" formatted "$(cat web/src/x.ts)"
format web/src/gone.ts; is "copes with a missing file" 0 $?

echo "# crew"
stubs="$ptmp/stubs"; mkdir -p "$stubs"
for t in claude cmux tmux; do
  printf '#!/bin/sh\n{ printf "%s"; for a in "$@"; do printf " [%%s]" "$a"; done; echo; } >>"%s"\n' "$t" "$tmp/calls" >"$stubs/$t"
  chmod +x "$stubs/$t"
done
export PATH="$stubs:$PATH"
calls() { cat "$tmp/calls" 2>/dev/null; rm -f "$tmp/calls"; }
tricky='Fix "it"; echo $HOME `id` it'\''s & done'

"$crew" run 'My Fix!' "$tricky" >/dev/null
is "background by default, task passed whole" "claude [--bg] [--name] [my-fix] [$tricky]" "$(calls)"
"$crew" run x "do it" --model sonnet --plan >/dev/null
is "passes the options on" "claude [--bg] [--name] [x] [--model] [sonnet] [--permission-mode] [plan] [do it]" "$(calls)"

CMUX_WORKSPACE_ID=1 "$crew" run fix "$tricky" >/dev/null
out=$(calls)
has "opens a cmux workspace when inside cmux" "cmux [new-workspace] [--name] [fix] [--cwd] [$repo] [--command] [bash " "$out"
typed=${out##*"[--command] ["}
for shell in "bash --norc" "zsh -f"; do # no startup files: they could put the real claude first
  command -v "${shell%% *}" >/dev/null || continue
  $shell -c "${typed%]}" </dev/null
  is "the typed command starts claude correctly in $shell" "claude [--worktree] [fix] [$tricky]" "$(calls)"
done
TMUX=1 "$crew" run fix "do it" >/dev/null
has "opens a tmux window when inside tmux" "tmux [new-window] [-d] [-n] [fix] [-c] [$repo] [bash " "$(calls)"

printf '# plan\n\none: first: thing\r\ntwo:second' >"$tmp/tasks"
"$crew" fan "$tmp/tasks" >/dev/null
is "fan starts one agent per line" "claude [--bg] [--name] [one] [first: thing]
claude [--bg] [--name] [two] [second]" "$(calls)"
"$crew" fan "$tmp/tasks" --dry-run >/dev/null; is "a dry run starts nothing" "" "$(calls)"
"$crew" fan "$tmp/tasks" --max 1 >/dev/null 2>&1; is "fan stops at the limit" "1 " "$? $(calls)"
echo 'no separator' >"$tmp/bad"
"$crew" fan "$tmp/bad" >/dev/null 2>&1; is "fan rejects a bad file" "1 " "$? $(calls)"
(cd "$tmp" && "$crew" run x y >/dev/null 2>&1); is "refuses to run outside a repo" 1 $?
CMUX_WORKSPACE_ID=1 "$crew" team --continue; is "team uses cmux's version inside cmux" "cmux [claude-teams] [--continue]" "$(calls)"

echo "# install"
ibin="$ptmp/ibin"; icfg="$tmp/icfg"; mkdir -p "$ibin" "$icfg"
cat >"$ibin/claude" <<'EOF'
#!/bin/sh
echo "$*" >>"$ILOG"
case "$*" in
  --version) echo "$(cat "$IVER") (Claude Code)" ;;
  update) [ -n "$ISTUCK" ] || echo 2.1.400 >"$IVER" ;;
  "plugin list --json") if [ -f "$IPONY" ]; then echo '[{"id":"ponytail@ponytail","scope":"user"}]'; else echo '[]'; fi ;;
  "plugin list") echo "crew@agent-setup ponytail@ponytail" ;;
  "plugin marketplace list --json") echo '[]' ;;
  "plugin install ponytail@ponytail"*) [ -z "$IFAIL" ] || exit 1; touch "$IPONY" ;;
  "plugin uninstall ponytail"*) rm -f "$IPONY" ;;
esac
EOF
printf '#!/bin/sh\n' >"$ibin/node"; chmod +x "$ibin/claude" "$ibin/node"
export ILOG="$tmp/ilog" IVER="$tmp/iver" IPONY="$tmp/ipony" ISTUCK='' IFAIL=''
inst() { rm -f "$ILOG"; CLAUDE_CONFIG_DIR="$icfg" CREW_BIN_DIR="$tmp/iout" PATH="$ibin:$PATH" "$root/install.sh" "$@" </dev/null 2>&1; }
conf() { jq -c "$1" "$icfg/settings.json"; }
echo 2.1.400 >"$IVER"; echo '{"theme":"dark","env":{"A":"1"}}' >"$icfg/settings.json"
inst >/dev/null; is "leaves a new enough Claude Code alone" 0 "$(grep -c '^update$' "$ILOG")"
is "installs Ponytail" 1 "$(grep -c '^plugin install ponytail@ponytail' "$ILOG")"
is "keeps the other settings" '["dark","1"]' "$(conf '[.theme,.env.A]')"
pattern=$(jq -r .env.PONYTAIL_SUBAGENT_MATCHER "$icfg/settings.json")
if real_node=$(PATH=${PATH#"$ibin":} command -v node); then
  is "limits Ponytail to the right agents" "true true true false false false" "$(MSYS2_ARG_CONV_EXCL='*' "$real_node" -e \
    'const r=new RegExp(process.argv[1],"i");console.log(["implementer","architect","reviewer","scout","runner","tester"].map(a=>r.test("crew:"+a)).join(" "))' "$pattern")"
fi
jq '.env.PONYTAIL_SUBAGENT_MATCHER="mine"' "$icfg/settings.json" >"$tmp/s" && cp "$tmp/s" "$icfg/settings.json"
inst >/dev/null; is "updates Ponytail when it is there" 1 "$(grep -c '^plugin update ponytail' "$ILOG")"
is "respects a pattern you chose" '"mine"' "$(conf .env.PONYTAIL_SUBAGENT_MATCHER)"
echo 2.1.348 >"$IVER"
inst >/dev/null; is "updates a Claude Code that is too old for 5.6" 1 "$(grep -c '^update$' "$ILOG")"
echo 2.1.348 >"$IVER"
ISTUCK=1; has "says so when the update did not work" "still older than" "$(inst)"; ISTUCK=''; echo 2.1.400 >"$IVER"
rm -f "$IPONY"; IFAIL=1; out=$(inst); is "carries on when Ponytail can't be installed" 0 $?; IFAIL=''
has "and says so" "could not be installed" "$out"
echo '{broken' >"$icfg/settings.json"
inst >/dev/null; is "never overwrites settings it can't read" '{broken' "$(cat "$icfg/settings.json")"
echo '{"theme":"dark"}' >"$icfg/settings.json"; inst >/dev/null; inst --uninstall >/dev/null
is "uninstall takes its setting back out" '{"theme":"dark"}' "$(conf .)"
is "and keeps Ponytail unless you agree" yes "$([ -f "$IPONY" ] && echo yes || echo no)"

echo
if [ "$fails" -eq 0 ]; then echo "$count passed"; else echo "$fails of $count failed"; exit 1; fi
