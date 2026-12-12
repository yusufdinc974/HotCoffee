"""The HotCoffee login screen: a Quickshell greeter for greetd, shown in cage.

greetd runs greeters as its own `greeter` user, who cannot read your home
folder. So the greeter lives in a folder of its own that you own and greetd
can read (DIR below): a copy of greeter/ plus the few shell files it reuses,
your theme's colours and a copy of your wallpaper. `sync` refreshes it, and
runs by itself on every theme or wallpaper change once the folder exists.

Nothing here changes how you log in. Switching from GDM to greetd is a
command you run yourself (`hotcoffee greeter enable` prints it), after
trying the greeter on a spare console first (`hotcoffee greeter test`).
"""
import json
import os
import shutil
from pathlib import Path

DIR = Path(os.environ.get("HOTCOFFEE_GREETER_DIR", "/var/lib/hotcoffee-greeter"))
SHARED = {   # repo file -> where it goes in the greeter's shell folder
    "shell/services/Theme.qml": "services/Theme.qml",
    "shell/retro/Box.qml": "retro/Box.qml",
    "shell/retro/Pattern.qml": "retro/Pattern.qml",
    "shell/retro/Stripes.qml": "retro/Stripes.qml",
    "shell/lock/LockPanel.qml": "LockPanel.qml",
    "greeter/shell.qml": "shell.qml",
    "greeter/Greeter.qml": "Greeter.qml",
}
OK_FILE = "hotcoffee-greeter-ok"

# Started by greetd as the greeter user. If the greeter has not shown itself
# within 20 seconds (a broken install, a missing package), a plain text login
# takes over, so you can always log in.
START = r"""#!/bin/sh
# HotCoffee login screen, started by greetd. Made by `hotcoffee greeter sync`.
DIR=$(dirname "$(readlink -f "$0")")
export XDG_STATE_HOME="$DIR/state" HOTCOFFEE_GREETER_DIR="$DIR"
export XKB_DEFAULT_LAYOUT="%(layout)s" QT_QPA_PLATFORM=wayland
OK="${XDG_RUNTIME_DIR:-/tmp}/%(ok)s"
rm -f "$OK"
fallback() { exec agreety --cmd "%(fallback)s"; }
command -v cage >/dev/null && command -v qs >/dev/null || fallback
cage -s -- qs -p "$DIR/shell" &
PID=$!
i=0
while [ $i -lt 20 ] && [ ! -e "$OK" ] && kill -0 $PID 2>/dev/null; do sleep 1; i=$((i + 1)); done
if [ ! -e "$OK" ]; then
    kill $PID 2>/dev/null
    fallback
fi
wait $PID
"""

GREETD = """# HotCoffee login screen for greetd. Made by `hotcoffee greeter sync`.
[terminal]
vt = %(vt)s

[default_session]
command = "%(dir)s/start"
user = "greeter"
"""


def layout(settings):
    lay = str((settings.get("keyboard") or {}).get("layout") or "us").split(",")[0].strip()
    return lay or "us"


def ready():
    """The folder exists and is ours to write."""
    return DIR.is_dir() and os.access(DIR, os.W_OK)


