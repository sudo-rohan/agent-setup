# shellcheck shell=bash
# Shared by session-start.sh and gate.sh.

# A hash of everything that differs from the last commit, plus the commit itself.
fingerprint() {
  {
    git rev-parse HEAD 2>/dev/null
    git diff HEAD 2>/dev/null
    git -c core.quotePath=off ls-files -o --exclude-standard
    git -c core.quotePath=off ls-files -o --exclude-standard | git hash-object --stdin-paths 2>/dev/null
  } | git hash-object --stdin
}

# Tests that were deleted or switched off since a commit, one per line.
weakened_tests() {
  local files='(^|/)(tests?|__tests__|specs?)/|[._-](test|spec)[.][a-zA-Z]+$|(^|/)test_[^/]*[.]py$'
  local off='(^|[^a-zA-Z_.])((it|test|describe|context|suite)\.(skip|only|todo)|x(it|test|describe))\(|@(pytest\.mark\.|unittest\.)?skip|\.Skip(Now|f)?\(|#\[ignore|@(Disabled|Ignore)($|[^a-zA-Z])'
  git -c core.quotePath=off diff -M --diff-filter=D --name-only "$1" | grep -E "$files" | sed 's/^/deleted: /'
  git -c core.quotePath=off diff -M --diff-filter=AMR -U0 "$1" |
    awk -v files="$files" '/^\+\+\+ /{ f = substr($0, 7); t = f ~ files; next } t && /^\+/{ print f ": " substr($0, 2) }' |
    grep -E "$off" | sed 's/: [[:space:]]*/: /' | cut -c1-160
}

# Where a session keeps its gate state: inside .git, so it is never committed.
state_dir() { printf '%s/crew' "$(git rev-parse --absolute-git-dir)"; }
