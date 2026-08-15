#!/usr/bin/env bash

set -euo pipefail

project_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
manual_build="$project_root/build/manual"
compiler_bin="${CXX:-c++}"

mkdir -p "$manual_build"

# shellcheck disable=SC2046
"$compiler_bin" -std=c++20 -Wall -Wextra -fPIC -shared \
  "$project_root/src/character_map.cpp" \
  "$project_root/src/omapress.cpp" \
  "$project_root/src/selection_keys.cpp" \
  -o "$manual_build/libomapress.so" \
  $(pkg-config --cflags --libs Fcitx5Core Fcitx5Config)

"$compiler_bin" -std=c++20 -Wall -Wextra \
  -I"$project_root/src" \
  "$project_root/tests/character_map_test.cpp" \
  "$project_root/src/character_map.cpp" \
  "$project_root/src/selection_keys.cpp" \
  -o "$manual_build/character_map_test" \
  $(pkg-config --cflags --libs Fcitx5Core)

"$manual_build/character_map_test"
readelf -Ws "$manual_build/libomapress.so" | \
  grep 'fcitx_addon_factory_instance_omapress' >/dev/null

if grep -Eq 'EventWatcherPhase::Reserved(First|Last)' \
  "$project_root/src/omapress.cpp"; then
  echo "OmaPress addons must not register handlers in Fcitx reserved phases" >&2
  exit 1
fi

if grep -q 'setClientPreedit' "$project_root/src/omapress.cpp"; then
  echo "Pending OmaPress text must stay internal to avoid client preedit marks" >&2
  exit 1
fi

"$project_root/tests/ctl_test.sh"
"$project_root/tests/settings_launcher_test.sh"

if command -v desktop-file-validate >/dev/null; then
  desktop-file-validate "$project_root/data/omapress-settings.desktop"
fi

if command -v omarchy >/dev/null; then
  omarchy plugin validate "$project_root"
fi

echo "All available OmaPress checks passed"
