#!/usr/bin/env bash
# Shows what plugins/crew/versions.sh holds, and whether there is something newer. Changes nothing.
# To move to a newer version, see the top of that file.
set -uo pipefail
# shellcheck source=../versions.sh
. "$(dirname "${BASH_SOURCE[0]}")/../plugins/crew/versions.sh"
line() { printf '%-16s tested %-10s newest %-10s %s\n' "$1" "$2" "${3:-unknown}" "$([ -z "$3" ] || [ "$2" = "$3" ] || echo "<- look at what changed: $4")"; }
line ponytail "$ponytail_version" "$(git ls-remote --tags --refs https://github.com/DietrichGebert/ponytail 'v*' | sed 's|.*/v||' | sort -V | tail -n 1)" \
  "https://github.com/DietrichGebert/ponytail/compare/v$ponytail_version...main"
# A tag can be moved. If this one was, somebody should know.
at=$(git ls-remote https://github.com/DietrichGebert/ponytail "refs/tags/v$ponytail_version" "refs/tags/v$ponytail_version^{}" | tail -n 1 | cut -f1)
[ -z "$at" ] || [ "$at" = "$ponytail_commit" ] || echo "WARNING: v$ponytail_version of Ponytail is now another commit than the one that was read: $at"
line graphify "$graphify_version" "$(curl -fsS -m 20 https://pypi.org/pypi/graphifyy/json | jq -r .info.version)" https://pypi.org/project/graphifyy/#history
line playwright-cli "$playwright_version" "$(curl -fsS -m 20 https://registry.npmjs.org/@playwright%2fcli/latest | jq -r .version)" https://github.com/microsoft/playwright-cli/releases
