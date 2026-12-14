"""The key sheet: every binding, read from hypr/modules/binds.lua itself, so
the sheet can never drift from what the keys really do. Groups come from the
`-- Section` comments; a bind's text comes from its `desc`, or, for the few
binds without one, from what it dispatches. Keys inside HotCoffee's own
windows are listed at the end (they are not Hyprland binds)."""
import re
from pathlib import Path

GROUP_NAMES = {  # a section comment in binds.lua -> its heading on the sheet
    "Apps": "Apps", "Windows": "Windows", "Focus, move and resize with arrows": "Windows",
    "Workspaces 1-9: plain workspaces, for any windows": "Workspaces", "Scratchpad": "Workspaces",
    "Test runs: Godot games started by Claude (or by you) open here, out of the way.": "Workspaces",
    "Mouse": "Windows", "Rice": "HotCoffee", "Screenshots: region, and whole screen": "Screenshots",
    "Session": "Session", "Laptop keys": "Laptop keys",
}
FALLBACK = [  # (pattern in the bind line, what it does) for binds without a desc
    (r"focus\(\{ direction", "Focus the window that way"),
    (r"window\.move\(\{ direction", "Move the window that way"),
    (r"window\.resize\(\{ x", "Resize the window"),
    (r"cycle_next", "Next window"),
    (r'focus\(\{ workspace = "e\+1"', "Next workspace"),
    (r'focus\(\{ workspace = "e-1"', "Previous workspace"),
    (r'toggle_special\("scratch"\)', "Show / hide the scratchpad"),
    (r'workspace = "special:scratch"', "Send the window to the scratchpad"),
    (r"window\.drag\(\)", "Drag to move a window"),
    (r"window\.resize\(\)", "Drag to resize a window"),
    (r"shot region", "Screenshot of a region"),
    (r"shot screen", "Screenshot of the screen"),
]
LOOPS = {  # a `for` loop's header -> the rows it makes
    "left": [("Super + arrows", "Focus the window that way"), ("Super + Shift + arrows", "Move the window that way")],
    "10": [("Super + 1…9, 0", "Go to workspace 1 to 10"),
           ("Super + Shift + 1…9, 0", "Send the window to workspace 1 to 10, empty or not")],
    "4": [("Super + Ctrl + 1…4", "Bring back the snapshot on that key")],
    "focus": [("Super + F2", "Focus mode"), ("Super + F3", "Zen mode"), ("Super + F4", "Meeting mode"),
              ("Super + F5", "Cinema mode"), ("Super + F6", "Gaming mode")],
}
KEY_WORDS = {"SUPER": "Super", "SHIFT": "Shift", "CTRL": "Ctrl", "ALT": "Alt", "Return": "Enter", "comma": ",",
             "slash": "/", "period": ".", "mouse_down": "scroll down", "mouse_up": "scroll up", "mouse:272": "left drag",
             "mouse:273": "right drag", "Space": "Space", "Print": "Print"}
INSIDE = [  # keys in HotCoffee's own windows
    ("Your call (Party)", [("A", "Allow"), ("D", "Deny"), ("O", "Open its terminal")]),
    ("Launcher", [("> htop", "Run a command"), ("= 2*21", "Work it out"), ("t name", "Switch theme"),
                  ("a ", "Jump to a running agent"), ("c ", "Start an agent"), ("v ", "Clipboard history; Shift+Del forgets one"),
                  ("e heart", "Emoji; Enter copies it"), ("s ", "Capture: shots, drawing, text, colour, recording"),
                  ("w chess.com", "Make a site an app: its own window, then in the launcher"),
                  ("~/Videos/a.mp4", "A file or folder: open, show, run, copy; Tab fills in, Alt+Up goes up")]),
    ("Any window", [("Esc", "Close it"), ("Space", "Play / pause (Media)"), ("Ctrl + Enter", "Save (Quick note)")]),
]


def pretty(expr):
    """`mod .. " + SHIFT + F"` -> "Super + Shift + F"."""
    text = expr.replace('mod .. "', '"SUPER').replace('"', "")
    parts = [p.strip() for p in text.split("+") if p.strip()]
    return " + ".join(KEY_WORDS.get(p, p.upper() if len(p) == 1 else p) for p in parts)


def sheet(binds_file):
    groups, order = {}, []

    def add(group, keys, what):
        if group not in groups:
            groups[group] = []
            order.append(group)
        if (keys, what) not in groups[group]:
            groups[group].append((keys, what))

    group, depth, laptop = "Apps", 0, False
    for raw in Path(binds_file).read_text().splitlines():
        line = raw.strip()
        if line.startswith("-- ") and depth == 0:
            title = line[3:].strip()
            if title.split(":")[0] in ("Modes",):
                group = "Modes"
            elif title in GROUP_NAMES:
                group = GROUP_NAMES[title]
            continue
        if line.startswith("for "):
            depth += 1
            head = re.search(r'\{ "?([\w]+)"?', line) or re.search(r"1, (\d+)", line)
            for keys, what in LOOPS.get(head.group(1) if head else "", []):
                add(group, keys, what)
            continue
        if line == "end":
            depth = max(0, depth - 1)
            continue
        if depth or not line.startswith("hl.bind("):
            continue
        m = re.match(r'hl\.bind\(((?:mod \.\. )?"[^"]+")\s*,', line)
        if not m:
            continue
        keys = pretty(m.group(1))
        if keys.startswith("XF86"):
            if not laptop:
                add("Laptop keys", "Fn keys", "Volume, brightness and media, as printed on them")
                laptop = True
            continue
        desc = re.search(r'desc = "([^"]+)"', line)
        what = desc.group(1) if desc else next((w for p, w in FALLBACK if re.search(p, line)), "")
        if what:
            add(group, keys, what)

    # four resize binds read better as one row
    for name, rows in groups.items():
        resize = [r for r in rows if r[1] == "Resize the window" and r[0].startswith("Super + Ctrl")]
        if len(resize) > 1:
            groups[name] = [r for r in rows if r not in resize[1:]]
            groups[name][groups[name].index(resize[0])] = ("Super + Ctrl + arrows", "Resize the window")
    out = [{"group": g, "rows": [{"keys": k, "what": w} for k, w in groups[g]]} for g in order]
    out += [{"group": g, "inside": True, "rows": [{"keys": k, "what": w} for k, w in rows]} for g, rows in INSIDE]
    return out


def text(data):
    lines = []
    for g in data:
        lines.append(g["group"])
        for r in g["rows"]:
            lines.append(f"  {r['keys']:<28} {r['what']}")
        lines.append("")
    return "\n".join(lines).rstrip()


def markdown(data):
    """The sheet as the README's key tables (kept in step by tests/test_keys.py)."""
    out = ["<!-- keys:start (made by `hotcoffee keys --markdown`; do not edit by hand) -->"]
    for g in data:
        title = g["group"] + (" (inside the window)" if g.get("inside") else "")
        out += ["", f"**{title}**", "", "| Keys | Action |", "| --- | --- |"]
        out += [f"| {r['keys'].replace('|', '&#124;')} | {r['what']} |" for r in g["rows"]]
    out.append("<!-- keys:end -->")
    return "\n".join(out)
