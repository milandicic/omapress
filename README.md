# OmaPress

OmaPress brings macOS-style press-and-hold character selection to Omarchy.
Hold an eligible letter, choose a related character with the number keys or
arrow keys, and continue typing. The candidate popup follows the active
Omarchy colors, font, spacing, and corner rounding.

## Why it has two parts

The Fcitx addon owns key filtering, pending-key state, candidate selection,
and caret positioning. The Omarchy shell plugin owns settings and live appearance
synchronization. This avoids the surrounding-text deletion used by Fcitx's
stock long-press feature, which is unreliable in Chromium address bars.

Pending letters stay internal until key-up or the hold threshold. OmaPress
does not send client preedit text, so fast typing does not leave a transient
composition underline behind the caret.

## Current status

This repository is an early functional prototype. It includes:

- a deletion-free Fcitx module;
- lowercase and uppercase Latin character maps;
- switchable macOS-style number-below and compact inline candidate layouts;
- number, arrow, Space, Enter, Escape, and Backspace handling;
- password, sensitive-field, terminal, application-blocklist, and non-keyboard
  input-method safeguards;
- an Omarchy-native settings panel and background service;
- a character mapping editor with per-key enable, add, remove, and reorder
  controls;
- macOS Default, Western European, Central/South Slavic, and Nordic character
  presets, plus automatic Custom detection;
- application rules with an editable blocklist and a shortcut for the active
  application;
- Compact, Normal, and Large popup sizing that scales candidate text and
  spacing while preserving the active Omarchy theme;
- a live test page with a real input field and an immediate preview of the
  active delay, mapping order, number layout, size, and preset;
- versioned JSON export/import for settings and mappings, plus a confirmed
  reset to safe defaults;
- a generated Fcitx Classic UI theme with rounded PNG assets;
- development install/uninstall scripts and Arch packaging metadata.

The addon intentionally falls back to ordinary typing when a client does not
support preedit. It never tries to repair text by sending Backspace or deleting
surrounding content.

## Build requirements

- Fcitx 5 development headers
- CMake 3.21+
- Ninja (recommended)
- GCC or Clang with C++20 support
- ImageMagick for rounded theme assets

On Omarchy:

```bash
omarchy pkg add cmake ninja
```

## Development install

Run this in a visible terminal so `sudo` can ask before installing the Fcitx
shared library:

```bash
./scripts/install-dev.sh
```

The script builds the addon, installs it under `/usr`, links this checkout into
the user Omarchy plugin directory, enables the plugin, synchronizes the current
theme, and restarts Fcitx.

Open settings with:

```bash
omapress-settings
```

The installed desktop entry also makes **OmaPress Settings** available in the
application launcher. During development, before the command is installed, use
`./bin/omapress-settings` from the checkout.

For an optional keyboard shortcut, first check your current bindings with
`omarchy menu keybindings --print`, then add a free combination to
`~/.config/hypr/bindings.lua`. For example, if `SUPER + ALT + O` is free on
your system:

```lua
o.bind("SUPER + ALT + O", "OmaPress settings", "omapress-settings")
```

Hyprland reloads the Lua configuration automatically. Confirm the change with
`hyprctl reload` followed by `hyprctl configerrors`.

Remove the development installation while retaining user settings:

```bash
./scripts/uninstall-dev.sh
```

Pass `--purge` to also remove OmaPress's Fcitx configuration and generated
theme.

## Configuration

OmaPress stores its input settings in:

```text
~/.config/fcitx5/conf/omapress.conf
```

The generated appearance lives in:

```text
~/.local/share/fcitx5/themes/omapress/
```

The Omarchy service updates that theme whenever its live `Color` or `Style`
tokens change.

## Test

The checks that work with the development headers already installed on
Omarchy can be run without CMake:

```bash
./tests/run.sh
```

After installing CMake and Ninja:

```bash
cmake -S . -B build -G Ninja -DBUILD_TESTING=ON
cmake --build build
ctest --test-dir build --output-on-failure
./tests/ctl_test.sh
omarchy plugin validate .
```

## License

MIT
