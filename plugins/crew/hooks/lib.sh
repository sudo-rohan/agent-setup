# shellcheck shell=bash
# Shared by the hooks, the crew command and install.sh.

on_windows() { case "$OSTYPE" in msys* | cygwin*) ;; *) return 1 ;; esac; }

# On Windows, jq is a native program. It ends its lines with CRLF unless told not to, and
# Git Bash rewrites arguments that look like paths. Give it files through stdin, because
# without that rewriting it can't open a path such as /c/Users.
if on_windows; then jq() { MSYS2_ARG_CONV_EXCL='*' command jq -b "$@"; }; fi

# git diff, without the user's own settings for it: a diff tool, colours or other prefixes would
# hide changes from what reads it here.
plain_diff() {
  git -c core.quotePath=off diff --no-ext-diff --no-textconv --no-color --src-prefix=a/ --dst-prefix=b/ "$@"
}

# A hash of everything that differs from the last commit, plus the commit itself.
fingerprint() {
  {
    git rev-parse HEAD 2>/dev/null
    plain_diff HEAD 2>/dev/null
    git -c core.quotePath=off ls-files -o --exclude-standard
    git -c core.quotePath=off ls-files -o --exclude-standard | git hash-object --stdin-paths 2>/dev/null
  } | git hash-object --stdin
}

# Tests that were deleted, taken out of a file or switched off since a commit, one per line.
weakened_tests() {
  local files='(^|/)(tests?|__tests__|specs?)/|[._-](test|spec)[.][a-zA-Z]+$|(^|/)test_[^/]*[.]py$'
  local off='(^|[^a-zA-Z_.])((it|test|describe|context|suite)\.(skip|only|todo|fixme)[.(]|x(it|test|describe)[( ]|(t|this)\.skip\()|@(pytest\.mark\.|unittest\.)?skip|(pytest\.skip|skipTest)\(|[{,] *skip: *true|\.Skip(Now|f)?\(|#\[ignore|@(Disabled|Ignore)($|[^a-zA-Z])'
  # How a test starts, in JavaScript and Ruby, Python, Go, Rust, Java and C#.
  local one='((it|test|specify)(\.[a-zA-Z]+)*([(]| +["'\''])|(async +)?def +test|func +(Test|Fuzz)[A-Z_]|#\[([a-z_]+::)?test|@(Parameterized)?Test($|[^a-zA-Z])|\[(Fact|Theory|Test|TestMethod)[](])'
  local diff gone new f line tab=$'\t'
  plain_diff -M --diff-filter=D --name-only "$1" | grep -E "$files" | sed 's/^/deleted: /'
  # A line for each changed line in a test file: + or -, the file, a tab, and the text without indent.
  diff=$(plain_diff -M --diff-filter=AMR -U0 "$1" | awk -v files="$files" '
    /^diff --git /{ t = 0 }
    /^\+\+\+ /{ f = substr($0, 7); sub(/\t$/, "", f); t = f ~ files; next }
    t && /^[-+]/{ s = substr($0, 2); sub(/^[ \t]+/, "", s); print substr($0, 1, 1) f "\t" s }')
  grep '^+' <<<"$diff" | cut -c2- | sed "s/$tab/: /" | grep -E "$off" | cut -c1-160

  # Fewer tests than before? Renaming one, or moving it to another file, leaves the number the same.
  gone=$(grep -E "^-[^$tab]*$tab$one" <<<"$diff" | cut -c2-)
  [ -n "$gone" ] || return 0
  new=$({
    grep '^+' <<<"$diff" | cut -f2-
    git -c core.quotePath=off ls-files -o --exclude-standard | grep -E "$files" |
      while IFS= read -r f; do sed 's/^[[:space:]]*//' "$f"; done
  } | grep -E "^$one")
  [ "$(grep -c . <<<"$gone")" -gt "$(grep -c . <<<"$new")" ] || return 0
  head -n 200 <<<"$gone" | while IFS=$tab read -r f line; do
    grep -qxF -e "$line" <<<"$new" || printf 'removed: %s: %s\n' "$f" "$line"
  done | cut -c1-160
}

# Changed files that seem to hold a key or password, one per line. Only the names, because what
# this prints ends up in the conversation. secrets 1 also looks at files that git doesn't know yet.
secrets() {
  local key='AKIA[0-9A-Z]{16}|gh[pousr]_[A-Za-z0-9]{36}|github_pat_[A-Za-z0-9_]{50}|glpat-[A-Za-z0-9_-]{20}|sk-ant-[A-Za-z0-9_-]{20}|sk-proj-[A-Za-z0-9_-]{20}|[sr]k_live_[A-Za-z0-9]{20}|xox[abprs]-[A-Za-z0-9-]{20}|AIza[A-Za-z0-9_-]{35}|npm_[A-Za-z0-9]{36}|-----BEGIN ([A-Z]+ )?PRIVATE KEY'
  local top base f
  top=$(git rev-parse --show-toplevel 2>/dev/null) && cd "$top" || return 0
  base=$(git rev-parse -q --verify HEAD || git hash-object -t tree --stdin </dev/null) # an empty folder, before the first commit
  {
    plain_diff "$base" 2>/dev/null | awk '/^\+\+\+ /{ f = substr($0, 7); sub(/\t$/, "", f); next } /^\+/{ print f "\t" $0 }' | grep -E -e "$key" | cut -f1
    plain_diff "$base" --name-only --diff-filter=A 2>/dev/null | grep -E '(^|/)\.env(\.[a-z]+)?$'
    if [ -n "${1:-}" ]; then
      git -c core.quotePath=off ls-files -o --exclude-standard | while IFS= read -r f; do
        if [[ $f =~ (^|/)\.env(\.[a-z]+)?$ ]] || grep -qIE -e "$key" "$f" 2>/dev/null; then printf '%s\n' "$f"; fi
      done
    fi
  } | grep -vE '\.env\.(example|sample|template|dist)$' | sort -u
}

# run_limited <seconds> <command> <file>: runs it with its output in the file. If it takes longer,
# stops it and everything it started, and returns 124. (macOS has no timeout command.)
run_limited() {
  local pid end=$((SECONDS + $1))
  {
    set -m # gives it a process group of its own, which can be stopped as one
    bash -c "$2" >"$3" 2>&1 </dev/null &
    pid=$!
    set +m
    trap 'kill -TERM -- "-$pid"' EXIT # so that it also stops when the user interrupts Claude
    while kill -0 "$pid"; do
      if [ "$SECONDS" -ge "$end" ]; then
        kill -TERM -- "-$pid"; sleep 0.5; kill -KILL -- "-$pid"; wait "$pid"
        trap - EXIT
        return 124
      fi
      sleep 0.1
    done
    trap - EXIT
    wait "$pid"
  } 2>/dev/null
}

# What a pass is remembered for: the code, the variables that agents set to test the same code
# another way (as in "TZ=Asia/Kolkata crew check"), and the check.
pass_key() { printf '%s TZ=%s NODE_ENV=%s CI=%s %s' "$1" "${TZ:-}" "${NODE_ENV:-}" "${CI:-}" "$2"; }

# Remembers a pass, for the gate and crew check. It only saves time, so carry on if it can't be
# written.
remember_pass() { { mkdir -p "$(state_dir)" && printf '%s\n' "$1" >"$(state_dir)/checked"; } 2>/dev/null || true; }

# Where a session keeps its gate state: inside .git, so it is never committed.
state_dir() { printf '%s/crew' "$(git rev-parse --absolute-git-dir)"; }
