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
  --dry-run     only say what would be done
  --uninstall   remove everything this script added, and check that it is gone
  -h, --help    show this help
EOF
}

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=lib.sh
. "$here/plugins/crew/hooks/lib.sh"
# shellcheck source=../versions.sh
. "$here/plugins/crew/versions.sh"
if on_windows; then here=$(cygpath -m "$here"); fi # C:/dir, which claude and Git Bash both understand
bindir=${CREW_BIN_DIR:-$HOME/.local/bin}
settings=${CLAUDE_CONFIG_DIR:-$HOME/.claude}/settings.json
# Ponytail is for agents that decide what to build. These three only look, run and test.
not_for='^(?!crew:(scout|runner|tester)$)'
yes='' cmux='' graphify='' browser='' uninstall='' dry='' missed=()
for a in "$@"; do
  case "$a" in
    --cmux) cmux=1 ;;
    --graphify) graphify=1 ;;
    --browser) browser=1 ;;
    --yes) yes=1 ;;
    --dry-run) dry=1 ;;
    --uninstall) uninstall=1 ;;
    -h | --help) usage; exit ;;
    *) usage >&2; exit 1 ;;
  esac
done

say() { printf '\n==> %s\n' "$*"; }
# Everything that changes something goes through this, so that --dry-run can leave it out.
change() { if [ -n "$dry" ]; then echo "  would run: $*"; else "$@"; fi; }
# Something that the rest can do without. If it fails, carry on, and say so at the end.
missed() { missed+=("$1"); echo "$1 failed. Carrying on without it." >&2; }
ask() {
  [ -z "$dry" ] || { echo "  would ask: $1"; return 0; }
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
has_market() { claude plugin marketplace list --json | jq -e --arg n "$1" 'any(.[]; .name == $n)' >/dev/null; }
# edit_settings <jq filter>: changes the settings file, or leaves it alone if it can't be read. The
# new one is written next to it and then takes its place, so that there is always a whole file.
edit_settings() {
  local new old='{}' file=$settings link tmp
  [ ! -s "$settings" ] || old=$(cat "$settings")
  new=$(jq --arg v "$not_for" --arg commit "$ponytail_commit" "$1" <<<"$old") ||
    { echo "Could not read $settings, so it was not changed." >&2; return 0; }
  [ "$new" != "$(jq . <<<"$old")" ] || return 0 # nothing to change, so leave the user's own layout alone
  if [ -n "$dry" ]; then echo "  would change $settings: $2"; return; fi
  # Some people keep this file elsewhere and link to it. Change that one, and keep the link.
  while [ -L "$file" ]; do
    link=$(readlink "$file")
    case "$link" in /*) file=$link ;; *) file=$(dirname "$file")/$link ;; esac
  done
  mkdir -p "$(dirname "$file")"
  { tmp=$(mktemp "$file.XXXXXX") && { [ ! -e "$file" ] || cp -p "$file" "$tmp"; } && printf '%s\n' "$new" >"$tmp" && mv -f "$tmp" "$file"; } ||
    { rm -f "${tmp:-}"; echo "Could not write $settings, so it was not changed." >&2; }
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
  left=()
  for t in claude jq; do command -v "$t" >/dev/null || { echo "This needs $t to take the plugin out. Install it, then run this again." >&2; exit 1; }; done
  if has_plugin crew@agent-setup; then change claude plugin uninstall crew@agent-setup --yes || true; fi
  if has_market agent-setup; then change claude plugin marketplace remove agent-setup || true; fi
  edit_settings 'if .env.PONYTAIL_SUBAGENT_MATCHER == $v then del(.env.PONYTAIL_SUBAGENT_MATCHER) | if .env == {} then del(.env) else . end else . end' \
    "take out PONYTAIL_SUBAGENT_MATCHER"
  if has_plugin ponytail@ponytail && ask "Remove Ponytail too?"; then
    change claude plugin uninstall ponytail@ponytail --yes || left+=("Ponytail")
  fi
  if ours; then change rm -f "$bindir/crew" "$bindir/crew.cmd"; fi
  [ -z "$dry" ] || exit 0

  # Look, instead of believing that each step worked.
  claude plugin list --json >/dev/null 2>&1 || left+=("maybe the crew plugin: Claude Code could not list its plugins")
  ! has_plugin crew@agent-setup || left+=("the crew plugin")
  ! has_market agent-setup || left+=("its entry in Claude Code's list of marketplaces")
  ! grep -qsF "$not_for" "$settings" || left+=("PONYTAIL_SUBAGENT_MATCHER in $settings")
  ! ours || left+=("$bindir/crew")
  if [ "${#left[@]}" -gt 0 ]; then
    say "Not everything could be removed. Still there:"
    printf '  %s\n' "${left[@]}"
    echo "Keep $here until that is solved, and run this again."
    exit 1
  fi
  say "Removed. You can delete $here now. Claude Code, cmux, graphify and Playwright were left alone."
  if [ -e "$bindir/crew" ] || [ -L "$bindir/crew" ]; then echo "$bindir/crew belongs to something else, so it was left alone too."; fi
  if has_plugin ponytail@ponytail && claude plugin marketplace list --json | jq -e --arg c "$ponytail_commit" 'any(.[]; .name == "ponytail" and .ref == $c)' >/dev/null; then
    echo "Ponytail stays, held to $ponytail_version. To let it follow its newest version: claude plugin marketplace remove ponytail, and then install it from DietrichGebert/ponytail."
  fi
  # Up to 0.9, the copy was made too late, and has our part in it.
  if [ -e "$settings.before-crew" ] && ! grep -q 'crew@agent-setup' "$settings.before-crew"; then
    echo "Your settings from before the crew are in $settings.before-crew."
  fi
  echo "A repo keeps its check and log in its .git folder. To clear one: git config --remove-section crew; rm -r .git/crew"
  exit
fi

if on_windows && ! type -P jq >/dev/null && command -v winget >/dev/null &&
  ask "jq is not installed. Install it now with winget?"; then
  change winget install --id jqlang.jq -e || true
  PATH="$PATH:$(cygpath -u "${LOCALAPPDATA:-}")/Microsoft/WinGet/Links" # where winget puts it
  hash -r
fi
for t in git jq; do
  type -P "$t" >/dev/null || { echo "Install $t first, then run this again." >&2; exit 1; }
done

if ! command -v claude >/dev/null; then
  if on_windows; then script=install.ps1; else script=install.sh; fi
  if ask "Claude Code is not installed. Install it now with Anthropic's installer (https://claude.ai/$script)?"; then
    [ -z "$dry" ] || { echo "  and then everything else. Run this again once Claude Code is there, to see what."; exit 0; }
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
  change claude update || true
  hash -r
  if [ -z "$dry" ] && old_claude; then
    echo "Claude Code is still older than $min_claude. Until you update it, agents use older models." >&2
  fi
fi

# Before the first change, because adding a plugin changes this file too. Only when the crew is new
# here: later, the file already holds our part, and this would write over the copy without it.
if [ -s "$settings" ] && ! jq -e '.enabledPlugins | has("crew@agent-setup")' <"$settings" >/dev/null 2>&1; then
  change cp -p "$settings" "$settings.before-crew" || { echo "Could not make a copy of $settings, so nothing was changed." >&2; exit 1; }
fi

say "Installing the crew plugin"
stop() { echo "The crew plugin could not be installed, so the rest was not set up. Run this again to retry." >&2; exit 1; }
if claude plugin marketplace list --json | jq -e --arg p "$here" 'any(.[]; .name == "agent-setup" and ((.path // .source.path // "" | gsub("\\\\"; "/")) == $p))' >/dev/null; then
  change claude plugin marketplace update agent-setup || missed "Updating the list that the crew plugin comes from"
else
  change claude plugin marketplace add "$here" || stop
fi
if claude plugin list --json | jq -e 'any(.[]; .id == "crew@agent-setup")' >/dev/null; then
  change claude plugin update crew@agent-setup || missed "Updating the crew plugin"
else
  change claude plugin install crew@agent-setup || stop
fi

say "Installing Ponytail $ponytail_version"
# Held to the commit in versions.sh. Without that, it would follow its newest code, which nobody here has read.
source="DietrichGebert/ponytail@$ponytail_commit"
ref=$(claude plugin marketplace list --json | jq -r '.[] | select(.name == "ponytail") | .ref // "newest"') || ref=''
if ! command -v node >/dev/null; then
  missed+=("Ponytail, because it needs Node.js: https://nodejs.org")
  echo "Ponytail needs Node.js. Install it from https://nodejs.org, then run this again." >&2
else
  if [ -z "$ref" ]; then change claude plugin marketplace add "$source" || missed "Getting Ponytail"
  elif [ "$ref" != "$ponytail_commit" ]; then
    # The user may have added it without us, or want the newest.
    if ask "Ponytail is set to follow \"$ref\". Hold it to $ponytail_version, the version that this setup was tested with?"; then
      edit_settings 'if .extraKnownMarketplaces.ponytail then .extraKnownMarketplaces.ponytail.source.ref = $commit else . end' "hold Ponytail to commit $ponytail_commit"
      change claude plugin marketplace add "$source" || missed "Holding Ponytail to $ponytail_version"
    else echo "Ponytail follows \"$ref\", and can change without you noticing. To hold it to $ponytail_version, run this with --yes." >&2; fi
  fi
  if has_plugin ponytail@ponytail; then change claude plugin update ponytail@ponytail || missed "Updating Ponytail"
  # Its task board writes a file after every turn, which nobody asked for.
  else change claude plugin install ponytail@ponytail --config ledger=false || missed "Installing Ponytail"; fi
fi
if [ -n "$dry" ] || has_plugin ponytail@ponytail; then
  edit_settings '.env.PONYTAIL_SUBAGENT_MATCHER //= $v' "set PONYTAIL_SUBAGENT_MATCHER, so that Ponytail leaves the scout, runner and tester alone"
fi

say "Linking the crew command into $bindir"
[ -n "$dry" ] || mkdir -p "$bindir"
if [ -e "$bindir/crew" ] && [ ! -L "$bindir/crew" ] && ! grep -qs '^# Written by agent-setup$' "$bindir/crew"; then
  echo "$bindir/crew already exists and is not ours, so it was left alone." >&2
elif on_windows; then
  if [ -n "$dry" ]; then echo "  would write $bindir/crew and crew.cmd"; else write_launchers; fi
else
  change ln -sfn "$here/plugins/crew/bin/crew" "$bindir/crew"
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
  elif command -v brew >/dev/null; then say "Installing cmux"; change brew install --cask cmux || missed "Installing cmux"
  else missed+=("cmux, because Homebrew was not found: https://cmux.com"); fi
fi

if [ -n "$graphify" ]; then
  # The package really is spelled with two y's. Only the command is needed:
  # "graphify install" would also edit your CLAUDE.md.
  if command -v graphify >/dev/null; then echo "graphify is already installed."
  elif command -v uv >/dev/null; then
    say "Installing graphify $graphify_version"
    change uv tool install --exclude-newer "$graphify_day" "graphifyy==$graphify_version" || missed "Installing graphify"
  elif command -v pipx >/dev/null; then say "Installing graphify $graphify_version"; change pipx install "graphifyy==$graphify_version" || missed "Installing graphify"
  else missed+=("graphify, because it needs uv: https://docs.astral.sh/uv"); fi
fi

if [ -n "$browser" ]; then
  if command -v playwright-cli >/dev/null; then echo "playwright-cli is already installed."
  elif command -v npm >/dev/null; then
    say "Installing playwright-cli $playwright_version"
    if change npm install -g "@playwright/cli@$playwright_version"; then
      # It uses Google Chrome when that is installed, and otherwise needs a browser of its own.
      [ -d "/Applications/Google Chrome.app" ] || [ -e "${PROGRAMFILES:-}/Google/Chrome/Application/chrome.exe" ] || command -v google-chrome >/dev/null ||
        change playwright-cli install-browser chromium || missed "Installing a browser for playwright-cli"
    else missed "Installing playwright-cli"; fi
  else missed+=("playwright-cli, because it needs Node.js: https://nodejs.org"); fi
fi

if [ -n "$dry" ]; then say "Nothing was changed."; exit; fi

say "Checking"
"$here/plugins/crew/bin/crew" doctor || true

if [ "${#missed[@]}" -gt 0 ]; then
  say "The crew works, but this did not:"
  printf '  %s\n' "${missed[@]}"
  echo "The reason is further up. Run this again with the same options to retry."
fi

cat <<'EOF'

Ready. In any project:

  claude                      start working (new sessions have the crew)
  /crew:onboard               once per repo: finds the checks, turns on the gate
  /crew:build <task>          plan, write, test and review a change
  /crew:ship                  commit it and open a pull request
  crew run <name> "<task>"    start another agent alongside
EOF
