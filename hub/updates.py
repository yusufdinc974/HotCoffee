"""Update checks: system packages, Flatpak apps, HotCoffee itself, and
whether the laptop needs a restart to finish an update.

Packages are checked the safe way (`checkupdates` from pacman-contrib: a
copy of the package database is refreshed in a temporary folder, the real
one is never touched). Without pacman-contrib the same is done here with
fakeroot. Nothing is ever installed by a check; updating opens a terminal
where you type your password.
"""
import json
import os
import re
import shutil
import subprocess
import tempfile
import time
from pathlib import Path

LINE = re.compile(r"^(\S+) (\S+) -> (\S+)")


def run(cmd, timeout=180, cwd=None, env=None):
    try:
        p = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout, cwd=cwd, env=env)
    except (OSError, subprocess.TimeoutExpired) as e:
        return 1, "", str(e)
    return p.returncode, p.stdout, p.stderr


def parse(text):
    out = []
    for line in text.splitlines():
        m = LINE.match(line.strip())
        if m:
            out.append({"name": m.group(1), "old": m.group(2), "new": m.group(3)})
    return out


def pacman_updates():
    """[{name, old, new}], and how it was checked."""
    if shutil.which("checkupdates"):
        code, out, err = run(["checkupdates", "--nocolor"])
        # 2 means "no updates"; 1 is a failure (offline, mirror down)
        if code in (0, 2):
            return parse(out), "checkupdates", ""
        return [], "checkupdates", (err.strip().splitlines() or ["check failed"])[-1]
    if shutil.which("fakeroot") and shutil.which("pacman"):
        with tempfile.TemporaryDirectory(prefix="hotcoffee-db-") as db:
            local = Path("/var/lib/pacman/local")
            os.symlink(local, Path(db) / "local")
            code, _, err = run(["fakeroot", "--", "pacman", "-Sy", "--disable-sandbox", "--dbpath", db, "--logfile", "/dev/null"], timeout=300)
            if code != 0:
                return [], "fakeroot", (err.strip().splitlines() or ["check failed"])[-1]
            code, out, _ = run(["pacman", "-Qu", "--dbpath", db])
            return parse(out), "fakeroot", ""
    return [], "none", "Install pacman-contrib to check for updates: sudo pacman -S pacman-contrib"


def flatpak_updates():
    if not shutil.which("flatpak"):
        return []
    code, out, _ = run(["flatpak", "remote-ls", "--updates", "--columns=application,version"], timeout=120)
    if code != 0:
        return []
    return [{"name": l.split("\t")[0], "old": "", "new": (l.split("\t") + [""])[1]} for l in out.splitlines() if l.strip()]


def hotcoffee_updates(repo):
    """New commits on origin/main that this checkout does not have (fetched, never merged)."""
    if not (Path(repo) / ".git").exists():
        return {"behind": 0}
    env = dict(os.environ, GIT_TERMINAL_PROMPT="0")
    code, _, err = run(["git", "fetch", "--quiet", "origin", "main"], timeout=60, cwd=repo, env=env)
    if code != 0:
        return {"behind": 0, "error": (err.strip().splitlines() or ["fetch failed"])[-1]}
    _, branch, _ = run(["git", "rev-parse", "--abbrev-ref", "HEAD"], cwd=repo)
    _, behind, _ = run(["git", "rev-list", "--count", "HEAD..origin/main"], cwd=repo)
    _, dirty, _ = run(["git", "status", "--porcelain", "--untracked-files=no"], cwd=repo)
    _, log, _ = run(["git", "log", "--format=%s", "-n", "8", "HEAD..origin/main"], cwd=repo)
    return {"behind": int(behind.strip() or 0), "branch": branch.strip(), "clean": dirty.strip() == "",
            "changes": [l for l in log.splitlines() if l.strip()]}


def app_updates():
    """Apps HotCoffee put in your home folder that have a newer version (Claude: Anthropic does not update it on Linux)."""
    try:
        from hub import apps, claudeapp
        return claudeapp.update_entry(apps.Places())
    except Exception:   # an update check must never fail because of one app
        return []


def reboot_needed():
    """After a kernel update the running kernel's modules are gone: new drivers
    (WireGuard, USB sticks...) cannot load until a restart."""
    return not Path("/usr/lib/modules", os.uname().release).is_dir()


def check(state_dir, repo, settings):
    pkgs, how, error = pacman_updates()
    data = {
        "checked": time.time(), "packages": pkgs, "how": how, "error": error,
        "flatpak": flatpak_updates() if (settings.get("updates") or {}).get("flatpak", True) else [],
        "hotcoffee": hotcoffee_updates(repo) if (settings.get("updates") or {}).get("self", True) else {"behind": 0},
        "apps": app_updates(),
        "reboot": reboot_needed(),
    }
    data["count"] = len(data["packages"]) + len(data["flatpak"]) + len(data["apps"])
    write(state_dir, data)
    return data


def write(state_dir, data):
    state_dir.mkdir(parents=True, exist_ok=True)
    tmp = state_dir / "updates.json.tmp"
    tmp.write_text(json.dumps(data, indent=1) + "\n")
    tmp.replace(state_dir / "updates.json")


def load(state_dir):
    try:
        return json.loads((state_dir / "updates.json").read_text())
    except (OSError, ValueError):
        return {}


def update_line(data, repo):
    """The one shell line a terminal runs to update everything that has updates."""
    parts = []
    if data.get("packages") or not data.get("checked"):
        parts.append("sudo pacman -Syu")
    if data.get("flatpak"):
        parts.append("flatpak update")
    for app in data.get("apps") or []:
        parts.append("hotcoffee apps install %s" % app["app"])
    hc = data.get("hotcoffee") or {}
    if hc.get("behind") and hc.get("branch") == "main" and hc.get("clean"):
        parts.append("git -C %s pull --ff-only && hotcoffee apply" % repo)
    parts.append("hotcoffee updates check >/dev/null")
    return "; ".join(parts) + "; echo; echo 'Done. Press Enter to close.'; read _"
