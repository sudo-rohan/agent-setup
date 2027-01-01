#!/usr/bin/env bash
# Asks before shell commands that destroy work, and refuses to skip git hooks.
# This catches honest mistakes. It is pattern matching, not a security boundary.
command -v jq >/dev/null || { cat >/dev/null; exit 0; }
# shellcheck source=lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
input=$(cat)
cmd=$(jq -r '.tool_input.command // ""' <<<"$input")

decide() {
  jq -n --arg d "$1" --arg r "$2" \
    '{hookSpecificOutput:{hookEventName:"PreToolUse",permissionDecision:$d,permissionDecisionReason:$r}}'
  exit 0
}
folder="crew: this deletes a whole home, root or working folder."
has() { grep -Eq -- "$1" <<<"$cmd"; }

# Quoted text is removed first, so that a commit message can mention the flag.
unquoted=$(sed -E "s/'[^']*'//g; s/\"[^\"]*\"//g" <<<"$cmd")
grep -Eq 'git[^;&|]* (commit|push|merge)[^;&|]* --no-verify' <<<"$unquoted" &&
  decide deny "crew: don't skip git hooks. Fix what the hook reports instead."

has 'git[^;&|]* push[^;&|]* (--force|-[a-zA-Z]*f|\+[^ ])' &&
  decide ask "crew: this force push can overwrite commits on the remote."
has 'git[^;&|]* reset[^;&|]* --hard' &&
  decide ask "crew: git reset --hard throws away uncommitted work."
has 'git[^;&|]* clean[^;&|]* (--force|-[a-zA-Z]*f)' &&
  decide ask "crew: git clean deletes untracked files for good."
has 'git[^;&|]* (checkout( [^;&|]*)? --|restore) \.( |$|[;&|])' &&
  decide ask "crew: this throws away every uncommitted change in the folder."
has '(^|[^a-zA-Z0-9_-])rm +(-[a-zA-Z-]+ +)*-(-recursive|[a-zA-Z]*[rR])[a-zA-Z]* +(-[a-zA-Z-]+ +)*["'\'']?(/|~|\$HOME|\$\{HOME\}|\.|\.\.|\*|/[a-zA-Z]|[a-zA-Z]:)[/\\]?\*?["'\'']?( |$|[;&|])' &&
  decide ask "$folder"

# PowerShell takes flags in any order and any case, and shortens them. So look at each
# statement for all three parts: a delete, a recurse flag, and a folder that matters.
if [ "$(jq -r '.tool_name // ""' <<<"$input")" = PowerShell ]; then
  tr ';|&' '\n' <<<"$cmd" |
    grep -Ei '(^|[^a-z0-9_.-])(remove-item|ri|rm|rmdir|rd|del|erase) ' |
    grep -Ei ' (-r[a-z]*|/s)([ :]|$)' |
    grep -Eqi '[ ,"'\''](~|\.|\.\.|\*|/|\\|[a-z]:|\$home|\$\{home\}|\$pwd|\$env:(userprofile|systemdrive)|[a-z]:[/\]users([/\][^/\ "'\'']+)?)[/\]*\*?["'\'']?([ ,]|$)' &&
    decide ask "$folder"
fi
exit 0
