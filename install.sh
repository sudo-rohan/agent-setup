#!/usr/bin/env bash
# Sets up Claude Code with the crew plugin. Safe to run again: that updates it.
set -euo pipefail

usage() {
  cat <<'EOF'
Usage: ./install.sh [options]        (on Windows: install.ps1, with the same options)

  --cmux        also install cmux, a terminal for running several agents (macOS)
  --graphify    also install graphify, which maps large codebases for crew graph
  --browser     also install Playwright's command line tool, so crew:tester can use your app
  --yes         say yes to every question
  --uninstall   remove everything this script added
  -h, --help    show this help
EOF
}

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=lib.sh
. "$here/plugins/crew/hooks/lib.sh"
if on_windows; then here=$(cygpath -m "$here"); fi # C:/dir, which claude and Git Bash both understand
bindir=${CREW_BIN_DIR:-$HOME/.local/bin}
settings=${CLAUDE_CONFIG_DIR:-$HOME/.claude}/settings.json
min_claude=2.1.354 # the first version where opus and sonnet mean 5.6
# Ponytail is for agents that decide what to build. These three only look, run and test.
not_for='^(?!crew:(scout|runner|tester)$)'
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

old_claude() {
  [ "$(printf '%s\n' "$min_claude" "$(claude --version | cut -d' ' -f1)" | sort -V | head -1)" != "$min_claude" ]
}
has_plugin() { claude plugin list --json | jq -e --arg id "$1" 'any(.[]; .id == $id and .scope == "user")' >/dev/null; }
# edit_settings <jq filter>: changes the settings file, or leaves it alone if it can't be read.
edit_settings() {
  local new
  [ -s "$settings" ] || { mkdir -p "$(dirname "$settings")"; echo '{}' >"$settings"; }
  new=$(jq --arg v "$not_for" "$1" <"$settings") || { echo "Could not read $settings, so it was not changed." >&2; return 0; }
  [ "$new" != "$(jq . <"$settings")" ] || return 0 # nothing to change, so leave the user's own layout alone
  cp "$settings" "$settings.before-crew" || { echo "Could not back up $settings, so it was not changed." >&2; return 0; }
  printf '%s\n' "$new" >"$settings"
}

