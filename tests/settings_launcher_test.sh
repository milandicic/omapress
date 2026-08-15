#!/usr/bin/env bash

set -euo pipefail

project_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
test_root=$(mktemp -d)

cleanup() {
  [[ -n ${test_root:-} && -d $test_root ]] && rm -rf -- "$test_root"
}
trap cleanup EXIT

fake_shell="$test_root/omarchy-shell"
printf '%s\n' \
  '#!/usr/bin/env bash' \
  'printf "%s\n" "$@"' >"$fake_shell"
chmod +x "$fake_shell"

output=$(OMAPRESS_SHELL_BIN="$fake_shell" \
  "$project_root/bin/omapress-settings")
expected=$'shell\nsummon\nmilandicic.omapress\n{}'
[[ $output == "$expected" ]]

"$project_root/bin/omapress-settings" --help | \
  grep -q '^Usage: omapress-settings$'

if "$project_root/bin/omapress-settings" unexpected >/dev/null 2>&1; then
  echo "launcher must reject unexpected arguments" >&2
  exit 1
fi

if OMAPRESS_SHELL_BIN="$test_root/missing-shell" \
   "$project_root/bin/omapress-settings" >/dev/null 2>&1; then
  echo "launcher must report a missing Omarchy shell" >&2
  exit 1
fi

echo "omapress-settings launcher tests passed"
