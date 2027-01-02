#!/usr/bin/env bash
# Tests what is different on Windows. Run on Windows, it uses the real Git Bash, jq and
# PowerShell. Anywhere else it pretends: the scripts are told that this is Git Bash, and jq
# and cygpath are replaced by stand-ins with the same habits. Starts no agents.
set -uo pipefail
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
tmp=$(cd "$(mktemp -d)" && pwd -P)
trap 'rm -rf "$tmp"' EXIT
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

bin="$tmp/bin"; mkdir "$bin"
export PATH="$bin:$PATH"
case "$OSTYPE" in
  msys* | cygwin*) real=1 tmp=$(cygpath -ml "$tmp") ;;
  *)
    real=''
    export OSTYPE=msys
    # Like jq.exe, this one ends its lines with CRLF unless it gets -b.
    cat >"$bin/jq" <<STUB
#!/bin/sh
[ "\$1" != -b ] || { shift; exec "$(command -v jq)" "\$@"; }
"$(command -v jq)" "\$@" | awk '{ printf "%s\r\n", \$0 }'
STUB
    cat >"$bin/cygpath" <<'STUB'
#!/bin/sh
case "$1 $2" in
  "-w /") echo 'C:\Program Files\Git\' ;;
  "-w "*) printf '%s\n' "$2" | tr / '\\' ;;
  *) printf '%s\n' "$2" ;;
esac
STUB
    # Git is a native program, so Git Bash gives it "nul" for /dev/null.
    cat >"$bin/git" <<STUB
#!/bin/bash
a=("\$@")
for i in "\${!a[@]}"; do [ "\${a[i]}" != /dev/null ] || a[i]=nul; done
exec "$(command -v git)" "\${a[@]}"
STUB
    chmod +x "$bin/jq" "$bin/cygpath" "$bin/git" ;;
esac
echo "# $([ -n "$real" ] && echo "on Windows" || echo "pretending to be Windows")"

# The plugin in a folder with a space, as in C:\Users\First Last.
plugin="$tmp/my plugin"; cp -R "$root/plugins/crew" "$plugin"
hooks="$plugin/hooks"
# shellcheck source=lib.sh
. "$hooks/lib.sh"

echo "# line endings"
is "scripts are checked out with LF" "" "$(cd "$root" && git ls-files --eol '*.sh' '*/bin/crew' | grep -v ' w/lf ')"
is "and git is told to keep them that way" "lf" "$(cd "$root" && git check-attr eol -- install.sh | sed 's/.*: //')"

echo "# hooks.json"
hook() { # hook <event> <input>: runs it as Claude Code does, as a line typed into a shell
  local cmd
  cmd=$(jq -r --arg e "$1" '.hooks[$e][0].hooks[0].command' <"$hooks/hooks.json")
  CLAUDE_PLUGIN_ROOT=$plugin sh -c "$cmd" <<<"$2"
}
has "starts a hook in a folder with a space" "You are the driver" "$(hook SessionStart '{"source":"startup"}')"
is "no hook starts bash directly, because that would be WSL's" 0 "$(jq '[.. | objects | select(has("args"))] | length' <"$hooks/hooks.json")"

