#!/usr/bin/env bash
# Sets up Claude Code with the crew plugin. Safe to run again: that updates it.
set -euo pipefail

usage() {
  cat <<'EOF'
Usage: ./install.sh [options]

  --cmux        also install cmux, a terminal for running several agents (macOS)
  --graphify    also install graphify, which maps large codebases for crew graph
  --browser     also install Playwright's command line tool, so crew:tester can use your app
  --yes         say yes to every question
  --uninstall   remove everything this script added
  -h, --help    show this help
EOF
}

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
bindir=${CREW_BIN_DIR:-$HOME/.local/bin}
yes='' cmux='' graphify='' browser='' uninstall=''
for a in "$@"; do
  case "$a" in
    --cmux) cmux=1 ;;
    --graphify) graphify=1 ;;
    --browser) browser=1 ;;
    --yes) yes=1 ;;
    --uninstall) uninstall=1 ;;
    -h | --help) usage; exit ;;
    *) usage >&2; exit 1 ;;
  esac
done

say() { printf '\n==> %s\n' "$*"; }
ask() {
  [ -z "$yes" ] || return 0
  [ -t 0 ] || return 1
  local a
  read -r -p "$1 [y/N] " a
  case "$a" in [yY]*) return 0 ;; *) return 1 ;; esac
}

if [ -n "$uninstall" ]; then
  claude plugin uninstall crew@agent-setup --yes || true
  claude plugin marketplace remove agent-setup || true
  if [ "$(readlink "$bindir/crew" 2>/dev/null)" = "$here/plugins/crew/bin/crew" ]; then rm "$bindir/crew"; fi
  say "Removed. You can delete $here now. Claude Code, cmux, graphify and Playwright were left alone."
  exit
fi

for t in git jq; do
  command -v "$t" >/dev/null || { echo "Install $t first, then run this again." >&2; exit 1; }
done

if ! command -v claude >/dev/null; then
  if ask "Claude Code is not installed. Install it now with Anthropic's installer (https://claude.ai/install.sh)?"; then
    curl -fsSL https://claude.ai/install.sh | bash
    export PATH="$HOME/.local/bin:$PATH"
  else
    echo "Install Claude Code first: https://code.claude.com/docs/en/setup" >&2
    exit 1
  fi
fi

say "Installing the crew plugin"
if claude plugin marketplace list --json | jq -e --arg p "$here" 'any(.[]; .name == "agent-setup" and ((.path // .source.path // "") == $p))' >/dev/null; then
  claude plugin marketplace update agent-setup
else
  claude plugin marketplace add "$here"
fi
if claude plugin list --json | jq -e 'any(.[]; .id == "crew@agent-setup")' >/dev/null; then
  claude plugin update crew@agent-setup
else
  claude plugin install crew@agent-setup
fi

say "Linking the crew command into $bindir"
mkdir -p "$bindir"
if [ -e "$bindir/crew" ] && [ ! -L "$bindir/crew" ]; then
  echo "$bindir/crew already exists and is not ours, so it was left alone." >&2
else
  ln -sf "$here/plugins/crew/bin/crew" "$bindir/crew"
fi
case ":$PATH:" in *":$bindir:"*) ;; *) echo "Add this to your shell profile: export PATH=\"$bindir:\$PATH\"" ;; esac

if [ -n "$cmux" ]; then
  if [ "$(uname)" != Darwin ]; then echo "cmux is macOS only. crew uses tmux or background sessions here."
  elif [ -d /Applications/cmux.app ] || command -v cmux >/dev/null; then echo "cmux is already installed."
  elif command -v brew >/dev/null; then say "Installing cmux"; brew install --cask cmux
  else echo "Get cmux from https://cmux.com (Homebrew was not found)."; fi
fi

if [ -n "$graphify" ]; then
  # The package really is spelled with two y's. Only the command is needed:
  # "graphify install" would also edit your CLAUDE.md.
  if command -v graphify >/dev/null; then echo "graphify is already installed."
  elif command -v uv >/dev/null; then say "Installing graphify"; uv tool install 'graphifyy>=0.9.130'
  elif command -v pipx >/dev/null; then say "Installing graphify"; pipx install 'graphifyy>=0.9.130'
  else echo "graphify needs uv. Install it from https://docs.astral.sh/uv, then run this again." >&2; fi
fi

if [ -n "$browser" ]; then
  if command -v playwright-cli >/dev/null; then echo "playwright-cli is already installed."
  elif command -v npm >/dev/null; then
    say "Installing playwright-cli"
    npm install -g @playwright/cli
    # It uses Google Chrome when that is installed, and otherwise needs a browser of its own.
    [ -d "/Applications/Google Chrome.app" ] || command -v google-chrome >/dev/null || playwright-cli install-browser chromium
  else echo "playwright-cli needs Node.js. Install it from https://nodejs.org, then run this again." >&2; fi
fi

say "Checking"
"$here/plugins/crew/bin/crew" doctor || true

cat <<'EOF'

Ready. In any project:

  claude                      start working (new sessions have the crew)
  /crew:onboard               once per repo: finds the checks, turns on the gate
  /crew:build <task>          plan, write, test and review a change
  /crew:ship                  commit it and open a pull request
  crew run <name> "<task>"    start another agent alongside
EOF
