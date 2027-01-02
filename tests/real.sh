#!/usr/bin/env bash
# Installs, upgrades and removes the crew with the real Claude Code, in a folder of its own, so your
# own settings are never touched. Starts no sessions and needs no account. Goes online for Ponytail.
#
#   bash tests/real.sh               new, again and removed. And an upgrade from 0.9.0
#   bash tests/real.sh <commit>      the upgrade from that commit instead
#   CLAUDE=/path/to/claude bash tests/real.sh      with another version of Claude Code
set -uo pipefail
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
old=${1:-15d7c4b} # 0.9.0
tmp=$(cd "$(mktemp -d)" && pwd -P)
trap 'rm -rf "$tmp"' EXIT
# shellcheck source=lib.sh
. "$root/plugins/crew/hooks/lib.sh"
# shellcheck source=../versions.sh
. "$root/plugins/crew/versions.sh"
if on_windows; then tmp=$(cygpath -ml "$tmp"); fi
if [ -n "${CLAUDE:-}" ]; then PATH="$(cd "$(dirname "$CLAUDE")" && pwd):$PATH"; export PATH; fi
git -C "$root" rev-parse -q --verify "$old^{commit}" >/dev/null || { echo "This copy of the repo doesn't have $old. Get its history first: git fetch --unshallow" >&2; exit 1; }
echo "# Claude Code $(claude --version)"

# Get Ponytail once, and let git find that copy each time Claude Code asks GitHub for it.
git clone -q --bare https://github.com/DietrichGebert/ponytail.git "$tmp/ponytail.git" || { echo "Could not get Ponytail from GitHub" >&2; exit 1; }
git -C "$tmp/ponytail.git" config uploadpack.allowAnySHA1InWant true
copy="file:///${tmp#/}/ponytail.git" # on Windows, $tmp starts with C:/
export GIT_CONFIG_COUNT=2 GIT_CONFIG_KEY_0="url.$copy.insteadOf" GIT_CONFIG_VALUE_0=https://github.com/DietrichGebert/ponytail.git
export GIT_CONFIG_KEY_1="url.$copy.insteadOf" GIT_CONFIG_VALUE_1=git@github.com:DietrichGebert/ponytail.git

is() { if [ "$2" = "$3" ]; then echo "ok   $1"; else printf 'FAIL %s\n  expected: %s\n  actual:   %s\n' "$1" "$2" "$3"; fi; }
mine='{"theme":"dark","env":{"A":"1"}}'

# In each part, "$at" is where the setup lives, and the rest is where it may write.
begin() {
  at="$tmp/$1/agent-setup"
  export CLAUDE_CONFIG_DIR="$tmp/$1/config" CREW_BIN_DIR="$tmp/$1/bin" # lets claude keep its hands off yours
  mkdir -p "$CLAUDE_CONFIG_DIR"
  echo "$mine" >"$CLAUDE_CONFIG_DIR/settings.json"
}
current() { rm -rf "$at"; mkdir -p "$at"; cp -R "$root/install.sh" "$root/.claude-plugin" "$root/plugins" "$at"; }
inst() { bash "$at/install.sh" "$@" </dev/null >"$tmp/$part.log" 2>&1; }
conf() { jq -c "$1" <"$CLAUDE_CONFIG_DIR/settings.json"; }
plugins() { claude plugin list --json | jq -c "[.[] | select(.scope == \"user\" and (.id | test(\"^(crew|ponytail)@\"))) | [.id, .version, .enabled]] | sort"; }
version=$(jq -r .version <"$root/plugins/crew/.claude-plugin/plugin.json")
both="[[\"crew@agent-setup\",\"$version\",true],[\"ponytail@ponytail\",\"$ponytail_version\",true]]"

new() {
  begin new; current
  inst --dry-run; is "a dry run changes nothing" "$mine" "$(cat "$CLAUDE_CONFIG_DIR/settings.json")"
  inst; is "a new install ends well" 0 $?
  is "both plugins are there and on" "$both" "$(plugins)"
  is "Ponytail is held to its commit" "\"$ponytail_commit\"" "$(conf .extraKnownMarketplaces.ponytail.source.ref)"
  is "the copy of the settings is the one from before" "$mine" "$(cat "$CLAUDE_CONFIG_DIR/settings.json.before-crew")"
  is "crew starts" 0 "$("$CREW_BIN_DIR/crew" help >/dev/null 2>&1; echo $?)"
  cp "$CLAUDE_CONFIG_DIR/settings.json" "$tmp/once"
  inst; is "installing again changes no settings" "$(cat "$tmp/once")" "$(cat "$CLAUDE_CONFIG_DIR/settings.json")"
  inst --uninstall --yes; is "removing it ends well" 0 $?
  is "no plugin is left" "[]" "$(plugins)"
  is "nor the crew command" "" "$(ls "$CREW_BIN_DIR")"
  is "your own settings are" '["dark",{"A":"1"}]' "$(conf '[.theme,.env]')"
  # Claude Code leaves empty lists behind, and Ponytail's entry, which is where it can be installed from.
  is "and nothing else that does something" "[]" "$(conf '[.enabledPlugins // {} | to_entries[] | select(.value)]')"
}
upgrade() {
  begin upgrade
  mkdir -p "$at"; git -C "$root" archive "$old" | tar -x -C "$at"
  inst; is "an older version installs ($old)" 0 $?
  current; inst --yes; is "upgrading ends well" 0 $?
  is "both plugins are the new ones" "$both" "$(plugins)"
  is "Ponytail is held to its commit from now on" "\"$ponytail_commit\"" "$(conf .extraKnownMarketplaces.ponytail.source.ref)"
  is "your own settings are still there" '["dark","1"]' "$(conf '[.theme,.env.A]')"
  inst --uninstall; is "removing it ends well" 0 $?
  is "only Ponytail is left" "[[\"ponytail@ponytail\",\"$ponytail_version\",true]]" "$(plugins)"
}
for part in new upgrade; do { "$part" >"$tmp/$part.out" 2>&1; } & done
wait
cat "$tmp/new.out" "$tmp/upgrade.out"
if grep -q '^FAIL' "$tmp"/*.out || [ "$(grep -hc '^ok' "$tmp/new.out")" -lt 12 ]; then
  for part in new upgrade; do echo "--- the last output of the installer ($part)"; tail -n 30 "$tmp/$part.log"; done
  exit 1
fi
