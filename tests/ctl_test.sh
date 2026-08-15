#!/usr/bin/env bash

set -euo pipefail

project_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
test_root=$(mktemp -d)

cleanup() {
  [[ -n ${test_root:-} && -d $test_root ]] && rm -rf -- "$test_root"
}
trap cleanup EXIT

export OMAPRESS_CONFIG_HOME="$test_root/config"
export OMAPRESS_DATA_HOME="$test_root/data"
export OMAPRESS_STATE_HOME="$test_root/state"
export OMAPRESS_SKIP_RELOAD=1

ctl="$project_root/bin/omapressctl"

jq -e '.numbersBelow == true' < <("$ctl" status --json) >/dev/null

"$ctl" set enabled false
"$ctl" set hold-delay 420
"$ctl" set numbers-below false
"$ctl" set allow-terminals true

config_file="$OMAPRESS_CONFIG_HOME/fcitx5/conf/omapress.conf"
grep -qx 'Enabled=False' "$config_file"
grep -qx 'HoldDelay=420' "$config_file"
grep -qx 'NumbersBelow=False' "$config_file"
grep -qx 'AllowTerminals=True' "$config_file"

"$ctl" sync-theme \
  --background '#1a1b26' --foreground '#a9b1d6' \
  --accent '#7aa2f7' --border '#7aa2f7' --radius 10 \
  --font 'JetBrainsMono Nerd Font' --font-size 12 --padding 8

theme_dir="$OMAPRESS_DATA_HOME/fcitx5/themes/omapress"
test -s "$theme_dir/theme.conf"
test -s "$theme_dir/panel.png"
test -s "$theme_dir/highlight.png"
grep -qx 'Theme=omapress' "$OMAPRESS_CONFIG_HOME/fcitx5/conf/classicui.conf"
grep -qx 'Font=JetBrainsMono Nerd Font 12' \
  "$OMAPRESS_CONFIG_HOME/fcitx5/conf/classicui.conf"

status=$("$ctl" status --json)
jq -e '.enabled == false and .holdDelay == 420 and
       .numbersBelow == false and .allowTerminals == true and
       .themeReady == true' <<<"$status" >/dev/null

"$ctl" restore-theme
grep -qx 'Theme=default' "$OMAPRESS_CONFIG_HOME/fcitx5/conf/classicui.conf"
test ! -e "$theme_dir/theme.conf"

echo "omapressctl tests passed"
