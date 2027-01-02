# shellcheck shell=bash
# Shared by the hooks, the crew command and install.sh.

on_windows() { case "$OSTYPE" in msys* | cygwin*) ;; *) return 1 ;; esac; }

# On Windows, jq is a native program. It ends its lines with CRLF unless told not to, and
# Git Bash rewrites arguments that look like paths. Give it files through stdin, because
# without that rewriting it can't open a path such as /c/Users.
if on_windows; then jq() { MSYS2_ARG_CONV_EXCL='*' command jq -b "$@"; }; fi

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

# What a pass is remembered for: the code, the variables that agents set to test the same code
# another way (as in "TZ=Asia/Kolkata crew check"), and the check.
pass_key() { printf '%s TZ=%s NODE_ENV=%s CI=%s %s' "$1" "${TZ:-}" "${NODE_ENV:-}" "${CI:-}" "$2"; }

# Remembers a pass, for the gate and crew check. It only saves time, so carry on if it can't be
# written.
remember_pass() { { mkdir -p "$(state_dir)" && printf '%s\n' "$1" >"$(state_dir)/checked"; } 2>/dev/null || true; }

# Where a session keeps its gate state: inside .git, so it is never committed.
state_dir() { printf '%s/crew' "$(git rev-parse --absolute-git-dir)"; }
