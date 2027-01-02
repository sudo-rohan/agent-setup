# shellcheck shell=bash
# Shared by the hooks, the crew command and install.sh.

on_windows() { case "$OSTYPE" in msys* | cygwin*) ;; *) return 1 ;; esac; }

# On Windows, jq is a native program. It ends its lines with CRLF unless told not to, and
# Git Bash rewrites arguments that look like paths. Give it files through stdin, because
# without that rewriting it can't open a path such as /c/Users.
if on_windows; then jq() { MSYS2_ARG_CONV_EXCL='*' command jq -b "$@"; }; fi

# git diff, without the user's own settings for it: a diff tool, colours, attributes or other
# prefixes would hide changes from what reads it here.
plain_diff() {
  git -c core.quotePath=off -c core.attributesFile=/dev/null diff --no-ext-diff --no-textconv --no-color --src-prefix=a/ --dst-prefix=b/ "$@"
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
# Renaming a test or moving it is fine: the same line is then added somewhere else, or another
# test is added at the same spot.
weakened_tests() (
  # The start of a path that holds tests, or the end of one.
  files='(^|/)([^/]*[._-])?([tT]ests?|__tests__|[sS]pecs?)/|[._-](test|spec)[.][a-zA-Z]+$|(^|/)test_[^/]*[.]py$|(^|/)tests?[.]rs$|Tests?[.](cs|java|kt|swift)$'
  # A test that is switched off. How a test starts, in JavaScript and Ruby, Python, Go, Rust, Java
  # and C#. And a mark on a line of its own, where the next line has the name.
  off='(^|[^a-zA-Z_.])((it|test|describe|context|suite)\.(skip|only|todo|fixme)[.(]|x(it|test|describe)[( ]|(t|this)\.skip\()|@(pytest\.mark\.|unittest\.)?skip|(pytest\.skip|skipTest)\(|[{,] *skip: *true|\.Skip(Now|f)?\(|#\[ignore|@(Disabled|Ignore)($|[^a-zA-Z])'
  one='^((it|test|specify)(\.[a-zA-Z]+)*([(]| +["'\''])|(async +)?def +test|func +(Test|Fuzz)[A-Z_])'
  mark='^(#\[([a-z_]+::)?test|@(Parameterized)?Test($|[^a-zA-Z])|\[(Fact|Theory|Test|TestMethod)(\]|\())'
  # shellcheck disable=SC2030,SC2031 # only for this function, which has a shell of its own
  export LC_ALL=C

  # In a copy of the index, mark new test files as known, so that git diff shows them too and sees
  # when a file has moved. The real index stays as it is.
  index=$(mktemp) && trap 'rm -f "$index"' EXIT
  cp "$(git rev-parse --absolute-git-dir)/index" "$index" 2>/dev/null
  export GIT_INDEX_FILE=$index
  git ls-files -o --exclude-standard -z | tr '\0' '\n' | grep -E "$files|[.]rs$" | tr '\n' '\0' |
    git --literal-pathspecs add -N --pathspec-from-file=- --pathspec-file-nul 2>/dev/null

  plain_diff -M -U0 "$1" 2>/dev/null | OFF="$off" ONE="$one" MARK="$mark" FILES="$files" awk '
    function cut(s) { return substr(s, 1, 160) }
    function found(sign, s) {
      if (sign == "+") { spot[++added[s], s] = hunk; extra[hunk]++ }
      else { gone[++n] = s; from[n] = file; at[n] = hunk; lost[n] = old }
    }
    # Without a blank line between tests, git may show a mark at the end of a change, and the name
    # that belongs to it at the start.
    function end_hunk() { if (marked != "") found(marked, first[marked]); marked = ""; split("", first) }
    BEGIN { off = ENVIRON["OFF"]; one = ENVIRON["ONE"]; mark = ENVIRON["MARK"]; files = ENVIRON["FILES"] }
    /^diff --git / { end_hunk(); head = 1; old = 0; next }
    head && /^--- / { file = substr($0, 7); next }
    head && /^\+\+\+ / {
      if ($0 == "+++ /dev/null") old = 1; else file = substr($0, 7)
      sub(/\t$/, "", file)
      test = file ~ files
      if (old && test) whole[++w] = file
      next
    }
    /^@@/ { end_hunk(); head = 0; hunk++; next }
    head || !/^[-+]/ || !(test || file ~ /[.]rs$/) { next }
    {
      sign = substr($0, 1, 1); s = substr($0, 2); sub(/^[ \t]+/, "", s); sub(/\r$/, "", s)
      if (!(sign in first)) first[sign] = s
      if (sign == "+" && s ~ off) skipped[++k] = cut(file ": " s)
      if (s ~ mark) { marked = sign; if (s !~ /(\)|\])$/ && s !~ /^@[a-zA-Z]+$/) { found(sign, s); marked = "" } }
      else if (marked == sign) { if (s != "" && s !~ /^(#|@|\[|\/\/)/) { found(sign, s); marked = "" } }
      else if (test && s ~ one) found(sign, s)
    }
    END {
      end_hunk()
      for (i = 1; i <= n; i++) if (added[gone[i]] > 0) { extra[spot[added[gone[i]]--, gone[i]]]--; at[i] = 0; kept[from[i]] = 1 }
      for (i = 1; i <= n; i++) if (at[i] && extra[at[i]] > 0) { extra[at[i]]--; at[i] = 0 }
      for (i = 1; i <= w; i++) if (!kept[whole[i]]) print "deleted: " whole[i]
      for (i = 1; i <= k; i++) print skipped[i]
      for (i = 1; i <= n; i++) if (at[i] && (!lost[i] || kept[from[i]])) print cut("removed: " from[i] ": " gone[i])
    }'
)

# Changed files that seem to hold a key or password, one per line. Only the names, because what
# this prints ends up in the conversation. secrets 1 also looks at files that git doesn't know yet,
# and secrets 1 <path>... at ignored ones in those paths, for "git add -f".
secrets() (
  key='AKIA[0-9A-Z]{16}|gh[pousr]_[A-Za-z0-9]{36}|github_pat_[A-Za-z0-9_]{50}|glpat-[A-Za-z0-9_-]{20}|sk-ant-[A-Za-z0-9_-]{20}|sk-proj-[A-Za-z0-9_-]{20}|[sr]k_live_[A-Za-z0-9]{20}|xox[abprs]-[A-Za-z0-9-]{20}|AIza[A-Za-z0-9_-]{35}|npm_[A-Za-z0-9]{36}|-----BEGIN ([A-Z]+ )?PRIVATE KEY'
  new=${1:-}
  [ $# -eq 0 ] || shift
  # shellcheck disable=SC2030,SC2031 # as above
  export LC_ALL=C
  # Names relative to here, whole even if they have accents, and a new one for each NUL.
  others() { git ls-files -z -o --exclude-standard; [ $# -eq 0 ] || git --literal-pathspecs ls-files -z -o -- "$@" 2>/dev/null; }
  top=$(git rev-parse --show-toplevel 2>/dev/null) || exit 0
  [ $# -gt 0 ] || cd "$top" || exit 0
  base=$(git rev-parse -q --verify HEAD || git hash-object -t tree --stdin </dev/null) # an empty folder, before the first commit
  {
    plain_diff --text "$base" 2>/dev/null | tr -d '\0' | awk '/^\+\+\+ /{ f = substr($0, 7); sub(/\t$/, "", f); next } /^\+/{ print f "\t" $0 }' | grep -aE -e "$key" | cut -f1
    {
      plain_diff "$base" --name-only --diff-filter=A 2>/dev/null
      [ -z "$new" ] || others "$@" | tr '\0' '\n'
    } | grep -E '(^|/)\.env(\.[^/]*)?$' | grep -vE '\.(example|sample|template|dist)$'
    [ -z "$new" ] || others "$@" | xargs -0 grep -lIE -e "$key" -- /dev/null 2>/dev/null
  } | sort -u
)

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
