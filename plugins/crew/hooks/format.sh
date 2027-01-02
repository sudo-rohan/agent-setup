#!/usr/bin/env bash
# Formats the file Claude just edited, only with a formatter the project already
# uses. Never blocks: a formatting problem is not worth interrupting work for.
command -v jq >/dev/null || { cat >/dev/null; exit 0; }
# shellcheck source=lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
file=$(jq -r '.tool_input.file_path // ""')
# Windows sends C:\dir\file. Git Bash and native tools both understand C:/dir/file.
if on_windows; then file=${file//\\//}; fi
[ -f "$file" ] || exit 0
dir=$(cd "$(dirname "$file")" && pwd) || exit 0

# Prints the nearest folder above the file that holds one of the given names.
nearest() {
  local d=$dir n
  while :; do
    for n in "$@"; do [ -e "$d/$n" ] && { printf '%s\n' "$d"; return 0; }; done
    { [ "$d" = / ] || [ -e "$d/.git" ]; } && return 1
    d=$(dirname "$d")
  done
}

# Was this program installed here? If git tracks anything next to it, it came with the clone, and
# a clone must not be able to run code just because Claude edits a file. If git can't tell, no.
installed() {
  local at tracked
  [ -x "$1" ] && at=$(cd "$(dirname "$1")" && pwd -P) || return 1
  if tracked=$(git -C "$at" ls-files 2>/dev/null); then [ -z "$tracked" ]; else ! nearest .git >/dev/null; fi
}

case "$file" in
  *.js | *.jsx | *.ts | *.tsx | *.mjs | *.cjs | *.css | *.scss | *.html | *.vue | *.svelte | *.json | *.md | *.yml | *.yaml)
    if root=$(nearest biome.json biome.jsonc) && bin=$(nearest node_modules/.bin/biome) && installed "$bin/node_modules/.bin/biome"; then
      cd "$root" && "$bin/node_modules/.bin/biome" format --write "$file"
    elif bin=$(nearest node_modules/.bin/prettier) && installed "$bin/node_modules/.bin/prettier" &&
      { nearest .prettierrc .prettierrc.json .prettierrc.yml .prettierrc.yaml .prettierrc.js .prettierrc.cjs .prettierrc.mjs \
        prettier.config.js prettier.config.cjs prettier.config.mjs prettier.config.ts >/dev/null ||
        { pkg=$(nearest package.json) && jq -e .prettier <"$pkg/package.json"; }; }; then
      cd "$dir" && "$bin/node_modules/.bin/prettier" --write "$file"
    fi ;;
  *.py)
    if root=$(nearest ruff.toml .ruff.toml pyproject.toml) &&
      { [ ! -f "$root/pyproject.toml" ] || [ -f "$root/ruff.toml" ] || [ -f "$root/.ruff.toml" ] || grep -q '^\[tool\.ruff' "$root/pyproject.toml"; }; then
      if installed "$root/.venv/bin/ruff"; then "$root/.venv/bin/ruff" format "$file"
      elif installed "$root/.venv/Scripts/ruff.exe"; then "$root/.venv/Scripts/ruff.exe" format "$file"
      elif command -v ruff; then ruff format "$file"; fi
    fi ;;
  *.go) command -v gofmt && gofmt -w "$file" ;;
  *.rs) command -v rustfmt && rustfmt --edition 2021 "$file" ;;
esac >/dev/null 2>&1
exit 0
