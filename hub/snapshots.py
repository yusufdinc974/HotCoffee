"""Workspace snapshots: save which windows are open on which workspace (and
where the floating ones sit), and bring that back later with one key.

A snapshot remembers, for each window, its app (class), title, workspace,
whether it floats with its place and size, and how to start it again: the
program's own command line, or for a terminal the folder it was in.
Restoring moves windows that are already open into place and starts the
missing ones on their workspace, without leaving the one you are on until
the end. Kept in snapshots.json in the config folder.
"""
import json
import os
import shlex
import time
from pathlib import Path

TERMINALS = {"kitty", "foot", "alacritty", "wezterm", "org.wezfurlong.wezterm", "ghostty",
             "com.mitchellh.ghostty", "xterm", "konsole", "org.gnome.terminal", "org.gnome.ptyxis",
             "org.gnome.console"}
SKIP_TITLES = ("HotCoffee ",)       # the shell's own windows open from their keys
SLOTS = 4


def is_terminal(cls):
    return (cls or "").lower() in TERMINALS


# ---------- reading what runs ----------

def cmdline(pid, proc="/proc"):
    try:
        raw = Path(proc, str(pid), "cmdline").read_bytes()
    except OSError:
        return []
    return [a.decode(errors="replace") for a in raw.split(b"\0") if a]


def children(pid, proc="/proc"):
    out = []
    for task in Path(proc, str(pid), "task").glob("*"):
        try:
            out += [int(c) for c in (task / "children").read_text().split()]
        except (OSError, ValueError):
            pass
    return out


def terminal_folder(pid, proc="/proc"):
    """The folder of the shell running inside a terminal window (its first child)."""
    for child in children(pid, proc):
        try:
            return os.readlink(Path(proc, str(child), "cwd"))
        except OSError:
            continue
    return ""


def keep(client):
    ws = (client.get("workspace") or {}).get("id", -1)
    title = client.get("title") or ""
    return client.get("mapped", True) and ws > 0 and not any(title.startswith(t) for t in SKIP_TITLES) \
        and bool(client.get("class"))


def describe(client, proc="/proc"):
    """One window, as a snapshot keeps it."""
    cls = client.get("class") or ""
    win = {"class": cls, "title": client.get("title") or "", "workspace": client["workspace"]["id"],
           "floating": bool(client.get("floating")), "at": list(client.get("at") or [0, 0]),
           "size": list(client.get("size") or [0, 0])}
    if is_terminal(cls):
        win["cwd"] = terminal_folder(client.get("pid", 0), proc)
    else:
        win["command"] = cmdline(client.get("pid", 0), proc)
    return win


def take(name, clients, focused_ws, proc="/proc", now=None):
    wins = [describe(c, proc) for c in sorted((c for c in clients if keep(c)),
                                              key=lambda c: (c["workspace"]["id"], c.get("focusHistoryID", 0) * -1))]
    return {"name": name, "saved": int(now or time.time()), "focus": focused_ws, "windows": wins}


# ---------- bringing one back ----------

def launch_command(win, terminal_command):
    if "cwd" in win:
        folder = win["cwd"] or str(Path.home())
        return terminal_command(f"cd {shlex.quote(folder)} && exec \"${{SHELL:-sh}}\"")
    return list(win.get("command") or [])


def plan(snapshot, clients, terminal_command, reuse=True):
    """[(action, ...)] to make the screen look like the snapshot:
    ("move", address, workspace, win) for a window already open,
    ("launch", command, workspace, win) for one that is missing."""
    free = [c for c in clients if keep(c)]
    wins = snapshot.get("windows", [])

    def same_app(c, win):
        if c.get("class") != win["class"]:
            return False
        # a terminal is only the same one if it is in the same folder
        return not is_terminal(win["class"]) or c.get("_cwd") == win.get("cwd")

    # windows with the same title first, then any other window of that app
    chosen, used = {}, set()
    if reuse:
        for exact in (True, False):
            for i, win in enumerate(wins):
                if i in chosen:
                    continue
                match = next((c for c in free if c["address"] not in used and same_app(c, win)
                              and (not exact or c.get("title") == win["title"])), None)
                if match:
                    chosen[i] = match["address"]
                    used.add(match["address"])
    steps = []
    for i, win in enumerate(wins):
        if i in chosen:
            steps.append(("move", chosen[i], win["workspace"], win))
        else:
            command = launch_command(win, terminal_command)
            if command:
                steps.append(("launch", command, win["workspace"], win))
    return steps


def lua_string(s):
    return '"' + str(s).replace("\\", "\\\\").replace('"', '\\"') + '"'


def dispatches(step):
    """The hyprctl dispatch lines for one step."""
    action, what, ws, win = step
    if action == "move":
        where = f'window = "address:{what}"'
        out = [f"hl.dsp.window.move({{ workspace = {int(ws)}, follow = false, {where} }})"]
        if win.get("floating"):
            out.append(f'hl.dsp.window.float({{ action = "enable", {where} }})')
            out.append(f"hl.dsp.window.resize({{ x = {int(win['size'][0])}, y = {int(win['size'][1])}, exact = true, {where} }})")
            out.append(f"hl.dsp.window.move({{ x = {int(win['at'][0])}, y = {int(win['at'][1])}, exact = true, {where} }})")
        return out
    rules = f'workspace = "{int(ws)} silent"' + (", float = true" if win.get("floating") else "")
    return [f"hl.dsp.exec_cmd({lua_string(shlex.join(what))}, {{ {rules} }})"]


# ---------- the file ----------

def path(config_dir):
    return Path(config_dir) / "snapshots.json"


def load(config_dir):
    try:
        data = json.loads(path(config_dir).read_text())
        return [s for s in data if isinstance(s, dict) and s.get("name")]
    except (OSError, ValueError):
        return []


def save_all(config_dir, snaps):
    p = path(config_dir)
    p.parent.mkdir(parents=True, exist_ok=True)
    p.write_text(json.dumps(snaps, indent=1, ensure_ascii=False) + "\n")


def find(snaps, name=None, slot=None):
    if slot:
        return next((s for s in snaps if s.get("slot") == slot), None)
    low = (name or "").strip().lower()
    return next((s for s in snaps if s["name"].lower() == low), None)


def put(snaps, snap, slot=None):
    """Add a snapshot, or replace the one with its name (keeping its key and login mark).
    A slot (its key, 1-4) moves to it from any other snapshot."""
    old = find(snaps, snap["name"])
    if old:
        snap.setdefault("slot", old.get("slot"))
        snap.setdefault("login", old.get("login", False))
    if slot:
        for s in snaps:
            if s.get("slot") == slot:
                s.pop("slot", None)
        snap["slot"] = slot
    if snap.get("slot") is None:
        snap.pop("slot", None)
    return [snap if s is old else s for s in snaps] if old else snaps + [snap]


def summary(snap):
    """"3 windows: Firefox, kitty ×2" for the list."""
    counts = {}
    for w in snap.get("windows", []):
        counts[w["class"]] = counts.get(w["class"], 0) + 1
    names = [f"{c} ×{n}" if n > 1 else c for c, n in counts.items()]
    n = len(snap.get("windows", []))
    return f"{n} window{'s' if n != 1 else ''}" + (": " + ", ".join(names) if names else "")
