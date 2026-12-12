#!/usr/bin/env bash
# Installs the rice for the current user. Safe to run again.
#
#   ./install.sh                     a short wizard: keyboard, clock, theme, bar, agents, apps
#   ./install.sh --layout tr         asks nothing (also: --variant f --theme sakura
#                                    --bar-position left --bar-shape capsule --clock 12 --yes)
#   ./install.sh --dry-run           prints what would be written and changed, touches nothing
#
# Nothing system-wide is changed and no packages are installed here.
# Existing files are copied to a backup folder before being replaced.
# The work is done by setup/wizard.py; ./uninstall.sh undoes it.
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if ! command -v python3 >/dev/null 2>&1; then
    echo "Python 3 is needed. Install it yourself with: sudo pacman -S --needed python" >&2
    exit 1
fi
exec python3 -B "$REPO/setup/wizard.py" install "$@"
