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

# A hash of the code as it is now, committed or not, and of the packages that are installed. The same
# files give the same hash before and after a commit, so that committing doesn't repeat a check.
# Leaves out the paths in crew.ignore, unless it is called with "all".
fingerprint() (
  set +e +o pipefail # the crew command sets these, and most of what follows may come back empty
  # Plain "mktemp" ignores TMPDIR on macOS, and that is the one place where the sandbox lets it write.
  copy=$(mktemp -d "${TMPDIR:-/tmp}/crew.XXXXXX" 2>/dev/null) && trap 'rm -rf "$copy"' EXIT && mkdir "$copy/objects"
  objects=$(cd "$(git rev-parse --git-path objects)" && pwd)
  [ -z "$copy" ] || cp "$(git rev-parse --absolute-git-dir)/index" "$copy/index" 2>/dev/null
  left_out=()
  [ "${1:-}" = all ] || while IFS= read -r p; do [ -z "$p" ] || left_out+=(":(exclude)$p"); done < <(git config --get-all crew.ignore)
  # "git add" in a copy of the index, which also keeps what it writes out of the repo. The settings
  # below make it write one big file, not thousands of small ones: 0.2 seconds instead of 1.3.
  added() { GIT_INDEX_FILE="$copy/index" GIT_OBJECT_DIRECTORY="$copy/objects" GIT_ALTERNATE_OBJECT_DIRECTORIES="$objects" git "$@" 2>/dev/null; }
  {
    if [ -n "$copy" ] && added -c core.compression=0 -c core.bigFileThreshold=1 add -A; then
      # If a path in crew.ignore makes no sense to git, leave nothing out.
      added -c core.quotePath=off ls-files -s -- . ${left_out[@]+"${left_out[@]}"} || added -c core.quotePath=off ls-files -s
      [ ! -f .gitmodules ] || plain_diff HEAD 2>/dev/null | grep '^+Subproject commit .*-dirty'
    else # no place for the copy, or a file that git can't read
      git rev-parse HEAD 2>/dev/null
      plain_diff HEAD 2>/dev/null
      git -c core.quotePath=off ls-files -o --exclude-standard
      git -c core.quotePath=off ls-files -o --exclude-standard | git hash-object --stdin-paths 2>/dev/null
    fi
    # What npm, pnpm, Yarn and pip write down about the packages they installed.
    cat node_modules/.package-lock.json node_modules/.modules.yaml node_modules/.yarn-state.yml 2>/dev/null
    ls -d {.venv,venv}/{lib/python*,Lib}/site-packages/*.dist-info 2>/dev/null
  } | git hash-object --stdin
)

# Tests that were deleted, taken out of a file, switched off or left with fewer checks since a
# commit, and changes to what the test command runs. One per line. Renaming a test or moving it is
# fine: the same line is then added somewhere else, or another test is added at the same spot.
weakened_tests() (
  # The start of a path that holds tests, or the end of one.
  files='(^|/)([^/]*[._-])?([tT]ests?|__tests__|[sS]pecs?)/|[._-](test|spec)[.][a-zA-Z]+$|(^|/)test_[^/]*[.]py$|(^|/)tests?[.]rs$|Tests?[.](cs|java|kt|swift)$'
  # A test that is switched off. How a test starts, in JavaScript and Ruby, Python, Go, Rust, Java
  # and C#. And a mark on a line of its own, where the next line has the name.
  off='(^|[^a-zA-Z_.])((it|test|describe|context|suite)\.(skip|only|todo|fixme)[.(]|x(it|test|describe)[( ]|(t|this)\.skip\()|@(pytest\.mark\.|unittest\.)?skip|(pytest\.skip|skipTest)\(|[{,] *skip: *true|\.Skip(Now|f)?\(|#\[ignore|@(Disabled|Ignore)($|[^a-zA-Z])'
  one='^((it|test|specify)(\.[a-zA-Z]+)*([(]| +["'\''])|(async +)?def +test|func +(Test|Fuzz)[A-Z_])'
  mark='^(#\[([a-z_]+::)?test|@(Parameterized)?Test($|[^a-zA-Z])|\[(Fact|Theory|Test|TestMethod)(\]|\())'
  # A line that checks something, and one that hardly does: it holds for almost any value.
  check='(^|[^a-zA-Z_.]|self\.)(expect(\.(soft|poll))?\(|assert[a-zA-Z_]*([.][a-zA-Z_]+)*!?[ (]|(t|this)\.(Error|Fatal)f?\(|require\.[A-Z][a-zA-Z]*\(|(Assert|XCTAssert)[a-zA-Z.]*\()|[a-zA-Z_)]\.should[ .(]'
  vague='\.(toBeTruthy|toBeDefined|toBeFalsy|not\.(toBeNull|toBeUndefined|toThrow))\(\)|expect\((true|1)\)|assert(\.ok|True|\.True|!)?[ (]+([a-zA-Z_]+|1)\)?;?$|assert(IsNotNone|NotNull|\.NotNil|\.NotNull)'
  # Where a project says which tests run, and how: its commands, and lines that leave tests out.
  config='(^|/)(package\.json|(jest|vitest|vite|playwright|karma|cypress)\.config\.[a-z]+|\.mocharc[^/]*|pytest\.ini|tox\.ini|setup\.cfg|pyproject\.toml|conftest\.py)$'
  scripts='^"(pre|post)?(test|check|verify|validate|lint|typecheck|type-check|types|tsc|unit|e2e|ci)([:_-][a-zA-Z0-9:_-]*)?" *: *"[^"0-9^~]'
  out='exclude|[iI]gnorePatterns|testIgnore|passWithNoTests|grepInvert|--ignore|--deselect|collect_ignore|norecursedirs'
  # shellcheck disable=SC2030,SC2031 # only for this function, which has a shell of its own
  export LC_ALL=C

  # In a copy of the index, mark new test and config files as known, so that git diff shows them too and sees
  # when a file has moved. The real index stays as it is.
  index=$(mktemp "${TMPDIR:-/tmp}/crew.XXXXXX") && trap 'rm -f "$index"' EXIT
  cp "$(git rev-parse --absolute-git-dir)/index" "$index" 2>/dev/null
  export GIT_INDEX_FILE=$index
  git ls-files -o --exclude-standard -z | tr '\0' '\n' | grep -E "$files|$config|[.]rs$" | tr '\n' '\0' |
    git --literal-pathspecs add -N --pathspec-from-file=- --pathspec-file-nul 2>/dev/null

  plain_diff -M -U0 "$1" 2>/dev/null | OFF="$off" ONE="$one" MARK="$mark" FILES="$files" \
    CHECK="$check" VAGUE="$vague" CONFIG="$config" COMMAND="$scripts" OUT="$out" awk '
    function cut(s) { return substr(s, 1, 160) }
    function found(sign, s) {
      if (sign == "+") { spot[++added[s], s] = hunk; extra[hunk]++ }
      else { gone[++n] = s; from[n] = file; at[n] = hunk; lost[n] = old }
    }
    # Without a blank line between tests, git may show a mark at the end of a change, and the name
    # that belongs to it at the start.
    function end_hunk() { if (marked != "") found(marked, first[marked]); marked = ""; split("", first) }
    BEGIN { off = ENVIRON["OFF"]; one = ENVIRON["ONE"]; mark = ENVIRON["MARK"]; files = ENVIRON["FILES"]
      check = ENVIRON["CHECK"]; vague = ENVIRON["VAGUE"]; config = ENVIRON["CONFIG"]; command = ENVIRON["COMMAND"]; out = ENVIRON["OUT"] }
    /^diff --git / { end_hunk(); head = 1; old = 0; next }
    head && /^--- / { file = substr($0, 7); fresh = ($0 == "--- /dev/null"); next }
    head && /^\+\+\+ / {
      if ($0 == "+++ /dev/null") old = 1; else file = substr($0, 7)
      sub(/\t$/, "", file)
      test = file ~ files
      if (old && test) whole[++w] = file
      next
    }
    /^@@/ { end_hunk(); head = 0; hunk++; next }
    head || !/^[-+]/ { next }
    { sign = substr($0, 1, 1); s = substr($0, 2); sub(/^[ \t]+/, "", s); sub(/\r$/, "", s) }
    file ~ config {
      if (s ~ command) { sub(/,$/, "", s); if (sign == "+") now[s] = 1; else { was[++c] = s; of[c] = file } }
      if (sign == "+" && s ~ out && s !~ /node_modules/) skipped[++k] = cut(file ": " s)
    }
    !(test || file ~ /[.]rs$/) { next }
    {
      if (!(sign in first)) first[sign] = s
      # In a new file, a test that is skipped takes nothing away, unless it came from somewhere else.
      # But "only" can switch off the tests in other files.
      if (sign == "+" && s ~ off) { skipped[++k] = cut(file ": " s); new[k] = fresh && s !~ /\.only/ }
      if (test && s ~ check && s !~ vague && s !~ /^(\/\/|#|\*)/) {
        if (sign == "+") { less[file]--; same[s]++ } else { less[file]++; drop[++e] = s; in_[e] = file }
      }
      if (s ~ mark) { marked = sign; if (s !~ /(\)|\])$/ && s !~ /^@[a-zA-Z]+$/) { found(sign, s); marked = "" } }
      else if (marked == sign) { if (s != "" && s !~ /^(#|@|\[|\/\/)/) { found(sign, s); marked = "" } }
      else if (test && s ~ one) found(sign, s)
    }
    END {
      end_hunk()
      for (i = 1; i <= n; i++) if (added[gone[i]] > 0) { extra[spot[added[gone[i]]--, gone[i]]]--; at[i] = 0; kept[from[i]] = 1 }
      for (i = 1; i <= n; i++) if (at[i] && extra[at[i]] > 0) { extra[at[i]]--; at[i] = 0 }
      for (i = 1; i <= w; i++) if (!kept[whole[i]]) { print "deleted: " whole[i]; said[whole[i]] = 1 }
      for (i = 1; i <= c; i++) if (!now[was[i]]) print cut("changed: " of[i] ": " was[i])
      for (i = 1; i <= k; i++) if (!new[i] || n || w) print skipped[i]
      for (i = 1; i <= n; i++) if (at[i] && (!lost[i] || kept[from[i]])) { print cut("removed: " from[i] ": " gone[i]); said[from[i]] = 1 }
      for (i = 1; i <= e; i++) if (less[in_[i]] > 0 && !said[in_[i]] && !(same[drop[i]]-- > 0)) {
        print cut("fewer checks (" less[in_[i]] "): " in_[i] ": " drop[i]); said[in_[i]] = 1
      }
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

# What a result is remembered for: the code, the variables that agents set to test the same code
# another way (as in "TZ=Asia/Kolkata crew check"), and the check.
result_key() { printf '%s TZ=%s NODE_ENV=%s CI=%s %s' "$1" "${TZ:-}" "${NODE_ENV:-}" "${CI:-}" "$2" | git hash-object --stdin; }

# Passes are remembered for the gate and crew check, the last 20. That only saves time, so carry on
# if it can't be written.
has_passed() { grep -qxF -e "$1" "$(state_dir)/checked" 2>/dev/null; }
forget_pass() {
  local f
  f="$(state_dir)/checked"
  has_passed "$1" || return 0
  { grep -vxF -e "$1" "$f"; true; } >"$f.$$" && mv -f "$f.$$" "$f"
}
remember_pass() {
  local f
  f="$(state_dir)/checked"
  { mkdir -p "$(state_dir)" && forget_pass "$1" && { tail -n 19 "$f"; printf '%s\n' "$1"; } >"$f.$$" && mv -f "$f.$$" "$f"; } 2>/dev/null || true
}

# One line for each run of the check, for crew stats: when, who ran it, what came out, how many
# seconds it took, and the key. No code, no output and no names. Shared by all worktrees.
shared_dir() { printf '%s/crew' "$(cd "$(git rev-parse --git-common-dir)" && pwd)"; }
log_file() { printf '%s/log' "$(shared_dir)"; }
agents_file() { printf '%s/agents' "$(shared_dir)"; } # written by agents.sh
log_check() {
  local f
  f=$(log_file)
  { mkdir -p "$(dirname "$f")" && printf '%s\t%s\t%s\t%s\t%s\n' "$(date +%s)" "$1" "$2" "$3" "$4" >>"$f"; } 2>/dev/null || true
}
# Did the same check on the same code ever have this result?
had_result() { awk -F'\t' -v r="$1" -v k="$2" '$3 == r && $5 == k { f = 1 } END { exit !f }' "$(log_file)" 2>/dev/null; }

# Where a session keeps its gate state: inside .git, so it is never committed.
state_dir() { printf '%s/crew' "$(git rev-parse --absolute-git-dir)"; }