def sync(repo, settings, theme_state, wallpaper=None):
    """Copy the greeter, the theme and the wallpaper into DIR. Returns what changed."""
    if not ready():
        raise RuntimeError("The greeter folder is not there yet. Run once:\n  sudo install -d -o %s -m 755 %s"
                           % (os.environ.get("USER", "you"), DIR))
    changed = []
    shell = DIR / "shell"
    for src, dst in SHARED.items():
        target = shell / dst
        target.parent.mkdir(parents=True, exist_ok=True)
        data = (Path(repo) / src).read_bytes()
        if not target.exists() or target.read_bytes() != data:
            target.write_bytes(data)
            changed.append(dst)
    # the theme, pointing at our own copy of the wallpaper
    pic = ""
    if wallpaper and Path(wallpaper).is_file():
        pic = "wallpaper" + Path(wallpaper).suffix.lower()
        dst = DIR / pic
        if not dst.exists() or dst.stat().st_size != Path(wallpaper).stat().st_size:
            for old in DIR.glob("wallpaper.*"):
                old.unlink()
            shutil.copyfile(wallpaper, dst)
            changed.append(pic)
    state = DIR / "state" / "hotcoffee"
    state.mkdir(parents=True, exist_ok=True)
    tokens = dict(theme_state, wallpaper=str(DIR / pic) if pic else "")
    write_if_new(state / "theme.json", json.dumps(tokens, indent=2) + "\n", changed)
    g = settings.get("greeter") or {}
    cfg = {"user": g.get("user") or os.environ.get("USER", ""), "session": g.get("session") or "hyprland",
           "hide_sessions": g.get("hide") or ["hyprland-uwsm"], "wallpaper": pic,
           "backdrop": g.get("backdrop") or (settings.get("lock") or {}).get("backdrop") or "wallpaper",
           "clock24h": (settings.get("bar") or {}).get("clock24h", True)}
    write_if_new(DIR / "greeter.json", json.dumps(cfg, indent=2) + "\n", changed)
    fallback = "start-hyprland" if shutil.which("start-hyprland") else "Hyprland"
    write_if_new(DIR / "start", START % {"layout": layout(settings), "ok": OK_FILE, "fallback": fallback}, changed)
    os.chmod(DIR / "start", 0o755)
    write_if_new(DIR / "greetd.toml", GREETD % {"vt": 1, "dir": DIR}, changed)
    write_if_new(DIR / "greetd-test.toml", GREETD % {"vt": 7, "dir": DIR}, changed)
    return changed


def write_if_new(path, text, changed):
    if not path.exists() or path.read_text() != text:
        path.write_text(text)
        changed.append(path.name)


def status():
    def enabled(unit):
        return Path("/etc/systemd/system/display-manager.service").resolve().name == unit + ".service"
    return {
        "folder": str(DIR), "folder_ready": ready(), "synced": (DIR / "shell" / "Greeter.qml").exists(),
        "greetd": bool(shutil.which("greetd")), "cage": bool(shutil.which("cage")), "agreety": bool(shutil.which("agreety")),
        "in_use": enabled("greetd"), "gdm_in_use": enabled("gdm"),
        "config_ours": "hotcoffee-greeter" in (read(Path("/etc/greetd/config.toml"))),
    }


def read(path):
    try:
        return path.read_text()
    except OSError:
        return ""


def steps(what):
    """The commands for you to run, in order, for: install | test | enable | disable."""
    user = os.environ.get("USER", "you")
    if what == "install":
        return ["sudo pacman -S --needed greetd cage",
                "sudo install -d -o %s -m 755 %s" % (user, DIR),
                "hotcoffee greeter sync"]
    if what == "test":
        return ["# 1. Press Ctrl + Alt + F3 and log in there with your name and password",
                "sudo greetd --config %s/greetd-test.toml" % DIR,
                "# 2. The login screen opens on console 7. Log in, look around, log out.",
                "# 3. Ctrl + Alt + F3 back, Ctrl + C stops the test. Ctrl + Alt + F1 (or F2) is your normal desktop."]
    if what == "enable":
        return ["sudo cp -n /etc/greetd/config.toml /etc/greetd/config.toml.before-hotcoffee",
                "sudo cp %s/greetd.toml /etc/greetd/config.toml" % DIR,
                "sudo systemctl disable gdm && sudo systemctl enable greetd",
                "# Takes effect at the next start. To go back: hotcoffee greeter disable"]
    if what == "disable":
        return ["sudo systemctl disable greetd && sudo systemctl enable gdm",
                "# GDM is back at the next start. From a console (Ctrl + Alt + F3) this works too."]
    raise ValueError(what)
