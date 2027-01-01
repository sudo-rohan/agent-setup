#!/usr/bin/env bash
# Asks before shell commands that destroy work or change the checks, and refuses to skip git
# hooks. This catches honest mistakes. It is pattern matching, not a security boundary.
command -v jq >/dev/null || { cat >/dev/null; exit 0; }
# shellcheck source=lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
input=$(cat)
# On one line: a backslash at the end of a line joins it to the next, and otherwise a new
# line starts a new statement.
cmd=$(jq -r '.tool_input.command // "" | split("\\\n") | join(" ") | split("\n") | join(";")' <<<"$input")

decide() {
  jq -n --arg d "$1" --arg r "$2" \
    '{hookSpecificOutput:{hookEventName:"PreToolUse",permissionDecision:$d,permissionDecisionReason:$r}}'
  exit 0
}
has() { [[ $cmd =~ $1 ]]; }
end='( |$|[;&|])'
# "git" and the options that can come before its subcommand, such as -C "/my repo".
git="(^|[^a-zA-Z0-9_.-])git(\.exe)?( +(-[cC]|--git-dir|--work-tree) +(\"[^\"]*\"|'[^']*'|[^ ;&|]+)| +-[^ ;&|]+)*"

# Quoted text is removed first, so that a commit message can mention these.
unquoted=$(sed -E 's/\\.|'\''[^'\'']*'\''|"([^"\\]|\\.)*"/_/g' <<<"$cmd")
# In "commit -n", only flags that take no value may come before the n: -mn is the message "n".
for skip in "$git +(commit|push|merge|pull|rebase|am)[^;&|]* --no-verify" \
  "$git +commit( [^;&|]*)? -[aeiopqsvz]*n" \
  'git[^;&|]* -c +core\.[hH]ooks[pP]ath=' \
  '(HUSKY|LEFTHOOK)=(0|false) +([^;&|]* )?git '; do
  [[ $unquoted =~ $skip ]] && decide deny "crew: don't skip git hooks. Fix what the hook reports instead."
done

has "$git +push[^;&|]* (--force|-[a-zA-Z]*f|\+[^ ])" &&
  decide ask "crew: this force push can overwrite commits on the remote."
has "$git +push[^;&|]* (--mirror|--prune|--delete|-d |:[^ /])" &&
  decide ask "crew: this can delete branches on the remote."
has "$git +reset[^;&|]* --hard" &&
  decide ask "crew: git reset --hard throws away uncommitted work."
has "$git +clean[^;&|]* (--force|-[a-zA-Z]*f)" &&
  decide ask "crew: git clean deletes untracked files for good."
has "$git +(checkout( [^;&|]*)?|restore) (\./?|:/)$end" &&
  decide ask "crew: this throws away every uncommitted change in the folder."
has "$git +(checkout|switch)[^;&|]* (--force|--discard-changes|-f)$end" &&
  decide ask "crew: this throws away uncommitted changes."
has "$git +stash +(drop|clear)" &&
  decide ask "crew: this deletes stashed work."
has "$git +branch[^;&|]* (-[a-zA-Z]*D|(-d|--delete) (-f|--force))$end" &&
  decide ask "crew: this deletes a branch even if its commits are nowhere else."
has "$git +worktree +remove[^;&|]* (--force|-f)$end" &&
  decide ask "crew: this deletes a worktree with its uncommitted work."

# Reading a setting is fine. Setting, unsetting or removing it is not.
checks="[\"']?(crew\.check|core\.[hH]ooks[pP]ath)[\"']?"
{ has "$git +config( [^;&|]*)? $checks +[^ ;&|<>#0-9]" ||
  has "$git +config[^;&|]* (--unset|--unset-all|unset)( [^;&|]*)? $checks" ||
  has "$git +config[^;&|]* (--)?(remove|rename)-section +[\"']?crew"; } &&
  decide ask "crew: this changes the checks that run by themselves: the quality gate or git's hooks."

folder="crew: this deletes a whole home, root or working folder, or the repo's history."
has '(^|[^a-zA-Z0-9_-])rm +(-[a-zA-Z-]+ +)*-(-recursive|[a-zA-Z]*[rR])[a-zA-Z]* +(-[a-zA-Z-]+ +)*["'\'']?(/|~|\$HOME|\$\{HOME\}|\.|\.\.|\*|(\./)?\.git|/(Users|home)/[^/ "'\'']+|/[a-zA-Z]|[a-zA-Z]:)[/\\]?\*?["'\'']?'"$end" &&
  decide ask "$folder"

# PowerShell takes flags in any order and any case, and shortens them. So look at each
# statement for all three parts: a delete, a recurse flag, and a folder that matters.
if [ "$(jq -r '.tool_name // ""' <<<"$input")" = PowerShell ]; then
  tr ';|&' '\n' <<<"$cmd" |
    grep -Ei '(^|[^a-z0-9_.-])(remove-item|ri|rm|rmdir|rd|del|erase) ' |
    grep -Ei ' (-r[a-z]*|/s)([ :]|$)' |
    grep -Eqi '[ ,"'\''](~|\.|\.\.|\*|(\.[/\])?\.git|/|\\|[a-z]:|\$home|\$\{home\}|\$pwd|\$env:(userprofile|systemdrive)|[a-z]:[/\]users([/\][^/\ "'\'']+)?)[/\]*\*?["'\'']?([ ,]|$)' &&
    decide ask "$folder"
fi
exit 0