echo "# guard"
guard() {
  local d
  d=$(jq -n --arg t "$1" --arg c "$2" '{tool_name:$t,tool_input:{command:$c}}' | hook PreToolUse "$(cat)" | jq -r '.hookSpecificOutput.permissionDecision')
  echo "${d:-pass}"
}
is "covers both shells" "Bash|PowerShell" "$(jq -r '.hooks.PreToolUse[0].matcher' <"$hooks/hooks.json")"
while IFS='#' read -r want tool cmd; do is "$tool: $cmd" "$want" "$(guard "$tool" "$cmd")"; done <<'EOT'
deny#PowerShell#git commit --no-verify -m x
deny#PowerShell#git.exe commit -n -m x
ask#PowerShell#git config --unset crew.check
ask#PowerShell#Remove-Item -Recurse -Force .git
ask#PowerShell#git push --force origin main
ask#PowerShell#git reset --hard; git status
ask#PowerShell#Remove-Item -Recurse -Force ~
ask#PowerShell#Remove-Item C:\ -Recurse
ask#PowerShell#remove-item -path "C:\Users\me" -recurse -force
ask#PowerShell#Remove-Item -Recurse $HOME
ask#PowerShell#Remove-Item $env:USERPROFILE -Force -Recurse
ask#PowerShell#cd x; rm -r -fo *
ask#PowerShell#ri . -rec
ask#PowerShell#Remove-Item .\* -Recurse -Force
ask#PowerShell#cmd /c rd /s /q C:\
pass#PowerShell#Remove-Item -Recurse -Force .\dist
pass#PowerShell#Remove-Item -Recurse -Force node_modules
pass#PowerShell#Remove-Item C:\Users\me\app\dist -Recurse
pass#PowerShell#Remove-Item .\notes.txt
pass#PowerShell#Get-ChildItem . -Recurse
pass#PowerShell#Get-ChildItem C:\ -Recurse; Remove-Item old.txt
pass#PowerShell#npm run build
ask#Bash#rm -rf /c
ask#Bash#rm -rf /c/
ask#Bash#rm -rf C:/
pass#Bash#rm -rf /c/work/app/dist
EOT

repo="$tmp/my repo"; mkdir -p "$repo" && cd "$repo" && git init -q -b main
echo one >a.txt && git add . 2>/dev/null && git commit -qm init
only() { # only <command>: the guard's answer when the reviewer runs it in the repo
  local d
  d=$(jq -n --arg d "$repo" --arg c "$1" '{tool_name:"Bash",agent_type:"crew:reviewer",cwd:$d,tool_input:{command:$c}}' | hook PreToolUse "$(cat)" | jq -r '.hookSpecificOutput.permissionDecision')
  echo "${d:-pass}"
}
is "an agent that only reads may throw output away" "pass pass" "$(only 'npm test >/dev/null 2>&1') $(only 'git tag 2>/dev/null')"
is "but not write a file" deny "$(only 'echo x > a.txt')"

echo "# gate"
git config crew.check 'echo ran >>"$(git rev-parse --git-dir)/ran"; ! grep -q broken a.txt'
runs() { wc -l <.git/ran 2>/dev/null | tr -d ' ' || true; }
cwd=$repo; [ -z "$real" ] || cwd=$(cygpath -w "$repo") # Claude Code sends C:\dir on Windows
event() { jq -n --arg c "$cwd" '{cwd:$c,session_id:"s1",stop_hook_active:false,background_tasks:[],permission_mode:"default"}'; }
gate() { hook Stop "$(event)" 2>"$tmp/err"; }
hook SessionStart "$(event)" >/dev/null
is "names its files without a stray carriage return" "s1.base s1.passed" "$(cd .git/crew && echo *)"
echo two >>a.txt; gate; is "runs after a change" "0 1" "$? $(runs)"
gate; is "does not repeat a pass" "0 1" "$? $(runs)"
echo broken >>a.txt; gate; is "sends a failure back" "2 2" "$? $(runs)"
has "and says why" "attempt 1 of 3" "$(cat "$tmp/err")"

echo "# format"
mkdir -p web/node_modules/.bin web/src
printf '#!/bin/sh\necho formatted >"$2"\n' >web/node_modules/.bin/prettier && chmod +x web/node_modules/.bin/prettier
echo raw >web/src/x.ts; echo '{"prettier":{}}' >web/package.json
hook PostToolUse "$(jq -n --arg f "$cwd\\web\\src\\x.ts" '{tool_input:{file_path:$f}}')"
is "finds the file and the config from a path with backslashes" formatted "$(cat web/src/x.ts)"

echo "# crew"
# jq stands in for claude.exe here: on Windows it is a native program too, so Git Bash
# rewrites what it is given.
cat >"$bin/claude" <<'STUB'
#!/bin/sh
for a in "$@"; do task=$a; done
jq -n --arg t "$task" '$t' | tr -d '\r'
echo "except: $MSYS2_ARG_CONV_EXCL"
STUB
chmod +x "$bin/claude"
if [ -n "$real" ]; then
  has "(Git Bash does rewrite a task like this)" ":/" "$("$bin/claude" '/simplify the login page' | head -1)"
