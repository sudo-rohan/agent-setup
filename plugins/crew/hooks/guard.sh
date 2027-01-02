#!/usr/bin/env bash
# Asks before shell commands that destroy work, reach production, read or commit a secret, or change
# the checks. Refuses to skip git hooks, and to let an agent that only reads change the working
# folder. This catches honest mistakes. It is pattern matching, not a security boundary: a script
# that does the same inside isn't seen. docs/security.md says what does hold.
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
end='( |$|[;&|)])'
# "git" and the options that can come before its subcommand, such as -C "/my repo".
git="(^|[^a-zA-Z0-9_.-])git(\.exe)?( +(-[cC]|--git-dir|--work-tree) +(\"[^\"]*\"|'[^']*'|[^ ;&|]+)| +-[^ ;&|]+)*"

# What is handed to another shell, as in bash -c "git stash", is a command too, so add it as a
# statement of its own. But not if that is itself inside quotes, such as in a commit message.
handed="(^|[ ;&|(/])((ba|z|da|k)?sh( +-[a-zA-Z]+)* +-[a-zA-Z]*c|eval) +(\"(([^\"\\]|\\\\.)*)\"|'([^']*)')"
rest=$cmd
while [[ $rest =~ $handed ]]; do
  inner=${BASH_REMATCH[6]}${BASH_REMATCH[8]} before=${rest%%"${BASH_REMATCH[0]}"*}
  rest=${rest#*"${BASH_REMATCH[0]}"}
  before=${before//\\[\"\']/}
  before=${before//[^\"\']/}
  [ $((${#before} % 2)) -ne 0 ] || cmd="$cmd;${inner//\\\"/\"}"
done

# Quoted text is removed first, so that a commit message can mention these.
unquoted=$(sed -E 's/\\.|'\''[^'\'']*'\''|"([^"\\]|\\.)*"/_/g' <<<"$cmd")
# In "commit -n", only flags that take no value may come before the n: -mn is the message "n".
for skip in "$git +(commit|push|merge|pull|rebase|am)[^;&|]* --no-verify" \
  "$git +commit( [^;&|]*)? -[aeiopqsvz]*n" \
  'git[^;&|]* -c +core\.[hH]ooks[pP]ath=' \
  '(HUSKY|LEFTHOOK)=(0|false) +([^;&|]* )?git '; do
  [[ $unquoted =~ $skip ]] && decide deny "crew: don't skip git hooks. Fix what the hook reports instead."
done

# The command without its quoted text, one statement per line.
parts=$(tr ';&|' '\n' <<<"$unquoted")

word="(\"[^\"]*\"|'[^']*'|[^ ;&|]+)"
go() { # go <folder, maybe quoted>
  local d=${1//[\"\']/}
  case "$d" in \~ | \~/*) d=$HOME${d#\~} ;; esac
  cd "$d" >/dev/null 2>&1 || return
}
# Goes to the folder that the command runs in, also if it starts with cd, or with (cd.
enter() {
  cd "$(jq -r '.cwd // "."' <<<"$input")" 2>/dev/null || return
  if [[ $cmd =~ ^[\ \(]*cd\ +$word\ *[\;\&] ]]; then go "${BASH_REMATCH[1]}"; fi
}
# The command as one statement per line, without the text of a here-document. Plain names lose their
# quotes, and other quoted text becomes "$_".
statements() {
  jq -r '.tool_input.command // ""' <<<"$input" | awk '
    stop != "" { line = $0; sub(/^\t+/, "", line); if (line == stop) stop = ""; next }
    { print }
    match($0, /<<-?[ ]*["\047]?[A-Za-z_]+/) { stop = substr($0, RSTART, RLENGTH); sub(/^<<-?[ ]*["\047]?/, "", stop) }' |
    sed -E -e "s/[\"']([A-Za-z0-9_.\/-]+)[\"']/\\1/g" -e "s/\\\\.|'[^']*'|\"([^\"\\]|\\\\.)*\"/\$_/g" -e 's/[0-9]?>&[0-9-]//g' -e 's/&>/>/g' | tr ';&|()' '\n'
}
# The first file on stdin that is in this repo and that git doesn't ignore. One that is marked with
# "?" only counts if it is there.
first_in_repo() {
  local f
  while IFS= read -r f; do
    case "$f" in '?'*) f=${f#?}; [ -e "$f" ] || continue ;; esac
    case "$f" in /dev/*) continue ;; esac # no file, and on Windows git would be given "nul", which looks like one
    git check-ignore -q -- "$f" 2>/dev/null
    [ $? -ne 1 ] || { printf '%s\n' "$f"; break; }
  done
}
# Reads statements, and prints the files that they write to. Skips a name that holds a variable, and
# everything after a cd in the middle, because nobody knows where that leads.
written_files() {
  awk '
    function out(f) { if (f !~ /[$`]/ && f !~ /^-/ && f != "") print f }
    function there(f) { if (f !~ /[$`]/ && f !~ /^-/) print "?" f }
    NF == 0 { next }
    $1 == "cd" || $1 == "pushd" { if (before) exit }
    {
      before = 1; line = $0
      while (match(line, /(^|[ 0-9])>>?\|? *[^ <>]+/)) { f = substr(line, RSTART, RLENGTH); line = substr(line, RSTART + RLENGTH); sub(/^[ 0-9]*>+\|? */, "", f); out(f) }
      gsub(/[0-9]?>>?\|? *[^ <>]+/, "")
      i = 1; while ($i ~ /^([A-Za-z_]+=.*|sudo|command|env|xargs)$/) i++
      c = $i; sub(/.*\//, "", c); last = $NF
      if (c == "rm" || c == "mv" || c == "truncate") for (k = i + 1; k <= NF; k++) there($k)
      if (c == "sed" || c == "perl") { on = 0; for (k = i + 1; k <= NF; k++) { if ($k ~ /^-[a-zA-Z]*i/ || $k ~ /^--in-place/) on = 1; else if (on) there($k) } }
      if (c == "tee" || c == "touch") for (k = i + 1; k <= NF; k++) out($k)
      if ((c == "cp" || c == "mv" || c == "ln") && NF > i + 1) out(last)
    }'
}

# These agents share the folder with agents that are editing it, so a "git stash" to look at the
# old version would take away somebody's work.
case "$(jq -r '.agent_type // ""' <<<"$input")" in
  crew:architect | crew:reviewer | crew:runner | crew:scout | crew:tester)
    writes="$git +(add|am|apply|checkout|checkout-index|cherry-pick|clean|commit|merge|mv|pull|push|read-tree|rebase|reset|restore|revert|rm|stash|switch|update-ref|branch +(-[a-zA-Z]*[dDfmMcC]|--(delete|force|move|copy))|tag +(-[adfsmFu][^ ]*|--(delete|force|annotate|sign|message|file|local-user)[^ ]*|[^ >-][^ >]*))$end"
    while IFS= read -r part; do
      [[ $part =~ $writes ]] && ! [[ $part =~ $git\ +stash\ +(list|show)$end ]] &&
        decide deny "crew: you only read here, and others may be editing this folder. To see another version, use git show <commit>:<path>, or git worktree add with a new folder outside this one."
    done <<<"$parts"
    # The same for other commands that change a file. What git ignores is fine, such as build
    # output, and so is any other folder.
    may_write='[>]|(^|[ ;&|(/])(sed|perl|tee|rm|mv|cp|ln|touch|truncate) '
    if [[ $unquoted =~ $may_write ]]; then
      file=$(enter && statements | written_files | first_in_repo)
      [ -z "$file" ] ||
        decide deny "crew: you only read here, and this would change $file, which others may be editing. Put your own files in a folder that mktemp -d gives you, and report a change that is needed instead of making it."
    fi ;;
esac

has "$git +push[^;&|]* (--force|-[a-zA-Z]*f|\+[^ ])" &&
  decide ask "crew: this force push can overwrite commits on the remote."
has "$git +push[^;&|]* (--mirror|--prune|--delete|-d |:[^ /])" &&
  decide ask "crew: this can delete branches on the remote."
has "$git +reset[^;&|]* --hard" &&
  decide ask "crew: git reset --hard throws away uncommitted work."
has "$git +clean[^;&|]* (--force|-[a-zA-Z]*f)" &&
  decide ask "crew: git clean deletes untracked files for good."
# "restore --staged" on its own only takes files out of the next commit.
while IFS= read -r part; do
  [[ $part =~ $git\ +(checkout|restore)(\ .*)?\ (\./?|:/)$end ]] || continue
  if [[ $part =~ \ (--staged|-S)(\ |$) ]] && ! [[ $part =~ \ (--worktree|-W|-SW|-WS)(\ |$) ]]; then continue; fi
  decide ask "crew: this throws away every uncommitted change in the folder."
done <<<"$parts"
has "$git +(checkout|switch)[^;&|]* (--force|--discard-changes|-f)$end" &&
  decide ask "crew: this throws away uncommitted changes."
has "$git +stash +(drop|clear)" &&
  decide ask "crew: this deletes stashed work."
has "$git +branch[^;&|]* (-[a-zA-Z]*D|(-d|--delete) (-f|--force))$end" &&
  decide ask "crew: this deletes a branch even if its commits are nowhere else."
has "$git +worktree +remove[^;&|]* (--force|-f)$end" &&
  decide ask "crew: this deletes a worktree with its uncommitted work."

has "$git +(filter-branch|filter-repo|reflog +(expire|delete)|update-ref +-d)" &&
  decide ask "crew: this rewrites or removes history that git could otherwise restore."

# What reaches other people or a database can't be taken back with git. A dry run is fine.
start='(^|[;&|(]) *([A-Za-z_]+=[^ ]* +)*((npx|bunx|pnpm|yarn|bundle|poetry|uv|sudo|exec|dlx|run|python3?|-y|--yes) +)*([^ ;&|]*/)?'
real="${start}((terraform|tofu|pulumi|cdk)( [^;&|]*)? (apply|destroy|up|deploy)|kubectl( [^;&|]*)? (delete|apply|replace|patch|scale|drain)|helm( [^;&|]*)? (install|upgrade|uninstall|delete|rollback)|(vercel|netlify)( [^;&|]*)? --prod(uction)?|(wrangler|fly|flyctl|firebase|serverless|sls|eb)( [^;&|]*)? deploy|(npm|pnpm|yarn|bun|cargo)( +(-[^ ;&|]+|workspace)( +[^ ;&|-][^ ;&|]*)?)* +publish|gem +push|(twine|flit) +(upload|publish)|gh +release +(create|delete)|gh +repo +delete|prisma +migrate +deploy|supabase +db +push|heroku( [^;&|]*)? (pg:reset|apps:destroy)|gcloud( [^;&|]*)? delete|az( [^;&|]*)? (delete|purge)|aws( [^;&|]*)? ((delete|terminate)-[a-z-]+|s3 +rb|s3 +rm( [^;&|]*)? --recursive))$end"
while IFS= read -r part; do
  [[ $part == *--dry-run* ]] || ! [[ $part =~ $real ]] ||
    decide ask "crew: this deploys, publishes or deletes something outside this computer."
done <<<"$parts"

# A program from the internet that nobody has read.
fetch='(curl|wget)(\.exe)? '
into="${fetch}[^;&]*\| *((sudo|env)( +-[^ ]+)* +)?([A-Za-z_]+=[^ ]* +)*([^ ;&|]*/)?((ba|z|da|k)?sh$end|(python3?|node|ruby|perl)( +-)? *(\$|[;&|)]))"
if [[ $unquoted =~ $into ]] ||
  has "(^|[ ;&|/])((ba|z|da|k)?sh|source|\.|eval)( +-[a-z]+)* +[\"']?[<$]\( *$fetch"; then
  decide ask "crew: this downloads a program and runs it unread. Download it first and read it, or install it with a package manager."
fi

shopt -s nocasematch # SQL is written both ways
db='(^|[^a-z0-9_.-])'
{ has "${db}(psql|mysql|mariadb|sqlite3|sqlcmd|cockroach|clickhouse-client|d1)( |\$)" && has "${db}(drop +(table|database|schema)|truncate( +table)?) +[^ ]"; } ||
  has "${db}(dropdb +[^ ]|prisma +migrate +reset|prisma +db +push[^;&|]* --(accept-data-loss|force-reset)|(rails|rake)( [^;&|]*)? db:(drop|reset)|manage\.py +flush|redis-cli[^;&|]* flush(all|db))" &&
  decide ask "crew: this deletes data from a database. Say which one it is."
# DELETE without a WHERE empties the table.
{ has "${db}(psql|mysql|mariadb|sqlite3|sqlcmd|cockroach|d1)( |\$)" && has "${db}delete +from +[a-z0-9_.\"\`]+ *([;\"']|\$)"; } ||
  has "${db}(supabase +db +reset|drizzle-kit +push[^;&|]* --force|docker +volume +(rm|prune)|docker([ -]compose)( [^;&|]*)? down[^;&|]* (-v|--volumes)|docker +system +prune[^;&|]* --volumes|(mongosh?|mongo)( [^;&|]*)?\.drop(Database)?\()" &&
  decide ask "crew: this deletes data from a database, or the volume that holds it. Say which one it is."
shopt -u nocasematch

# A key that has been committed has to be replaced, even if the commit is undone. So look first, in
# the folder that the command goes to.
if [[ $unquoted =~ $git\ +commit$end ]] && enter; then
  if [[ $cmd =~ git(\.exe)?\ +-C\ +$word\ +([^\;\&\|]*\ )?commit$end ]]; then go "${BASH_REMATCH[2]}"; fi
  look=() # files that "git add" in the same command may bring in, and ignored ones that it forces in
  if [[ $unquoted =~ $git\ +add$end ]]; then look=(1); fi
  while IFS= read -r part; do
    [[ $part =~ $git\ +add\ (.*) ]] || continue
    added=" ${BASH_REMATCH[${#BASH_REMATCH[@]} - 1]//[\"\']/} "
    [[ $added =~ \ (-[a-zA-Z]*f[a-zA-Z]*|--force)\  ]] || continue
    paths=()
    for w in $added; do case "$w" in -*) ;; *) paths+=("$w") ;; esac; done
    look+=(${paths[@]+"${paths[@]}"})
    [ "${#paths[@]}" -gt 0 ] || look+=(.)
  done < <(tr ';&|' '\n' <<<"$cmd")
  found=$(secrets ${look[@]+"${look[@]}"} | head -n 5 | paste -sd ',' - | sed 's/,/, /g')
  [ -z "$found" ] || decide ask "crew: this commit may hold a secret, in: $found. If it is real, take it out and keep it in a file that git ignores."
fi

# Reading a setting is fine. Setting, unsetting or removing it is not.
checks="[\"']?(crew\.(check|full|ignore|timeout)|core\.[hH]ooks[pP]ath)[\"']?"
{ has "$git +config( [^;&|]*)? $checks +[^ ;&|<>#0-9]" ||
  has "$git +config[^;&|]* (--unset|--unset-all|unset)( [^;&|]*)? $checks" ||
  has "$git +config[^;&|]* (--)?(remove|rename)-section +[\"']?crew"; } &&
  decide ask "crew: this changes the checks that run by themselves: the quality gate or git's hooks."
own='\.git/(config|hooks(/[^ ;&|]*)?)["'\'']?'"$end"
{ has "> *(\"[^\"]*|'[^']*|[^ ;&|<>]*)$own" || has "(^|[ ;&|(/])(tee|rm|mv|chmod|truncate|(sed|perl)( [^;&|]*)? -[a-zA-Z]*i[^ ]*) [^;&|]*$own" ||
  has "(^|[ ;&|(/])(cp|ln) [^;&|]* [^ ;&|]*$own"; } &&
  decide ask "crew: this changes git's own settings or hooks, where the quality gate is set up."

# Keys and passwords that belong to you and not to the project. Using a key is fine, as in ssh -i.
home="(~|\\\$HOME|\\\$\{HOME\}|/root|/(Users|home)/[^/ ;&|]+)"
mine="$home/(\.ssh/[^ ;&|\"']*(id_[a-z0-9_]+|\.pem)|\.aws/credentials|\.netrc|\.git-credentials|\.config/gh/hosts\.yml|\.docker/config\.json|\.kube/config|\.npmrc|\.pypirc|\.gnupg/)([^.a-z0-9_]|\$)"
reads="(^|[ ;&|(/])(cat|bat|head|tail|less|more|base64|xxd|od|strings|grep|rg|sed|awk|cut|cp|scp|rsync|tar|zip|openssl|curl|wget|nc)"
{ has "$reads [^;&|]*$mine" || has "< *[\"']?$mine" || has "(^|[ ;&|(/])security +find-(generic|internet)-password[^;&|]* -[a-z]*[wg]"; } &&
  decide ask "crew: this reads a key or password of yours, which isn't part of this project. What a command prints ends up in the conversation."
env_file="[^ ;&|\"'@=]*\.env(\.[a-z.]+)?"
{ has "(^|[ ;&|(/])(curl|wget|nc)(\.exe)? [^;&|]*(@|(-T|--upload-file|--post-file)[ =]*)[\"']?${env_file}[\"']?$end" ||
  has "$reads +[\"']?${env_file}[\"']? *\|[^;&]*(curl|wget|nc) "; } && ! has '\.env\.(example|sample|template|dist)' &&
  decide ask "crew: this sends a file with secrets to another computer."

folder="crew: this deletes a whole home, root or working folder, or the repo's history."
here='(\$PWD|\$\{PWD\}|\$\(pwd\)|`pwd`)'
has '(^|[^a-zA-Z0-9_-])rm +(-[a-zA-Z-]+ +)*-(-recursive|[a-zA-Z]*[rR])[a-zA-Z]* +(-[a-zA-Z-]+ +)*["'\'']?'"$here"'/?\*?["'\'']?'"$end" &&
  decide ask "$folder"
# A folder right inside your home holds a project, or everything in Documents.
has '(^|[^a-zA-Z0-9_-])rm +(-[a-zA-Z-]+ +)*-(-recursive|[a-zA-Z]*[rR])[^;&|]* ["'\'']?(~|\$HOME|\$\{HOME\}|/(Users|home)/[^/ "'\'']+)/[^/ ;&|"'\'']+/?\*?["'\'']?'"$end" &&
  decide ask "crew: this deletes a whole folder in your home."
# The same with find, and with a list of everything that is handed to rm.
finds='(^|[ /(])find +(-[HLP] +)*(\.|\.\.|/|~|\*|_|\$HOME|\$PWD)/? (.* )?(-delete|-exec(dir)? +(sudo +)?([^ ]*/)?rm)( |$)'
certain=' -(i?name|i?path|i?regex|empty|[acm]time|[acm]min|newer[a-zA-Z]*|size) '
while IFS= read -r part; do
  [[ $part =~ $finds ]] || continue
  # In the working folder, looking for certain files is ordinary: old logs, or empty folders.
  case "${BASH_REMATCH[3]}" in . | _) ! [[ "$part " =~ $certain ]] || continue ;; esac
  decide ask "$folder"
done <<<"$parts"
listed='(^|[;&|( ])(ls( +-[a-zA-Z0-9]+)*|git +ls-files( +-z)?) *\| *xargs( +-[^ ]+)* +(sudo +)?rm '
[[ $unquoted =~ $listed ]] && decide ask "$folder"
has '(^|[^a-zA-Z0-9_-])rm +(-[a-zA-Z-]+ +)*-(-recursive|[a-zA-Z]*[rR])[^;&|]* ["'\'']?([^ ;&|]*/)?\.claude(/worktrees(/[^/ ;&|]*)?)?/?\*?["'\'']?'"$end" &&
  decide ask "crew: agents keep unfinished work in .claude/worktrees. git worktree remove <path> refuses to delete work that isn't committed."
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
