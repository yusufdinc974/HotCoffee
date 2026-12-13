"""Files and folders typed or pasted into the launcher.

`read(text)` turns what was typed (/abs/path, ~/x, $HOME/x, file:// links, quoted or
backslash-escaped spaces) into a real path; `complete(text)` lists what is in the folder
being typed, for the launcher's suggestions; `opener()`, `reveal()` and `run()` say how
to open, show or run one.
"""
import os
import re
import stat
import urllib.parse
from pathlib import Path

LIMIT = 40


def looks_like_path(text):
    """True when the launcher should treat the text as a path, not an app search."""
    t = text.strip()
    if len(t) >= 2 and t[0] == t[-1] and t[0] in "'\"":
        t = t[1:-1].strip()
    elif t[:1] in "'\"":
        t = t[1:]
    return (t.startswith("/") or t == "~" or t.startswith("~/") or t.startswith("file://")
            or t == "$HOME" or t.startswith("$HOME/") or t.startswith("${HOME}"))


def read(text, home=None):
    """What was typed, as a path string. Keeps a trailing slash (it means "inside")."""
    home = str(home or Path.home())
    t = text.strip()
    # 'quoted', "quoted", or only an opening quote while still typing
    if len(t) >= 2 and t[0] == t[-1] and t[0] in "'\"":
        t = t[1:-1]
    elif t[:1] in "'\"":
        t = t[1:]
    if t.startswith("file://"):
        rest = t[len("file://"):]
        if not rest.startswith("/"):            # file://host/path: drop the host
            rest = "/" + rest.split("/", 1)[1] if "/" in rest else "/"
        t = urllib.parse.unquote(rest)
    else:
        t = re.sub(r"\\(.)", r"\1", t)          # My\ File -> My File
    if t == "~" or t.startswith("~/"):
        t = home + t[1:]
    for var in ("${HOME}", "$HOME"):
        if t == var or t.startswith(var + "/"):
            t = home + t[len(var):]
    if not t.startswith("/"):
        return None
    t = re.sub(r"/{2,}", "/", t)
    return t


def kind(path):
    """dir, file or missing, and whether it may be run."""
    try:
        st = os.stat(path)
    except OSError:
        return "missing", False
    if stat.S_ISDIR(st.st_mode):
        return "dir", False
    return "file", os.access(path, os.X_OK)


def shown(path, home=None):
    """The path the way a person writes it: ~ for the home folder."""
    home = str(home or Path.home())
    if path == home:
        return "~"
    if path.startswith(home + "/"):
        return "~" + path[len(home):]
    return path


def complete(text, home=None, limit=LIMIT):
    """What the launcher shows for `text`: the path itself and what could come next."""
    home = str(home or Path.home())
    path = read(text, home)
    if path is None:
        return {"path": None}
    what, runnable = kind(path)
    out = {"path": path, "shown": shown(path, home), "kind": what, "exec": runnable, "entries": []}
    # The folder to list, and the start of a name in it: /a/b/ lists b; /a/b lists a for "b..."
    if path.endswith("/"):
        folder, base = path, ""
    else:
        folder, base = path.rsplit("/", 1)
        folder += "/"
    out["folder"], out["base"] = folder, base
    try:
        names = os.listdir(folder)
    except OSError:
        return out
    low = base.lower()
    starts, contains = [], []
    for name in names:
        if name.startswith(".") and not base.startswith("."):
            continue                              # hidden ones only when asked for with a dot
        n = name.lower()
        if low == "" or n.startswith(low):
            starts.append(name)
        elif len(low) >= 2 and low in n:
            contains.append(name)
    rows = []
    for group in (starts, contains):
        entries = []
        for name in group:
            full = folder + name
            k, x = kind(full)
            entries.append({"name": name, "path": full, "shown": shown(full, home),
                            "dir": k == "dir", "exec": x, "link": os.path.islink(full)})
        # folders first, then by name as a person reads it
        entries.sort(key=lambda e: (not e["dir"], e["name"].lower()))
        rows += entries
    if base and len(rows) == 1 and rows[0]["name"] == base:
        rows = []                                 # it is already typed out in full
    out["more"] = max(0, len(rows) - limit)
    out["entries"] = rows[:limit]
    return out


def common_start(names):
    """The longest start that all names share, for Tab on several matches."""
    if not names:
        return ""
    first, last = min(names), max(names)
    i = 0
    while i < len(first) and i < len(last) and first[i] == last[i]:
        i += 1
    return first[:i]


def reveal_call(path):
    """gdbus call that asks the file manager to show the item (or folder) selected."""
    uri = Path(path).as_uri()
    return ["gdbus", "call", "--session", "--dest", "org.freedesktop.FileManager1",
            "--object-path", "/org/freedesktop/FileManager1",
            "--method", "org.freedesktop.FileManager1.ShowItems", f"['{uri}']", ""]


def folder_call(path, files_app="nautilus"):
    """The file manager on a folder. xdg-open may send folders to a terminal, so not that."""
    return [files_app or "nautilus", path]


def run_call(path, terminal="kitty"):
    """A program run in a terminal that stays open, so its output can be read."""
    folder = str(Path(path).parent)
    return [terminal or "kitty", "--hold", "--directory", folder, path] if (terminal or "kitty") == "kitty" \
        else [terminal, "-e", path]
