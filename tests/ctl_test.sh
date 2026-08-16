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
export OMAPRESS_ACTIVE_APPLICATION_JSON='{"id":"test.editor","name":"Test Editor"}'
export OMAPRESS_OPEN_APPLICATIONS_JSON='[
  {"class":"test.editor","title":"Test Editor","mapped":true},
  {"class":"test.editor","title":"Another Window","mapped":true},
  {"class":"org.quickshell","title":"OmaPress settings","mapped":true},
  {"class":"hidden.editor","title":"Hidden Editor","mapped":false}
]'

ctl="$project_root/bin/omapressctl"

jq -e '.numbersBelow == true and .popupSize == "normal"' \
  < <("$ctl" status --json) >/dev/null
jq -e '.mappings.e == ["è", "é", "ê", "ë", "ē", "ė", "ę", "ě", "ĕ"]' \
  < <("$ctl" mappings --json) >/dev/null
jq -e '.active == "macos-default" and
       ([.presets[].value] | index("western-european") != null)' \
  < <("$ctl" presets --json) >/dev/null
jq -e '.active.id == "test.editor" and .active.name == "Test Editor" and
       (.open | length) == 1 and .open[0].id == "test.editor" and
       (.blocklist | index("kitty") != null)' \
  < <("$ctl" applications --json) >/dev/null

"$ctl" set enabled false
"$ctl" set hold-delay 420
"$ctl" set numbers-below false
"$ctl" set allow-terminals true
"$ctl" set popup-size large

config_file="$OMAPRESS_CONFIG_HOME/fcitx5/conf/omapress.conf"
grep -qx 'Enabled=False' "$config_file"
grep -qx 'HoldDelay=420' "$config_file"
grep -qx 'NumbersBelow=False' "$config_file"
grep -qx 'AllowTerminals=True' "$config_file"
grep -qx 'PopupSize=Large' "$config_file"

if "$ctl" set popup-size enormous >/dev/null 2>&1; then
  echo "unsupported popup sizes must be rejected" >&2
  exit 1
fi

"$ctl" set mapping e '["ę", "é", "€"]' true
jq -e '.mappings.e == ["ę", "é", "€"] and (.disabled | index("e") | not)' \
  < <("$ctl" mappings --json) >/dev/null
grep -qx '\[CharacterMappings\]' "$config_file"

# Root settings must remain outside the vector-valued mapping section.
"$ctl" set hold-delay 430
grep -qx 'HoldDelay=430' "$config_file"
[[ $(awk '/^\[CharacterMappings\]$/ { exit } /^HoldDelay=/ { found = 1 }
          END { print found + 0 }' "$config_file") == 1 ]]

if "$ctl" set mapping e '["é", "é"]' true >/dev/null 2>&1; then
  echo "duplicate mapping candidates must be rejected" >&2
  exit 1
fi

"$ctl" set mapping e '["ę", "é", "€"]' false
jq -e '.mappings.e == ["ę", "é", "€"] and (.disabled | index("e") != null)' \
  < <("$ctl" mappings --json) >/dev/null
jq -e '.active == "custom"' < <("$ctl" presets --json) >/dev/null

"$ctl" apply-preset western-european
jq -e '.mappings.e == ["è", "é", "ê", "ë"] and
       .mappings.g == null and .disabled == []' \
  < <("$ctl" mappings --json) >/dev/null
jq -e '.active == "western-european"' \
  < <("$ctl" presets --json) >/dev/null

if "$ctl" apply-preset custom >/dev/null 2>&1; then
  echo "Custom must not be treated as an applyable preset" >&2
  exit 1
fi

"$ctl" set blocked-application test.editor true
jq -e '.blocklist | index("test.editor") != null' \
  < <("$ctl" applications --json) >/dev/null
grep -qx '\[Blocklist\]' "$config_file"

"$ctl" set blocked-application test.editor false
jq -e '.blocklist | index("test.editor") == null' \
  < <("$ctl" applications --json) >/dev/null

"$ctl" sync-theme \
  --background '#1a1b26' --foreground '#a9b1d6' \
  --accent '#7aa2f7' --border '#7aa2f7' --radius 10 \
  --font 'JetBrainsMono Nerd Font' --font-size 12 --padding 8

theme_dir="$OMAPRESS_DATA_HOME/fcitx5/themes/omapress"
test -s "$theme_dir/theme.conf"
test -s "$theme_dir/panel.png"
test -s "$theme_dir/highlight.png"
grep -qx 'Theme=omapress' "$OMAPRESS_CONFIG_HOME/fcitx5/conf/classicui.conf"
grep -qx 'Font=JetBrainsMono Nerd Font 16' \
  "$OMAPRESS_CONFIG_HOME/fcitx5/conf/classicui.conf"
grep -qx 'Top=12' "$theme_dir/theme.conf"
grep -qx 'Left=5' "$theme_dir/theme.conf"

status=$("$ctl" status --json)
jq -e '.enabled == false and .holdDelay == 430 and
       .numbersBelow == false and .allowTerminals == true and
       .popupSize == "large" and
       .themeReady == true' <<<"$status" >/dev/null

backup_file="$test_root/backup/omapress-settings.json"
"$ctl" export-settings "$backup_file" >/dev/null
[[ $(stat -c '%a' "$backup_file") == 600 ]]
jq -e '.schemaVersion == 1 and .settings.popupSize == "large" and
       .settings.holdDelay == 430 and
       .mappings.e == ["è", "é", "ê", "ë"]' "$backup_file" >/dev/null

if "$ctl" export-settings "$backup_file" >/dev/null 2>&1; then
  echo "export must not overwrite an existing backup" >&2
  exit 1
fi

"$ctl" set enabled true
"$ctl" set mapping e '["€"]' true
"$ctl" set blocked-application temporary.app true
"$ctl" import-settings "$backup_file"
jq -e '.enabled == false and .holdDelay == 430 and .popupSize == "large"' \
  < <("$ctl" status --json) >/dev/null
jq -e '.mappings.e == ["è", "é", "ê", "ë"]' \
  < <("$ctl" mappings --json) >/dev/null
jq -e '.blocklist | index("temporary.app") == null' \
  < <("$ctl" applications --json) >/dev/null

invalid_backup="$test_root/invalid-settings.json"
printf '{"schemaVersion":99}\n' >"$invalid_backup"
if "$ctl" import-settings "$invalid_backup" >/dev/null 2>&1; then
  echo "invalid settings imports must be rejected" >&2
  exit 1
fi

"$ctl" reset-settings
jq -e '.enabled == true and .holdDelay == 300 and
       .numbersBelow == true and .popupSize == "normal" and
       .allowTerminals == false' < <("$ctl" status --json) >/dev/null
jq -e '.mappings.e == ["è", "é", "ê", "ë", "ē", "ė", "ę", "ě", "ĕ"] and
       .disabled == []' < <("$ctl" mappings --json) >/dev/null
jq -e '.blocklist | index("kitty") != null' \
  < <("$ctl" applications --json) >/dev/null

"$ctl" restore-theme
grep -qx 'Theme=default' "$OMAPRESS_CONFIG_HOME/fcitx5/conf/classicui.conf"
test ! -e "$theme_dir/theme.conf"

echo "omapressctl tests passed"
