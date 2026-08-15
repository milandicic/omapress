#!/usr/bin/env bash

set -euo pipefail

project_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
plugin_id="milandicic.omapress"
plugin_dir="${XDG_CONFIG_HOME:-$HOME/.config}/omarchy/plugins/$plugin_id"
purge=false

case "${1:-}" in
  "") ;;
  --purge) purge=true ;;
  *) echo "Usage: $0 [--purge]" >&2; exit 1 ;;
esac

omarchy plugin disable "$plugin_id" >/dev/null 2>&1 || true

if [[ -L $plugin_dir && $(readlink -f "$plugin_dir") == "$project_root" ]]; then
  unlink "$plugin_dir"
fi
omarchy-shell shell rescanPlugins >/dev/null 2>&1 || true

"$project_root/bin/omapressctl" restore-theme

sudo rm -f -- /usr/lib/fcitx5/libomapress.so \
  /usr/share/fcitx5/addon/omapress.conf \
  /usr/bin/omapress-settings \
  /usr/share/applications/omapress-settings.desktop

if [[ $purge == true ]]; then
  config_file="${XDG_CONFIG_HOME:-$HOME/.config}/fcitx5/conf/omapress.conf"
  rm -f -- "$config_file"
fi
if systemctl --user cat fcitx5.service >/dev/null 2>&1; then
  systemctl --user restart fcitx5.service
else
  fcitx5 -r >/dev/null 2>&1 &
fi

echo "OmaPress development installation removed."
if [[ $purge == false ]]; then
  echo "User input settings were retained. Use --purge to remove them too."
fi
