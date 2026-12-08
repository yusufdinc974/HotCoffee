#!/usr/bin/env bash
# Installs the rice for the current user. Safe to run again.
#
#   ./install.sh                 ask for the keyboard layout
#   ./install.sh --layout tr     set it without asking
#
# Nothing system-wide is changed and no packages are installed here.
# Existing files are copied to a backup folder before being replaced.
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=brand.conf
source "$REPO/brand.conf"

CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}"
BACKUP="$HOME/.local/share/$RICE_ID/backups/$(date +%Y%m%d-%H%M%S)"
LAYOUT="" VARIANT=""

while [[ $# -gt 0 ]]; do
    case "$1" in
        --layout)  LAYOUT="$2"; shift 2 ;;
        --variant) VARIANT="$2"; shift 2 ;;
        *) echo "Unknown option: $1" >&2; exit 1 ;;
    esac
done

backup() { # copy a file or folder aside before we touch it
    local target="$1"
    if [[ -e "$target" || -L "$target" ]]; then
        mkdir -p "$BACKUP"
        cp -a "$target" "$BACKUP/"
        echo "  backed up $target -> $BACKUP/"
    fi
}

echo "Installing $RICE_NAME from $REPO"

# 1. Keyboard layout
if [[ -z "$LAYOUT" ]]; then
    current="$(localectl status 2>/dev/null | awk -F': *' '/X11 Layout/ {print $2}')"
    current="${current:-us}"
    if [[ -t 0 ]]; then
        read -rp "Keyboard layout (us, tr, de, ...) [$current]: " LAYOUT
        read -rp "Variant (empty for default, e.g. f for Turkish F) []: " VARIANT
    fi
    LAYOUT="${LAYOUT:-$current}"
fi

# 2. Settings (kept if they already exist; only the keyboard is updated)
mkdir -p "$CONFIG/$RICE_ID"
python3 - "$CONFIG/$RICE_ID/settings.json" "$LAYOUT" "$VARIANT" <<'PY'
import json, sys, pathlib
path, layout, variant = pathlib.Path(sys.argv[1]), sys.argv[2], sys.argv[3]
try:
    settings = json.loads(path.read_text())
except (OSError, ValueError):
    settings = {"theme": "lavender-haze"}
settings["keyboard"] = {"layout": layout, "variant": variant}
settings.setdefault("setup", {})["keyboard"] = {"layout": layout, "variant": variant}   # what "reset" returns to
path.write_text(json.dumps(settings, indent=2) + "\n")
PY
echo "  keyboard layout: $LAYOUT ${VARIANT:+($VARIANT)}"

# 3. Command line tool on PATH
# HOTCOFFEE_NO_LINK=1 leaves the command on PATH alone (used by sandboxed previews)
if [ -z "${HOTCOFFEE_NO_LINK:-}" ]; then
  mkdir -p "$HOME/.local/bin"
  ln -sfn "$REPO/bin/rice" "$HOME/.local/bin/$RICE_ID"
fi

# 4. Hyprland: a small entry file that points at this repo
mkdir -p "$CONFIG/hypr"
ENTRY="$CONFIG/hypr/hyprland.lua"
if ! grep -qs "rice-entry:$RICE_ID" "$ENTRY"; then
    backup "$ENTRY"
    backup "$CONFIG/hypr/hyprland.conf"
fi
cat > "$ENTRY" <<LUA
-- rice-entry:$RICE_ID  (written by $RICE_NAME's install.sh)
-- The real configuration lives in $REPO/hypr.
-- Your own tweaks go in ~/.config/hypr/user.lua, which is loaded last.
RICE_ID = "$RICE_ID"
package.path = "$REPO/?.lua;" .. package.path
for name in pairs(package.loaded) do
    if name:match("^hypr%.") then package.loaded[name] = nil end
end
require("hypr.init")
pcall(dofile, os.getenv("HOME") .. "/.config/hypr/user.lua")
LUA

# 5. Kitty: include the generated colours
mkdir -p "$CONFIG/kitty"
KITTY="$CONFIG/kitty/kitty.conf"
INCLUDE="include ${XDG_STATE_HOME:-$HOME/.local/state}/$RICE_ID/kitty.conf"
if ! grep -qsF "$INCLUDE" "$KITTY"; then
    backup "$KITTY"
    printf '\n# %s theme colours\n%s\n' "$RICE_NAME" "$INCLUDE" >> "$KITTY"
fi

# 6. Generate the files Hyprland and kitty read
"$REPO/bin/rice" apply >/dev/null

echo "Done. Log out and pick \"Hyprland\" on the login screen (GNOME stays available there)."
