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

# Where a session keeps its gate state: inside .git, so it is never committed.
state_dir() { printf '%s/crew' "$(git rev-parse --absolute-git-dir)"; }
