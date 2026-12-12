#!/usr/bin/env bash
# Removes what install.sh set up for the current user and puts the backups back.
#
#   ./uninstall.sh              remove the command, the Hyprland entry file and the kitty include
#   ./uninstall.sh --dry-run    only print what would be removed and restored
#   ./uninstall.sh --purge      also remove your settings, generated files and wallpapers
#
# The repo folder, your backups and any installed packages are left alone.
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
exec python3 -B "$REPO/setup/wizard.py" uninstall "$@"
