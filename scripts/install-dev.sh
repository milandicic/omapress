#!/usr/bin/env bash

set -euo pipefail

project_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
build_dir="$project_root/build/release"
plugin_id="milandicic.omapress"
plugin_dir="${XDG_CONFIG_HOME:-$HOME/.config}/omarchy/plugins/$plugin_id"

command -v cmake >/dev/null || {
  echo "CMake is required. Install the development tools first:" >&2
  echo "  omarchy pkg add cmake ninja" >&2
  exit 1
}

generator_args=()
if command -v ninja >/dev/null; then
  generator_args=(-G Ninja)
fi

cmake -S "$project_root" -B "$build_dir" \
  "${generator_args[@]}" \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX=/usr \
  -DBUILD_TESTING=ON
cmake --build "$build_dir"
ctest --test-dir "$build_dir" --output-on-failure

# The Fcitx addon is a native shared library and belongs in the system Fcitx
# addon path. This script is intended to be run in a visible terminal, so sudo
# can show its normal password prompt.
sudo cmake --install "$build_dir"

mkdir -p "$(dirname "$plugin_dir")"
if [[ -L $plugin_dir ]]; then
  existing_target=$(readlink -f "$plugin_dir")
  [[ $existing_target == "$project_root" ]] || {
    echo "$plugin_dir already points to $existing_target" >&2
    exit 1
  }
elif [[ -e $plugin_dir ]]; then
  echo "$plugin_dir already exists and is not the OmaPress development link" >&2
  exit 1
else
  ln -s "$project_root" "$plugin_dir"
fi

omarchy-shell shell rescanPlugins >/dev/null
omarchy plugin enable "$plugin_id"
"$project_root/bin/omapressctl" sync-current

if systemctl --user cat fcitx5.service >/dev/null 2>&1; then
  systemctl --user restart fcitx5.service
else
  fcitx5 -r >/dev/null 2>&1 &
fi

echo
echo "OmaPress development installation is ready."
echo "Open settings with:"
echo "  omarchy-shell shell summon $plugin_id '{}'"