fi
is "a task that starts with / arrives whole" '"/simplify the login page"
except: /simplify the login page' "$("$plugin/bin/crew" run x '/simplify the login page')"

echo "# install"
cat >"$bin/claude" <<'STUB'
#!/bin/sh
case "$*" in
  --version) echo "2.1.400 (Claude Code)" ;;
  "plugin marketplace list --json") printf '[{"name":"agent-setup","path":"%s"}]\n' "$HAVE" ;;
  *--json) echo '[]' ;;
  "plugin marketplace "*) echo "$*" >>"$ILOG" ;;
esac
STUB
out="$tmp/out dir"; export ILOG="$tmp/ilog" HAVE=''
inst() { CLAUDE_CONFIG_DIR="$tmp/cfg" CREW_BIN_DIR="$out" LOCALAPPDATA="${lad:-C:\\none}" bash "$root/install.sh" "$@" </dev/null 2>&1; }
inst >/dev/null; is "installs" 0 $?
is "writes a launcher for each shell" "crew crew.cmd" "$(cd "$out" && echo *)"
has "crew works in Git Bash" "crew run <name>" "$("$out/crew" help)"
has "crew.cmd starts Git's own bash" '\bin\bash.exe" "%~dp0crew" %*' "$(cat "$out/crew.cmd")"
here=$(cygpath -m "$root"); HAVE=$(printf '%s' "$here" | sed 's#/#\\\\#g'); rm -f "$ILOG"
inst >/dev/null; is "a second run updates, although Claude Code lists the path with backslashes" \
  "plugin marketplace update agent-setup" "$(head -1 "$ILOG")"
if [ -z "$real" ]; then
  lad='C:\Program Files' inst >/dev/null
  has "leaves the user's name out of crew.cmd" '@"%LOCALAPPDATA%\Git\bin\bash.exe"' "$(cat "$out/crew.cmd")"
fi
inst --uninstall >/dev/null; is "uninstall removes both" "" "$(ls "$out")"
echo mine >"$out/crew"; has "leaves somebody else's crew alone" "is not ours" "$(inst)"
inst --uninstall >/dev/null; is "on uninstall too" mine "$(cat "$out/crew")"

if [ -n "$real" ]; then
  echo "# PowerShell"
  rm "$out/crew"; inst >/dev/null
  cmd_file=$(cygpath -w "$out/crew.cmd")
  for ps in powershell.exe pwsh.exe; do
    command -v "$ps" >/dev/null || continue
    has "install.ps1 finds Git Bash in $ps" "Usage: ./install.sh" \
      "$("$ps" -NoProfile -ExecutionPolicy Bypass -File "$(cygpath -w "$root/install.ps1")" --help)"
    is "crew.cmd passes a task on from $ps" "bg x Fix a & b, then 100% of c" \
      "$("$ps" -NoProfile -Command "& '$cmd_file' run x 'Fix a & b, then 100% of c' --dry-run" | tr -d '\r' | tr -s ' ')"
  done
  # Claude Code starts Git's bash.exe from a PATH in which Windows' own bash comes first.
  git_bash="$(cygpath -w /)bin\\bash.exe"
  line=$(jq -r '.hooks.SessionStart[0].hooks[0].command' <"$hooks/hooks.json")
  winpath="/c/Windows/System32:/c/Windows:$(dirname "$(command -v git)"):$(dirname "$(type -P jq)")"
  has "hooks get Git's bash, not WSL's" "You are the driver" \
    "$(echo '{}' | CLAUDE_PLUGIN_ROOT=$plugin PATH=$winpath "$git_bash" -c "$line" 2>&1)"
fi

echo
if [ "$fails" -eq 0 ]; then echo "$count passed"; else echo "$fails of $count failed"; exit 1; fi