# Is the crew command in $bindir the one from this folder?
ours() {
  if on_windows; then grep -qsF "$here/plugins/crew/bin/crew" "$bindir/crew"
  else [ "$(readlink "$bindir/crew" 2>/dev/null)" = "$here/plugins/crew/bin/crew" ]; fi
}
# Git Bash makes copies instead of links, and PowerShell can't start a bash script. So on
# Windows, "crew" starts the real one from Git Bash, and "crew.cmd" does it from anywhere else.
write_launchers() {
  local bash_exe
  bash_exe="$(cygpath -w /)"
  bash_exe="${bash_exe%\\}\\bin\\bash.exe"
  # cmd misreads accents in a path, and the user's name may have some.
  [ -z "${LOCALAPPDATA:-}" ] || bash_exe=${bash_exe/#"$LOCALAPPDATA"/%LOCALAPPDATA%}
  printf '#!/usr/bin/env bash\n# Written by agent-setup\nexec "$BASH" "%s" "$@"\n' "$here/plugins/crew/bin/crew" >"$bindir/crew"
  chmod +x "$bindir/crew"
  printf '@"%s" "%%~dp0crew" %%*\r\n' "$bash_exe" >"$bindir/crew.cmd"
}

if [ -n "$uninstall" ]; then
  claude plugin uninstall crew@agent-setup --yes || true
  claude plugin marketplace remove agent-setup || true
  edit_settings 'if .env.PONYTAIL_SUBAGENT_MATCHER == $v then del(.env.PONYTAIL_SUBAGENT_MATCHER) | if .env == {} then del(.env) else . end else . end'
  if has_plugin ponytail@ponytail && ask "Remove Ponytail too?"; then
    claude plugin uninstall ponytail@ponytail --yes || true
  fi
  if ours; then rm -f "$bindir/crew" "$bindir/crew.cmd"; fi
  say "Removed. You can delete $here now. Claude Code, cmux, graphify and Playwright were left alone."
  exit
fi

if on_windows && ! type -P jq >/dev/null && command -v winget >/dev/null &&
  ask "jq is not installed. Install it now with winget?"; then
  winget install --id jqlang.jq -e || true
  PATH="$PATH:$(cygpath -u "${LOCALAPPDATA:-}")/Microsoft/WinGet/Links" # where winget puts it
  hash -r
fi
for t in git jq; do
  type -P "$t" >/dev/null || { echo "Install $t first, then run this again." >&2; exit 1; }
done

if ! command -v claude >/dev/null; then
  if on_windows; then script=install.ps1; else script=install.sh; fi
  if ask "Claude Code is not installed. Install it now with Anthropic's installer (https://claude.ai/$script)?"; then
    if on_windows; then powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "irm https://claude.ai/install.ps1 | iex"
    else curl -fsSL https://claude.ai/install.sh | bash; fi
    export PATH="$HOME/.local/bin:$PATH"
  else
    echo "Install Claude Code first: https://code.claude.com/docs/en/setup" >&2
    exit 1
  fi
fi

if old_claude; then
  say "Updating Claude Code, so that agents use Opus 5.6 and Sonnet 5.6"
  claude update || true
  hash -r
  if old_claude; then
    echo "Claude Code is still older than $min_claude. Until you update it, agents use older models." >&2
  fi
fi

say "Installing the crew plugin"
if claude plugin marketplace list --json | jq -e --arg p "$here" 'any(.[]; .name == "agent-setup" and ((.path // .source.path // "" | gsub("\\\\"; "/")) == $p))' >/dev/null; then
  claude plugin marketplace update agent-setup
else
  claude plugin marketplace add "$here"
fi
if claude plugin list --json | jq -e 'any(.[]; .id == "crew@agent-setup")' >/dev/null; then
  claude plugin update crew@agent-setup
else
  claude plugin install crew@agent-setup || {
    echo "The crew plugin could not be installed, so the rest was not set up. Run this again to retry." >&2
    exit 1
  }
fi

say "Installing Ponytail"
if ! command -v node >/dev/null; then
  echo "Ponytail needs Node.js. Install it from https://nodejs.org, then run this again." >&2
elif has_plugin ponytail@ponytail; then
  claude plugin update ponytail@ponytail || true
else
  claude plugin marketplace list --json | jq -e 'any(.[]; .name == "ponytail")' >/dev/null ||
    claude plugin marketplace add DietrichGebert/ponytail || true
  # Its task board writes a file after every turn, which nobody asked for.
  claude plugin install ponytail@ponytail --config ledger=false ||
    echo "Ponytail could not be installed. Everything else works without it. Run this again to retry." >&2
fi
if has_plugin ponytail@ponytail; then edit_settings '.env.PONYTAIL_SUBAGENT_MATCHER //= $v'; fi

say "Linking the crew command into $bindir"
mkdir -p "$bindir"
if [ -e "$bindir/crew" ] && [ ! -L "$bindir/crew" ] && ! grep -qs '^# Written by agent-setup$' "$bindir/crew"; then
  echo "$bindir/crew already exists and is not ours, so it was left alone." >&2
elif on_windows; then write_launchers
else
  ln -sf "$here/plugins/crew/bin/crew" "$bindir/crew"
fi
case ":$PATH:" in
  *":$bindir:"*) ;;
  *)
    if on_windows; then
      echo "Add crew to your PATH by running this in PowerShell, then open a new window:"
      echo "  [Environment]::SetEnvironmentVariable('Path', [Environment]::GetEnvironmentVariable('Path', 'User') + ';$(cygpath -w "$bindir")', 'User')"
    else echo "Add this to your shell profile: export PATH=\"$bindir:\$PATH\""; fi ;;
esac

if [ -n "$cmux" ]; then
  if [ "$(uname)" != Darwin ]; then echo "cmux is macOS only. crew uses tmux or background sessions here."
  elif [ -d /Applications/cmux.app ] || command -v cmux >/dev/null; then echo "cmux is already installed."
  elif command -v brew >/dev/null; then say "Installing cmux"; brew install --cask cmux
  else echo "Get cmux from https://cmux.com (Homebrew was not found)."; fi
fi

if [ -n "$graphify" ]; then
  # The package really is spelled with two y's. Only the command is needed:
  # "graphify install" would also edit your CLAUDE.md. crew reads its answers, which 0.10 may word
  # in another way.
  if command -v graphify >/dev/null; then echo "graphify is already installed."
  elif command -v uv >/dev/null; then say "Installing graphify"; uv tool install 'graphifyy>=0.9.130,<0.10'
  elif command -v pipx >/dev/null; then say "Installing graphify"; pipx install 'graphifyy>=0.9.130,<0.10'
  else echo "graphify needs uv. Install it from https://docs.astral.sh/uv, then run this again." >&2; fi
fi

if [ -n "$browser" ]; then
  if command -v playwright-cli >/dev/null; then echo "playwright-cli is already installed."
  elif command -v npm >/dev/null; then
    say "Installing playwright-cli"
    npm install -g @playwright/cli
    # It uses Google Chrome when that is installed, and otherwise needs a browser of its own.
    [ -d "/Applications/Google Chrome.app" ] || [ -e "${PROGRAMFILES:-}/Google/Chrome/Application/chrome.exe" ] || command -v google-chrome >/dev/null || playwright-cli install-browser chromium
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
