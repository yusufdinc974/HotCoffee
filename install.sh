#!/usr/bin/env bash
# Installs HotCoffee for the current user. Safe to run again.
#
#   ./install.sh                 opens the installer: Default (HotCoffee as it ships) or Custom,
#                                then a page listing every package, app and wallpaper and where
#                                each one comes from, before anything happens. Keys only.
#   ./install.sh --dry-run       the same, but nothing is installed or written
#   ./install.sh --default       asks nothing: the Default setup (keyboard and screen detected)
#   ./install.sh --layout tr     asks nothing, only writes what you give (also: --variant f
#                                --theme sakura --bar-position left --bar-shape capsule --clock 12
#                                --apps spotify,vscode --wallpapers all --packages --yes)
#
# Packages come from Arch's own repositories through one `sudo pacman`, which asks for
# your password in this terminal. Everything else goes into your home folder; files you
# already have are copied to a backup folder first. ./uninstall.sh undoes it.
# The work is done by setup/wizard.py.
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [ "$(id -u)" -eq 0 ]; then
    echo "Run this as yourself, not as root: it sets HotCoffee up in your own home folder," >&2
    echo "and asks for your password only for the packages." >&2
    exit 1
fi
if ! command -v python3 >/dev/null 2>&1; then
    echo "The installer is written in Python, which is not installed yet."
    if command -v pacman >/dev/null 2>&1 && [ -t 0 ]; then
        read -r -p "Install it now with: sudo pacman -S --needed python ? [Y/n] " answer
        case "${answer:-y}" in
            [Yy]*) sudo pacman -S --needed python ;;
            *) exit 1 ;;
        esac
    else
        echo "Install it yourself with: sudo pacman -S --needed python" >&2
        exit 1
    fi
fi
exec python3 -B "$REPO/setup/wizard.py" install "$@"
