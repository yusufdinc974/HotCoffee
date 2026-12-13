#!/usr/bin/env python3
"""The installer and the setup wizard of the rice.

    wizard.py install [flags]     what ./install.sh runs
    wizard.py setup [flags]       what `hotcoffee setup` runs: the questions again, no file steps
    wizard.py uninstall [flags]   what ./uninstall.sh runs
    wizard.py deps                only the package check

With no flags in a terminal it asks; with flags (or --yes) it asks nothing.
Only the Python standard library is used. The only time it runs sudo pacman is
for the extra apps you tick (Spotify, VS Code...), in your terminal, so pacman
asks for your password itself.
"""
import argparse
import copy
import importlib.machinery
import importlib.util
import json
import locale
import os
import re
import select
import shutil
import subprocess
import sys
import textwrap
import time
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent


def load_rice():
    """The command line tool as a module: its paths, defaults and theme list are the truth."""
    old = sys.dont_write_bytecode
    sys.dont_write_bytecode = True  # no __pycache__ next to bin/rice
    try:
        loader = importlib.machinery.SourceFileLoader("rice_cli", str(REPO / "bin" / "rice"))
        spec = importlib.util.spec_from_loader("rice_cli", loader)
        module = importlib.util.module_from_spec(spec)
        loader.exec_module(module)
        return module
    finally:
        sys.dont_write_bytecode = old


# ---------- what can be chosen ----------

LAYOUTS = [
    ("us", "English (US)"), ("gb", "English (UK)"), ("tr", "Turkish"), ("de", "German"), ("fr", "French"),
    ("es", "Spanish"), ("it", "Italian"), ("pt", "Portuguese"), ("br", "Portuguese (Brazil)"),
    ("latam", "Spanish (Latin America)"), ("nl", "Dutch"), ("pl", "Polish"), ("ru", "Russian"),
    ("ua", "Ukrainian"), ("se", "Swedish"), ("no", "Norwegian"), ("dk", "Danish"), ("fi", "Finnish"),
    ("cz", "Czech"), ("hu", "Hungarian"), ("gr", "Greek"), ("jp", "Japanese"), ("kr", "Korean"),
]
VARIANTS = {  # the usual ones; anything else can be typed
    "tr": [("", "Turkish Q"), ("f", "Turkish F"), ("alt", "Turkish Alt-Q")],
    "us": [("", "Standard"), ("intl", "International, with dead keys"), ("altgr-intl", "International, AltGr"),
           ("dvorak", "Dvorak"), ("colemak", "Colemak")],
    "gb": [("", "Standard"), ("extd", "Extended"), ("dvorak", "Dvorak"), ("colemak", "Colemak")],
    "de": [("", "Standard"), ("nodeadkeys", "No dead keys"), ("neo", "Neo 2")],
    "fr": [("", "AZERTY"), ("oss", "AZERTY (alternative)"), ("bepo", "Bépo")],
    "es": [("", "Standard"), ("cat", "Catalan")],
    "br": [("", "ABNT2"), ("nodeadkeys", "No dead keys")],
}
POSITIONS = [("top", "along the top edge"), ("bottom", "along the bottom edge"),
             ("left", "down the left side"), ("right", "down the right side")]
SHAPES = [("island", "chips in the corners, an island in the middle"),
          ("strip", "one bar from edge to edge"),
          ("segmented", "a full bar cut into blocks"),
          ("pill", "one floating rounded bar"),
          ("capsule", "separate little capsules"),
          ("line", "a thin line that stays out of the way")]
ADAPTERS = [("claude-code", "Claude Code", "claude"), ("codex", "Codex", "codex")]
APPS = {  # setting key -> programs looked for, best first
    "apps.terminal": ["kitty", "foot", "ghostty", "alacritty", "wezterm", "konsole", "gnome-terminal"],
    "apps.files": ["nautilus", "thunar", "dolphin", "nemo", "pcmanfm"],
    "apps.browser": ["firefox", "zen-browser", "librewolf", "chromium", "google-chrome-stable", "brave"],
}
GAMES = [("steam", "Steam", "steam"), ("heroic", "Heroic", "heroic"), ("lutris", "Lutris", "lutris"),
         ("prism", "Prism Launcher", "prismlauncher")]

# package, what it is for, required, commands (any one is enough) or a font family to look for
DEPS = [
    ("hyprland", "the window manager", True, {"commands": ["Hyprland", "hyprland"]}),
    ("quickshell", "bar, island and every panel", True, {"commands": ["qs", "quickshell"]}),
    ("python", "the command line tool", True, {"commands": ["python3"]}),
    ("kitty", "the terminal that follows the theme", True, {"commands": ["kitty"]}),
    ("inter-font", "interface text", True, {"font": "Inter"}),
    ("ttf-jetbrains-mono-nerd", "icons and terminal text (any Nerd Font will do)", True, {"font": "Nerd Font"}),
    ("awww", "wallpapers", False, {"commands": ["awww"]}),
    ("grim", "screenshots", False, {"commands": ["grim"]}),
    ("slurp", "screenshots of a region", False, {"commands": ["slurp"]}),
    ("wl-clipboard", "copying screenshots and answers", False, {"commands": ["wl-copy"]}),
    ("brightnessctl", "brightness keys", False, {"commands": ["brightnessctl"]}),
    ("playerctl", "media keys and the music chip", False, {"commands": ["playerctl"]}),
    ("pipewire", "the agent chime", False, {"commands": ["pw-play"]}),
    ("wireplumber", "volume keys", False, {"commands": ["wpctl"]}),
    ("libnotify", "notify-send", False, {"commands": ["notify-send"]}),
    ("networkmanager", "the network chip", False, {"commands": ["nmcli"]}),
    ("github-cli", "GitHub quests and worlds (read-only, through gh)", False, {"commands": ["gh"]}),
    ("khal", "the calendar", False, {"commands": ["khal"]}),
    ("vdirsyncer", "syncing the calendar with Google or Nextcloud", False, {"commands": ["vdirsyncer"]}),
    ("noto-fonts-cjk", "names in Chinese, Japanese or Korean", False, {"font": "Noto Sans CJK"}),
    ("hyprpolkitagent", "password prompts for apps that need root", False, {"commands": ["/usr/lib/hyprpolkitagent/hyprpolkitagent"]}),
    ("hypridle", "dim, screen off and sleep when idle", False, {"commands": ["hypridle"]}),
    ("cliphist", "clipboard history (Super + Shift + V)", False, {"commands": ["cliphist"]}),
    ("wl-clip-persist", "copied text outlives the app it came from", False, {"commands": ["wl-clip-persist"]}),
    ("udiskie", "USB drives mount with a notice", False, {"commands": ["udiskie"]}),
    ("hyprsunset", "night light", False, {"commands": ["hyprsunset"]}),
    ("satty", "drawing on screenshots", False, {"commands": ["satty"]}),
    ("tesseract", "copying the text in a part of the screen", False, {"commands": ["tesseract"]}),
    ("hyprpicker", "the colour picker", False, {"commands": ["hyprpicker"]}),
    ("gpu-screen-recorder", "recording the screen", False, {"commands": ["gpu-screen-recorder"]}),
    ("adw-gtk-theme", "GTK 3 apps in the theme's colours", False, {"file": "/usr/share/themes/adw-gtk3/index.theme"}),
    ("qt6ct", "Qt apps in the theme's colours", False, {"commands": ["qt6ct"]}),
    ("power-profiles-daemon", "power profiles in quick settings", False, {"commands": ["powerprofilesctl"]}),
]


# ---------- settings: pure helpers (tested in tests/test_setup.py) ----------

def get_path(data, dotted, default=None):
    node = data
    for part in dotted.split("."):
        if not isinstance(node, dict) or part not in node:
            return default
        node = node[part]
    return node


def set_path(data, dotted, value):
    node = data
    *parents, leaf = dotted.split(".")
    for part in parents:
        if not isinstance(node.get(part), dict):
            node[part] = {}
        node = node[part]
    node[leaf] = value


def merge_answers(user, answers, records=None):
    """The user's settings with the wizard's answers laid over them.

    Every answer is written twice: at its own dotted path, and at setup.<path>,
    which is what "Reset this page" and `unset` come back to. `records` are only
    remembered under setup (e.g. setup.games). Nothing else in `user` is touched.
    """
    out = copy.deepcopy(user) if isinstance(user, dict) else {}
    for key, value in answers.items():
        set_path(out, key, copy.deepcopy(value))
        set_path(out, "setup." + key, copy.deepcopy(value))
    for key, value in (records or {}).items():
        set_path(out, "setup." + key, copy.deepcopy(value))
    return out


def flatten(data, prefix=""):
    out = {}
    for key, value in data.items():
        path = f"{prefix}{key}"
        if isinstance(value, dict) and value:
            out.update(flatten(value, path + "."))
        else:
            out[path] = value
    return out


def diff_settings(before, after):
    """[(key, old, new)] for every leaf that changes; old is None for a new key."""
    a, b = flatten(before), flatten(after)
    return [(key, a.get(key), b[key]) for key in b if key not in a or a[key] != b[key]]


def parse_localectl(text):
    """('tr', 'f') from the output of `localectl status`; ('', '') when it says nothing."""
    found = {}
    for line in text.splitlines():
        name, _, value = line.partition(":")
        found[name.strip()] = value.strip()
    layout = found.get("X11 Layout", "").split(",")[0].strip()
    variant = found.get("X11 Variant", "").split(",")[0].strip()
    return (layout if re.fullmatch(r"[a-z]{2,8}", layout) else ""), variant


def detect_layout():
    try:
        out = subprocess.run(["localectl", "status"], capture_output=True, text=True, timeout=5).stdout
    except (OSError, subprocess.SubprocessError):
        return "", ""
    return parse_localectl(out)


def installed_fonts():
    try:
        return subprocess.run(["fc-list", ":", "family"], capture_output=True, text=True, timeout=10).stdout
    except (OSError, subprocess.SubprocessError):
        return ""


def check_deps(which=shutil.which, fonts=None):
    """[{package, purpose, required, found}] for everything the rice calls."""
    if fonts is None:
        fonts = installed_fonts()
    families = [name.strip() for line in fonts.splitlines() for name in line.split(",")]
    rows = []
    for package, purpose, required, how in DEPS:
        if "font" in how:
            wanted = how["font"]
            found = any(f == wanted or f.startswith(wanted + " ") or (" " in wanted and wanted in f) for f in families)
        elif "file" in how:
            found = Path(how["file"]).exists()
        else:
            found = any(which(command) for command in how["commands"])
        rows.append({"package": package, "purpose": purpose, "required": required, "found": found})
    return rows


def pacman_command(rows):
    missing = [row["package"] for row in rows if not row["found"]]
    return "sudo pacman -S --needed " + " ".join(missing) if missing else ""


def clean_scale(value):
    """"fit", "auto" or a number between 0.5 and 3; anything else becomes "fit"."""
    if value in ("fit", "auto"):
        return value
    try:
        number = round(max(0.5, min(3.0, float(value))), 2)
    except (TypeError, ValueError):
        return "fit"
    return int(number) if number == int(number) else number


def percent(scale):
    return f"{round(float(scale) * 100)}%"


def default_answers(user, effective, detected=("", ""), which=shutil.which):
    """What pressing Enter all the way gives: what you already have, else what this machine has."""
    answers = {}
    layout = get_path(user, "keyboard.layout") or detected[0] or "us"
    variant = get_path(user, "keyboard.variant")
    if variant is None:
        variant = detected[1] if layout == detected[0] else ""
    answers["keyboard.layout"], answers["keyboard.variant"] = layout, variant
    answers["look.scale"] = clean_scale(get_path(user, "look.scale", "fit"))
    answers["bar.clock24h"] = bool(get_path(user, "bar.clock24h", True))
    answers["theme"] = effective.get("theme", "mint")
    answers["bar.position"] = get_path(user, "bar.position", "top")
    answers["bar.shape"] = get_path(user, "bar.shape", "strip")
    answers["game.enabled"] = bool(get_path(user, "game.enabled", True))
    answers["agents.approve"] = bool(get_path(user, "agents.approve", True))
    answers["agents.sound"] = bool(get_path(user, "agents.sound", True))
    for key, candidates in APPS.items():
        chosen = get_path(user, key)
        if not chosen:
            chosen = next((c for c in candidates if which(c)), get_path(effective, key, candidates[0]))
        answers[key] = chosen
    return answers


# ---------- terminal: colours, keys, the two ways of asking ----------

ANSI = re.compile(r"\x1b\[[0-9;?]*[A-Za-z]")
CLEAR = "\x1b[H\x1b[J"


def vlen(text):
    return len(ANSI.sub("", text))


def hex_rgb(colour):
    h = colour.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def to256(r, g, b):
    if abs(r - g) < 10 and abs(g - b) < 10:
        return 16 if r < 8 else 231 if r > 248 else 232 + round((r - 8) / 247 * 24)
    return 16 + 36 * round(r / 255 * 5) + 6 * round(g / 255 * 5) + round(b / 255 * 5)


class Back(Exception):
    pass


class Quit(Exception):
    pass


class Opt:
    def __init__(self, value, label, hint="", group=None):
        self.value, self.label, self.hint, self.group = value, label, hint, group


OTHER = object()


class UI:
    """Asks questions. With a real terminal: arrow keys on a redrawn screen. Otherwise: numbered prompts."""

    def __init__(self, stdin=None, stdout=None):
        self.stdin = stdin or sys.stdin
        self.out = stdout or sys.stdout
        term = os.environ.get("TERM", "dumb")
        out_tty = self.out.isatty()
        self.arrows = out_tty and self.stdin.isatty() and term != "dumb"
        self.colour = out_tty and term != "dumb" and not os.environ.get("NO_COLOR")
        self.truecolour = os.environ.get("COLORTERM", "") in ("truecolor", "24bit") or "kitty" in term or "direct" in term
        encoding = (getattr(self.out, "encoding", "") or locale.getpreferredencoding(False) or "").lower()
        self.unicode = "utf" in encoding and term != "linux"  # the plain console font lacks most of these
        self.accent, self.soft = "#a98bff", "#a99cc9"
        self.title = "setup"
        self.section = (0, "")
        self.sections = 1
        self.saved = None
        self.screen = False

    # glyphs with a plain fallback
    def g(self, fancy, plain):
        return fancy if self.unicode else plain

    # colours
    def fg(self, colour, text):
        if not self.colour:
            return text
        r, g, b = hex_rgb(colour)
        code = f"38;2;{r};{g};{b}" if self.truecolour else f"38;5;{to256(r, g, b)}"
        return f"\x1b[{code}m{text}\x1b[39m"

    def bg(self, colour, text):
        if not self.colour:
            return text
        r, g, b = hex_rgb(colour)
        code = f"48;2;{r};{g};{b}" if self.truecolour else f"48;5;{to256(r, g, b)}"
        return f"\x1b[{code}m{text}\x1b[49m"

    def bold(self, text):
        return f"\x1b[1m{text}\x1b[22m" if self.colour else text

    def dim(self, text):
        return f"\x1b[2m{text}\x1b[22m" if self.colour else text

    def swatch(self, colours):
        if not self.colour:
            return ""
        return "".join(self.bg(c, "  ") for c in colours)

    def size(self):
        size = shutil.get_terminal_size((80, 24))
        return max(40, size.columns), max(12, size.lines)

    def say(self, text=""):
        home = str(Path.home())
        if len(home) > 1:
            text = text.replace(home, "~")  # paths read better short
        self.out.write(text + "\n")
        self.out.flush()

    # --- the redrawn screen ---
    def enter(self):
        if not self.arrows or self.screen:
            return
        import termios
        import tty
        fd = self.stdin.fileno()
        self.saved = termios.tcgetattr(fd)
        tty.setcbreak(fd)  # keys arrive one by one; Ctrl+C still works
        self.out.write("\x1b[?1049h\x1b[?25l")
        self.out.flush()
        self.screen = True

    def leave(self):
        if not self.screen:
            return
        import termios
        termios.tcsetattr(self.stdin.fileno(), termios.TCSADRAIN, self.saved)
        self.out.write("\x1b[?25h\x1b[?1049l")
        self.out.flush()
        self.screen = False

    def key(self):
        fd = self.stdin.fileno()

        def more(timeout=0.05):
            return os.read(fd, 1) if select.select([fd], [], [], timeout)[0] else b""

        first = os.read(fd, 1)
        if not first:
            return "eof"
        if first == b"\x1b":
            second = more()
            if second not in (b"[", b"O"):
                return "quit" if not second else ""
            code = b""
            while True:  # read up to the letter that ends the sequence, and no further
                byte = more()
                if not byte:
                    break
                code += byte
                if 0x40 <= byte[0] <= 0x7e:
                    break
            return {b"A": "up", b"B": "down", b"C": "enter", b"D": "back", b"H": "home", b"F": "end",
                    b"1~": "home", b"4~": "end", b"5~": "pageup", b"6~": "pagedown"}.get(code, "")
        return {b"\r": "enter", b"\n": "enter", b" ": "space", b"\x7f": "back", b"\x08": "back", b"b": "back",
                b"k": "up", b"j": "down", b"q": "quit", b"g": "home", b"G": "end", b"\x04": "quit",
                b"a": "all"}.get(first, first.decode("ascii", "ignore"))

    def header(self):
        cols, _ = self.size()
        index, name = self.section
        left = self.fg(self.accent, self.g("▍", "|")) + self.bold(self.fg(self.accent, RICE_NAME)) + " " + self.dim(self.title)
        right = f"{index} of {self.sections}  {name}" if index else name
        if self.unicode:
            dots = " ".join(self.fg(self.accent, "●") if i < index else self.dim("○") for i in range(self.sections))
        else:
            dots = "[" + "#" * index + "." * (self.sections - index) + "]"
        pad = max(2, cols - 4 - vlen(left) - len(right))
        return ["", "  " + left + " " * pad + self.dim(right), "  " + dots, ""]

    def ask_text(self, prompt, default=""):
        """One typed line."""
        was_screen = self.screen
        if was_screen:
            import termios
            termios.tcsetattr(self.stdin.fileno(), termios.TCSADRAIN, self.saved)
            self.out.write("\x1b[?25h")
        self.out.write(f"\n  {prompt}" + (f" [{default}]" if default else "") + ": ")
        self.out.flush()
        line = self.stdin.readline()
        if was_screen:
            import tty
            tty.setcbreak(self.stdin.fileno())
            self.out.write("\x1b[?25l")
        return line.strip() or default

    def choose(self, title, options, default=None, *, multi=False, subtitle="", body=(), preview=None,
               other=None, eof_default=None):
        """Pick one of `options` (or several with multi). Returns the value, or the list of values."""
        options = list(options)
        if other:
            options.append(Opt(OTHER, other))
        if multi:
            default = list(default or [])
        if self.arrows:
            return self._choose_arrows(title, options, default, multi, subtitle, body, preview)
        return self._choose_numbers(title, options, default, multi, subtitle, body, eof_default)

    def _choose_arrows(self, title, options, default, multi, subtitle, body, preview):
        self.enter()
        values = [o.value for o in options]
        picked = set(v for v in default if v in values) if multi else set()
        cursor = values.index(default) if (not multi and default in values) else 0
        if not multi and default not in values and default is not None and OTHER in values:
            cursor = values.index(OTHER)  # a hand-typed value from last time
        width = max(len(o.label) for o in options)
        while True:
            cols, rows = self.size()
            lines, at, group = [], 0, None
            for i, opt in enumerate(options):
                if opt.group != group:
                    group = opt.group
                    if group:
                        if lines:
                            lines.append("")
                        lines.append("  " + self.bold(self.fg(self.soft, group)))
                here = i == cursor
                mark = self.fg(self.accent, self.g("❯", ">")) if here else " "
                box = ""
                if multi and opt.value is not OTHER:
                    on = opt.value in picked
                    box = (self.fg(self.accent, self.g("◉", "[x]")) if on else self.dim(self.g("○", "[ ]"))) + " "
                label = opt.label.ljust(width)
                label = self.bold(self.fg(self.accent, label)) if here else label
                number = self.dim(f"{i + 1:>2}") if len(options) < 100 else ""
                hint = opt.hint
                if hint and not ANSI.search(hint):
                    hint = self.dim(hint[:max(0, cols - width - 14)])
                if here:
                    at = len(lines)
                lines.append(f"  {mark} {number} {box}{label}  {hint}")
            shown = preview(options[cursor].value) if preview else []
            top = self.header() + ["  " + self.bold(title)]
            top += ["  " + self.dim(line) for line in ([subtitle] if isinstance(subtitle, str) and subtitle else subtitle or [])]
            top += [""] + (["  " + line for line in body] + [""] if body else [])
            keys = [self.g("↑↓", "up/down") + " move"]
            keys += ["Space tick", "Enter done"] if multi else ["Enter choose"]
            keys += [self.g("←", "b") + " back", "q quit"]
            bottom = ([""] + ["  " + line for line in shown] if shown else []) + ["", "  " + self.dim("   ".join(keys))]
            room = max(4, rows - len(top) - len(bottom) - 1)
            if len(lines) > room:  # a long list scrolls around the cursor
                start = min(max(0, at - room // 2), len(lines) - room)
                view = lines[start:start + room]
                if start > 0:
                    view[0] = "  " + self.dim(self.g("  ↑ more", "  ^ more"))
                if start + room < len(lines):
                    view[-1] = "  " + self.dim(self.g("  ↓ more", "  v more"))
                lines = view
            self.out.write(CLEAR + "\n".join(top + lines + bottom) + "\n")
            self.out.flush()
            key = self.key()
            if key == "up":
                cursor = (cursor - 1) % len(options)
            elif key == "down":
                cursor = (cursor + 1) % len(options)
            elif key == "home":
                cursor = 0
            elif key == "end":
                cursor = len(options) - 1
            elif key == "pageup":
                cursor = max(0, cursor - 8)
            elif key == "pagedown":
                cursor = min(len(options) - 1, cursor + 8)
            elif key.isdigit() and 1 <= int(key) <= len(options):
                cursor = int(key) - 1
            elif key == "space" and multi and options[cursor].value is not OTHER:
                picked ^= {options[cursor].value}
            elif key == "all" and multi:
                everything = {v for v in values if v is not OTHER}
                picked = set() if picked == everything else everything
            elif key == "back":
                raise Back()
            elif key in ("quit", "eof"):
                raise Quit()
            elif key in ("enter", "space"):
                value = options[cursor].value
                if value is OTHER:
                    typed = self.ask_text("Type it", "" if multi or default in values else str(default or ""))
                    if typed:
                        return typed
                    continue
                return [v for v in values if v in picked] if multi else value

    def _choose_numbers(self, title, options, default, multi, subtitle, body, eof_default):
        values = [o.value for o in options]
        self.say()
        index, name = self.section
        if index:
            self.say(self.dim(f"[{index}/{self.sections}] {name}"))
        self.say(self.bold(title))
        for line in ([subtitle] if isinstance(subtitle, str) and subtitle else subtitle or []):
            self.say("  " + self.dim(line))
        for line in body:
            self.say("  " + line)
        width = max(len(o.label) for o in options)
        group = None
        for i, opt in enumerate(options):
            if opt.group != group:
                group = opt.group
                if group:
                    self.say("  " + self.bold(group))
            self.say(f"  {i + 1:>2}) {opt.label.ljust(width)}  {opt.hint}".rstrip())
        if multi:
            shown = ",".join(str(values.index(v) + 1) for v in default if v in values) or "none"
            prompt = f'Numbers, e.g. "1,2", or "none" [{shown}]: '
        else:
            shown = str(values.index(default) + 1) if default in values else str(default if default is not None else "")
            prompt = f"Choose [{shown}]: "
        for _ in range(3):
            self.out.write(prompt)
            self.out.flush()
            line = self.stdin.readline()
            if not line:  # the answers ran out: take the careful default
                self.say()
                return default if eof_default is None else eof_default
            text = line.strip()
            if not self.stdin.isatty():
                self.say(text)  # piped answers stay readable in a log
            if not text:
                return default
            if text.lower() in ("q", "quit"):
                raise Quit()
            if multi:
                if text.lower() in ("none", "0", "-"):
                    return []
                parts = [p for p in re.split(r"[,\s]+", text) if p]
                if all(p.isdigit() and 1 <= int(p) <= len(options) for p in parts):
                    return [v for v in values if v in {values[int(p) - 1] for p in parts} and v is not OTHER]
                by_name = [o.value for o in options if o.value in parts or o.label.lower() in [p.lower() for p in parts]]
                if by_name:
                    return by_name
            else:
                if text.isdigit() and 1 <= int(text) <= len(options):
                    value = values[int(text) - 1]
                    if value is OTHER:
                        return self.ask_text("Type it") or default
                    return value
                for opt in options:
                    if opt.value is not OTHER and text.lower() in (str(opt.value).lower(), opt.label.lower()):
                        return opt.value
                if OTHER in values and re.fullmatch(r"[\w.+-]+", text):
                    return text  # typed straight in
            self.say("  Please type one of the numbers.")
        return default


# ---------- little pictures ----------

BAR_ACROSS = {
    "island":    "##     ##########     ##",
    "strip":     "########################",
    "segmented": "##### ####### #### #####",
    "pill":      " (####################) ",
    "capsule":   "(##)   (########)   (##)",
    "line":      "------------------------",
}
BAR_DOWN = {
    "island":    ["##", "  ", "##", "  ", "##"],
    "strip":     ["##", "##", "##", "##", "##"],
    "segmented": ["##", "##", "  ", "##", "##"],
    "pill":      ["/\\", "##", "##", "##", "\\/"],
    "capsule":   ["()", "  ", "()", "  ", "()"],
    "line":      ["| ", "| ", "| ", "| ", "| "],
}


def bar_art(ui, position, shape, colour=None):
    """A tiny screen, 5 rows of 24, with the bar drawn where and how it will sit."""
    colour = colour or ui.accent
    table = str.maketrans({"#": "█", "-": "─", "(": "▐", ")": "▌", "|": "│", "/": "▗", "\\": "▖"}) if ui.unicode else {}
    paint = lambda s: ui.fg(colour, s.translate(table)) if s.strip() else s
    rows = [" " * 24 for _ in range(5)]
    if position in ("top", "bottom"):
        rows[0 if position == "top" else 4] = paint(BAR_ACROSS[shape])
    else:
        cells = BAR_DOWN[shape]
        if position == "right" and shape == "line":
            cells = [" |"] * 5
        for i in range(5):
            rows[i] = (paint(cells[i]) + " " * 22) if position == "left" else (" " * 22 + paint(cells[i]))
    h, v = ("─", "│") if ui.unicode else ("-", "|")
    tl, tr, bl, br = ("╭", "╮", "╰", "╯") if ui.unicode else ("+", "+", "+", "+")
    frame = lambda s: ui.dim(s)
    return [frame(tl + h * 24 + tr)] + [frame(v) + row + frame(v) for row in rows] + [frame(bl + h * 24 + br)]


CUP = [r"  .-------.", r"  | >_    |", r"  |       |", r"  '-------'", r"    _|_|_"]


# ---------- the questions ----------

SECTIONS = ["Keyboard", "Screen", "Clock", "Theme", "Bar", "Agents", "Apps", "Games", "Wallpapers", "Review"]


class Wizard:
    def __init__(self, ui, rice, user, answers, mode):
        self.ui, self.rice, self.user, self.a, self.mode = ui, rice, user, answers, mode
        self.themes = {t: rice.load_theme(t) for t in rice.theme_ids()}
        self.found_adapters = [a for a in ADAPTERS if shutil.which(a[2])]
        before = get_path(user, "setup.adapters")
        self.adapters = [a for a in before if a in [f[0] for f in self.found_adapters]] if isinstance(before, list) \
            else [a[0] for a in self.found_adapters]
        games = get_path(user, "setup.games")
        self.games = list(games) if isinstance(games, list) else [g[0] for g in GAMES if shutil.which(g[2])]
        self.extras = []
        self.wallpapers = "later"
        self.deps = check_deps()

    def at(self, section):
        self.ui.section = (SECTIONS.index(section) + 1, section)
        theme = self.themes.get(self.a["theme"])
        if theme:  # the wizard wears the theme you picked
            self.ui.accent, self.ui.soft = theme["accent"], theme["muted"]
            if theme.get("mode") == "light" or sum(hex_rgb(theme["accent"])) < 200:
                self.ui.accent = theme["working"] if sum(hex_rgb(theme["working"])) >= 200 else "#a98bff"
                self.ui.soft = "#9a94ad"

    def deps_lines(self):
        ui = self.ui
        ok, bad = ui.fg("#6fe3b4", ui.g("✓", "ok")), ui.fg("#ff7ab0", ui.g("✗", "--"))
        found = [r["package"] for r in self.deps if r["found"]]
        lines = []
        if found:  # one wrapped paragraph: the missing ones are what matters
            cols, _ = ui.size()
            for i, chunk in enumerate(textwrap.wrap(", ".join(found), max(30, min(cols, 100) - 16))):
                lines.append((f"{ok} found: " if i == 0 else " " * (9 if ui.unicode else 10)) + ui.dim(chunk))
        for row in self.deps:
            if not row["found"]:
                kind = "needed" if row["required"] else "optional"
                lines.append(f"{bad} {row['package']:<24} {ui.dim(kind + ': ' + row['purpose'])}")
        command = pacman_command(self.deps)
        if command:
            lines += ["", "Install what is missing yourself, whenever you like:", "  " + ui.bold(command)]
        else:
            lines += ["", "Everything the desktop uses is installed."]
        return lines

    def welcome(self):
        ui = self.ui
        ui.section = (0, "Before we start")
        cup = [ui.fg(ui.accent, line) for line in CUP] if ui.arrows else []
        hello = "A few questions, each with a sensible answer already picked: Enter all the way works."
        if self.mode == "install":
            hello2 = ("Nothing system-wide is changed, files you already have are backed up; packages are installed "
                      "only for the extra apps you tick.")
        else:
            hello2 = "Only what you answer here changes; everything else in your settings stays."
        body = cup + ([""] if cup else []) + [hello, hello2, ""] + self.deps_lines()
        missing = [r for r in self.deps if r["required"] and not r["found"]]
        options = [Opt("go", "Continue", "packages can be installed later" if missing else ""),
                   Opt("stop", "Stop here", "nothing has been changed")]
        if ui.choose(f"Welcome to {RICE_NAME}", options, "go", body=body, eof_default="go") == "stop":
            raise Quit()

    def layout(self):
        self.at("Keyboard")
        options = [Opt(code, f"{code:<6}{name}") for code, name in LAYOUTS]
        current = self.a["keyboard.layout"]
        if current not in [o.value for o in options]:
            options.insert(0, Opt(current, f"{current:<6}(current)"))
        chosen = self.ui.choose("Keyboard layout", options, current, other="Other (type the code)",
                                subtitle="Any XKB layout code works; the list is just the common ones.")
        if chosen != current:
            self.a["keyboard.variant"] = ""
        self.a["keyboard.layout"] = chosen

    def variant(self):
        self.at("Keyboard")
        layout, current = self.a["keyboard.layout"], self.a["keyboard.variant"]
        known = VARIANTS.get(layout, [("", "Standard")])
        options = [Opt(code, f"{(layout + ' ' + code).strip():<14}{name}") for code, name in known]
        if current not in [o.value for o in options]:
            options.append(Opt(current, f"{layout + ' ' + current:<14}(current)"))
        self.a["keyboard.variant"] = self.ui.choose(f"Variant of \"{layout}\"", options, current,
                                                    other="Other (type the variant)")

    def scale(self):
        self.at("Screen")
        current = self.a["look.scale"]
        fit = self.rice.screen_scale("fit")
        options = [Opt("fit", "Fit", f"by your screen's resolution: {percent(fit)} on this machine")]
        options += [Opt(n, percent(n), "everything larger" if n > 1 else "one pixel is one pixel") for n in (1, 1.25, 1.5, 2)]
        if current not in [o.value for o in options] + ["auto"]:
            options.append(Opt(current, percent(current), "current"))
        options.append(Opt("auto", "Auto", "Hyprland decides; often too big on a small sharp laptop screen"))
        chosen = self.ui.choose("How big should everything be drawn?", options, current, other="Other (type a number, e.g. 1.1)",
                                subtitle="Fit keeps a 1080p laptop at 100%. You can change this later in Settings, Windows.")
        self.a["look.scale"] = clean_scale(chosen)

    def clock(self):
        self.at("Clock")
        options = [Opt(True, "24-hour", "16:05"), Opt(False, "12-hour", "4:05 PM")]
        self.a["bar.clock24h"] = self.ui.choose("How should the clock read?", options, self.a["bar.clock24h"])

    def theme_preview(self, theme_id):
        ui, t = self.ui, self.themes.get(theme_id)
        if not t or not ui.colour:
            return [t.get("description", "")] if t else []
        dot = ui.g("●", "o")
        row = (f"  {ui.fg(t['working'], dot)} {ui.fg(t['text'], 'working')}   {ui.fg(t['needs'], dot)} "
               f"{ui.fg(t['text'], 'needs you')}   {ui.fg(t['done'], dot)} {ui.fg(t['text'], 'done')}   "
               f"{ui.fg(t['muted'], 'quiet text')}  ")
        blank = " " * vlen(row)
        name = "  " + ui.fg(t["accent"], t["name"]).ljust(0)
        name += " " * (vlen(row) - vlen(name))
        paint = lambda s: ui.bg(t["bg"], s.replace("\x1b[39m", "\x1b[39m"))
        cols, _ = ui.size()
        return [paint(name), paint(row), paint(blank), ui.dim(t.get("description", "")[:cols - 6])]

    def theme(self):
        self.at("Theme")
        ui = self.ui
        options = []
        for theme_id, t in self.themes.items():
            colours = [t[k] for k in ("bg", "surface", "accent", "working", "needs", "done", "text")]
            hint = ui.swatch(colours) + ("  " if ui.colour else "") + ui.dim(t.get("mode", "dark").ljust(5))
            if not ui.arrows:
                hint += ui.dim("  " + t.get("description", "")[:44])
            options.append(Opt(theme_id, t["name"], hint, t.get("group", "other").capitalize()))
        chosen = ui.choose("Colour theme", options, self.a["theme"], preview=self.theme_preview,
                           subtitle=f"{len(options)} themes. A theme changes colours and wallpapers, never the layout.")
        self.a["theme"] = chosen if chosen in self.themes else self.a["theme"]

    def position(self):
        self.at("Bar")
        ui = self.ui
        body = []
        if not ui.arrows:  # no live preview without arrow keys: show all four at once
            arts = [bar_art(ui, p, self.a["bar.shape"]) for p, _ in POSITIONS]
            body = ["  ".join(a[i] for a in arts) for i in range(7)]
            body.append("  ".join(f"{i + 1}) {p}".ljust(26) for i, (p, _) in enumerate(POSITIONS)).rstrip())
        options = [Opt(p, p, hint) for p, hint in POSITIONS]
        self.a["bar.position"] = ui.choose("Where does the bar sit?", options, self.a["bar.position"], body=body,
                                           preview=lambda p: bar_art(ui, p, self.a["bar.shape"]))

    def shape(self):
        self.at("Bar")
        ui = self.ui
        table = str.maketrans({"#": "█", "-": "─", "(": "▐", ")": "▌"}) if ui.unicode else {}
        options = [Opt(s, s, (ui.fg(ui.accent, BAR_ACROSS[s].translate(table)) + "  " if not ui.arrows else "") + ui.dim(hint))
                   for s, hint in SHAPES]
        self.a["bar.shape"] = ui.choose("What shape is it?", options, self.a["bar.shape"],
                                        preview=lambda s: bar_art(ui, self.a["bar.position"], s))

    def wire(self):
        self.at("Agents")
        ui = self.ui
        if not self.found_adapters:
            self.adapters = []
            ui.choose("Coding agents", [Opt("go", "Continue")], "go", body=[
                "Neither Claude Code (claude) nor Codex (codex) was found on PATH.",
                f"When you have one: {RICE_ID} agent install claude-code   (or codex)"])
            return
        where = {"claude-code": "adds hooks to ~/.claude/settings.json (a backup is kept)",
                 "codex": "adds hooks to ~/.codex/hooks.json; run /hooks in Codex once to trust them"}
        options = [Opt(a, label, where[a]) for a, label, _ in self.found_adapters]
        self.adapters = ui.choose("Which coding agents should report to the desktop?", options, self.adapters, multi=True,
                                  subtitle="Their status then shows in the island, on the window border and in the Agents view.",
                                  eof_default=[])

    def game(self):
        self.at("Agents")
        options = [Opt(True, "On", "levels with titles, quests, a streak and badges; XP only from real work"),
                   Opt(False, "Off", "just the Party, no XP")]
        self.a["game.enabled"] = self.ui.choose("Turn on the game layer?", options, self.a["game.enabled"])

    def approve(self):
        self.at("Agents")
        options = [Opt(True, "On", "Allow and Deny buttons appear on the desktop"),
                   Opt(False, "Off", "answer only in the terminal")]
        self.a["agents.approve"] = self.ui.choose("Answer permission requests from the desktop?", options,
                                                  self.a["agents.approve"])

    def sound(self):
        self.at("Agents")
        options = [Opt(True, "On", "a soft chime when an agent needs you or fails"), Opt(False, "Off", "silent")]
        self.a["agents.sound"] = self.ui.choose("Chime?", options, self.a["agents.sound"])

    def app(self, key, title):
        self.at("Apps")
        current = self.a[key]
        names = [c for c in APPS[key] if shutil.which(c)]
        if current not in names:
            names.insert(0, current)
        options = [Opt(n, n, "" if shutil.which(n) else "not installed") for n in names]
        self.a[key] = self.ui.choose(title, options, current, other="Other (type the command)")

    def extra_apps(self):
        self.at("Apps")
        from hub import apps
        places = apps.Places()
        options = []
        for app in apps.CATALOGUE:
            have = apps.installed(app, places)
            options.append(Opt(app["id"], app["name"], ("installed; " if have else "") + f"{app['what']}. Theme: {app['themed']}"))
        self.extras = self.ui.choose("Which apps should be installed?", options, self.extras, multi=True,
                                     subtitle="Each one wears the theme and changes with it. Packages come from pacman "
                                              "(it asks for your password); Discord, Spicetify and Claude download to your home folder.",
                                     eof_default=[])

    def game_launchers(self):
        self.at("Games")
        options = [Opt(g, label, "installed" if shutil.which(command) else "") for g, label, command in GAMES]
        self.games = self.ui.choose("Which game launchers do you use?", options, self.games, multi=True,
                                    subtitle="Only remembered for now (game mode will use it). Tick none if you do not play.")

    def wall(self):
        self.at("Wallpapers")
        theme = self.themes[self.a["theme"]]
        count = len(theme.get("wallpapers", []))
        have = len(self.rice.theme_wallpapers(self.a["theme"]))
        options = [Opt("later", "Later", f"{RICE_ID} wallpaper fetch   (they also arrive by themselves on first use)"),
                   Opt("now", "Download now", f"{count} images from wallhaven for {theme['name']}")]
        note = f"{have} of {count} are already here." if have else "Wallpapers are not in the repo; they come from wallhaven."
        self.wallpapers = self.ui.choose("Wallpapers of your theme", options, self.wallpapers, subtitle=note,
                                         eof_default="later")

    def summary_lines(self):
        a, ui = self.a, self.ui
        theme = self.themes[a["theme"]]
        colours = ui.swatch([theme[k] for k in ("bg", "accent", "working", "needs", "done")])
        labels = dict((x[0], x[1]) for x in ADAPTERS + GAMES)
        on = lambda value: "on" if value else "off"
        keyboard = (a["keyboard.layout"] + " " + a["keyboard.variant"]).strip()
        rows = [
            ("Keyboard", keyboard),
            ("Screen", {"fit": f"fit ({percent(self.rice.screen_scale('fit'))} here)", "auto": "auto"}.get(
                a["look.scale"]) or percent(a["look.scale"])),
            ("Clock", "24-hour" if a["bar.clock24h"] else "12-hour"),
            ("Theme", f"{theme['name']}  {colours}".rstrip()),
            ("Bar", f"{a['bar.position']}, {a['bar.shape']}"),
            ("Agents", ("wire up " + ", ".join(labels[x] for x in self.adapters)) if self.adapters else "no hooks added"),
            ("", f"game layer {on(a['game.enabled'])}, "
                 f"Allow/Deny {on(a['agents.approve'])}, chime {on(a['agents.sound'])}"),
            ("Apps", f"{a['apps.terminal']}, {a['apps.files']}, {a['apps.browser']}"),
            ("", ("install " + ", ".join(self.extras)) if self.extras else "no extra apps"),
            ("Games", ", ".join(labels.get(g, g) for g in self.games) or "none"),
            ("Wallpapers", "download now" if self.wallpapers == "now" else "later"),
        ]
        return [f"{ui.fg(ui.soft, name.ljust(11))} {value}" for name, value in rows]

    def review(self):
        self.at("Review")
        options = [Opt("apply", "Apply", "write the settings" + (" and set the desktop up" if self.mode == "install" else "")),
                   Opt("back", "Go back", "change an answer"),
                   Opt("cancel", "Cancel", "leave everything as it was")]
        answer = self.ui.choose("All set?", options, "apply", body=self.summary_lines(), eof_default="apply")
        if answer == "back":
            raise Back()
        if answer == "cancel":
            raise Quit()

    def run(self):
        steps = [self.welcome, self.layout, self.variant, self.scale, self.clock, self.theme, self.position, self.shape,
                 self.wire, self.game, self.approve, self.sound,
                 lambda: self.app("apps.terminal", "Terminal"),
                 lambda: self.app("apps.files", "File manager"),
                 lambda: self.app("apps.browser", "Browser"),
                 self.extra_apps,
                 self.game_launchers, self.wall, self.review]
        self.ui.sections = len(SECTIONS)
        i = 0
        try:
            while i < len(steps):
                try:
                    steps[i]()
                    i += 1
                except Back:
                    i = max(0, i - 1)
        finally:
            self.ui.leave()


# ---------- doing it ----------

MARK = "rice-entry:"


def entry_text():
    return f"""-- rice-entry:{RICE_ID}  (written by {RICE_NAME}'s install.sh)
-- The real configuration lives in {REPO}/hypr.
-- Your own tweaks go in ~/.config/hypr/user.lua, which is loaded last.
RICE_ID = "{RICE_ID}"
package.path = "{REPO}/?.lua;" .. package.path
for name in pairs(package.loaded) do
    if name:match("^hypr%.") then package.loaded[name] = nil end
end
require("hypr.init")
pcall(dofile, os.getenv("HOME") .. "/.config/hypr/user.lua")
"""


class Paths:
    def __init__(self, rice):
        self.config = rice.CONFIG_DIR.parent
        self.settings = rice.SETTINGS
        self.manifest = rice.CONFIG_DIR / "install.json"
        self.state = rice.STATE_DIR
        self.data = rice.DATA_DIR
        self.backups = rice.DATA_DIR / "backups"
        self.link = Path.home() / ".local" / "bin" / RICE_ID
        self.entry = self.config / "hypr" / "hyprland.lua"
        self.old_conf = self.config / "hypr" / "hyprland.conf"
        self.kitty = self.config / "kitty" / "kitty.conf"
        self.kitty_include = f"include {rice.STATE_DIR / 'kitty.conf'}"


def read_json(path):
    try:
        data = json.loads(path.read_text())
        return data if isinstance(data, dict) else {}
    except (OSError, ValueError):
        return {}


class Doer:
    """Carries out the steps, or with dry=True only says what they would be."""

    def __init__(self, paths, dry, say):
        self.p, self.dry, self.say = paths, dry, say
        self.manifest = read_json(paths.manifest)
        self.manifest.setdefault("backups", {})
        self.manifest.setdefault("created", [])
        self.stamp = time.strftime("%Y%m%d-%H%M%S")

    def note(self, done, would=None):
        self.say("  " + ((would or done) if self.dry else done))

    def backup(self, target):
        """Copy a file aside before it is touched. The first copy is the one uninstall restores."""
        if not (target.exists() or target.is_symlink()):
            return
        folder = self.p.backups / self.stamp
        copy_to = folder / target.name
        self.note(f"backed up {target} -> {folder}/", f"would back up {target} -> {folder}/")
        if self.dry:
            return
        folder.mkdir(parents=True, exist_ok=True)
        if target.is_dir() and not target.is_symlink():
            shutil.copytree(target, copy_to, symlinks=True, dirs_exist_ok=True)
        else:
            shutil.copy2(target, copy_to, follow_symlinks=False)
        self.manifest["backups"].setdefault(str(target), str(copy_to))

    def created(self, target):
        if str(target) not in self.manifest["created"] and str(target) not in self.manifest["backups"]:
            self.manifest["created"].append(str(target))

    def write_settings(self, before, after):
        changes = diff_settings(before, after)
        if not changes:
            self.note(f"settings unchanged: {self.p.settings}")
            return
        self.note(f"settings written: {self.p.settings}", f"would write {self.p.settings}:")
        if self.dry:
            for key, old, new in changes:
                was = "" if old is None else f"  (was {json.dumps(old)})"
                self.say(f"      {key} = {json.dumps(new)}{was}")
            return
        self.p.settings.parent.mkdir(parents=True, exist_ok=True)
        self.p.settings.write_text(json.dumps(after, indent=2) + "\n")

    def link(self):
        link, target = self.p.link, REPO / "bin" / "rice"
        if os.environ.get("HOTCOFFEE_NO_LINK"):  # sandboxed previews leave the command on PATH alone
            return
        if link.is_symlink() and Path(os.path.realpath(link)) == target.resolve():
            return
        if link.exists() or link.is_symlink():
            self.backup(link)
        else:
            self.created(link)
        self.note(f"command: {link} -> {target}", f"would link {link} -> {target}")
        if not self.dry:
            link.parent.mkdir(parents=True, exist_ok=True)
            if link.exists() or link.is_symlink():
                link.unlink()
            link.symlink_to(target)

    def entry(self):
        entry, text = self.p.entry, entry_text()
        try:
            current = entry.read_text()
        except OSError:
            current = None
        if current is None and not entry.is_symlink():
            self.created(entry)
        elif current is None or f"{MARK}{RICE_ID}" not in current:
            self.backup(entry)
            self.backup(self.p.old_conf)
        if current == text:
            return
        self.note(f"Hyprland entry: {entry}", f"would write {entry} (points Hyprland at {REPO}/hypr)")
        if not self.dry:
            entry.parent.mkdir(parents=True, exist_ok=True)
            if entry.is_symlink():
                entry.unlink()
            entry.write_text(text)

    def kitty(self):
        kitty = self.p.kitty
        try:
            current = kitty.read_text()
        except OSError:
            current = None
        if current is not None and self.p.kitty_include in current:
            return
        if current is None:
            self.created(kitty)
        else:
            self.backup(kitty)
        self.note(f"kitty colours: one include line added to {kitty}", f"would add one include line to {kitty}")
        if not self.dry:
            kitty.parent.mkdir(parents=True, exist_ok=True)
            with kitty.open("a") as out:
                out.write(f"\n# {RICE_NAME} theme colours\n{self.p.kitty_include}\n")

    def run(self, command, done, would, quiet=True):
        self.note(done, would)
        if self.dry:
            return True
        result = subprocess.run(command, stdout=subprocess.DEVNULL if quiet else None,
                                stderr=subprocess.PIPE if quiet else None, text=True)
        if result.returncode != 0:
            self.say(f"    did not work: {' '.join(str(c) for c in command[1:])}"
                     + (f"\n    {result.stderr.strip()}" if quiet and result.stderr else ""))
        return result.returncode == 0

    def save_manifest(self, adapters=()):
        if self.dry:
            return
        self.manifest["repo"] = str(REPO)
        self.manifest["adapters"] = sorted(set(self.manifest.get("adapters", [])) | set(adapters))
        self.p.manifest.parent.mkdir(parents=True, exist_ok=True)
        self.p.manifest.write_text(json.dumps(self.manifest, indent=2) + "\n")


def cmd_install(args, rice, mode):
    ui = UI()
    ui.title = "setup" if mode == "install" else "setup, again"
    paths = Paths(rice)
    user = rice.read_user_settings()
    if not isinstance(user, dict):
        user = {}
    flags = {"keyboard.layout": args.layout, "keyboard.variant": args.variant, "theme": args.theme,
             "bar.position": args.bar_position, "bar.shape": args.bar_shape,
             "bar.clock24h": None if args.clock is None else args.clock == "24",
             "look.scale": None if args.scale is None else clean_scale(args.scale)}
    flags = {k: v for k, v in flags.items() if v is not None}
    if "keyboard.layout" in flags:
        flags.setdefault("keyboard.variant", "")
    if "theme" in flags and flags["theme"] not in rice.theme_ids():
        sys.exit(f"Unknown theme '{flags['theme']}'. Available: {', '.join(rice.theme_ids())}")
    asking = not flags and not args.yes and not args.apps
    detected = detect_layout() if ("keyboard.layout" not in flags) else ("", "")
    defaults = default_answers(user, rice.load_settings(), detected)
    records, adapters, wallpapers = {}, [], "later"
    extras = [x.strip() for x in (args.apps or "").split(",") if x.strip()]
    from hub import apps as catalogue
    if any(x not in catalogue.BY_ID for x in extras):
        sys.exit(f"Unknown app in --apps. Available: {', '.join(catalogue.BY_ID)}")

    if asking:
        wizard = Wizard(ui, rice, user, dict(defaults), mode)
        try:
            wizard.run()
        except (Quit, KeyboardInterrupt):
            ui.leave()
            ui.say("Cancelled. Nothing was changed.")
            return 1
        answers, adapters, wallpapers = wizard.a, wizard.adapters, wizard.wallpapers
        extras = wizard.extras
        records = {"games": wizard.games, "adapters": adapters, "apps": extras}
    elif args.yes:
        answers = {**defaults, **flags}
    else:
        answers = dict(flags)
        if get_path(user, "keyboard.layout") is None and "keyboard.layout" not in flags:
            # a first install always gets a keyboard layout, as it always has
            answers["keyboard.layout"], answers["keyboard.variant"] = defaults["keyboard.layout"], defaults["keyboard.variant"]

    say = ui.say
    dry = args.dry_run
    if not asking:
        say(f"{'Dry run: ' if dry else ''}{'Installing' if mode == 'install' else 'Setting up'} {RICE_NAME} from {REPO}")
        rows = check_deps()
        missing = [r["package"] for r in rows if not r["found"]]
        if missing:
            say(f"  not installed: {', '.join(missing)}")
            say(f"  to add them yourself: {pacman_command(rows)}")
    else:
        say(ui.bold(ui.fg(ui.accent, RICE_NAME)) + (ui.dim("  dry run: nothing is written") if dry else ""))

    doer = Doer(paths, dry, say)
    doer.write_settings(user, merge_answers(user, answers, records))
    if mode == "install":
        doer.link()
        doer.entry()
        doer.kitty()
    doer.save_manifest(adapters if mode == "install" or paths.manifest.exists() else ())
    cli = [sys.executable, "-B", str(REPO / "bin" / "rice")]
    doer.run(cli + ["apply"], "theme and Hyprland files generated", f"would run: {RICE_ID} apply")
    labels = {a: label for a, label, _ in ADAPTERS}
    for adapter in adapters:
        doer.run(cli + ["agent", "install", adapter], f"{labels[adapter]} hooks added",
                 f"would run: {RICE_ID} agent install {adapter}")
    if wallpapers == "now":
        doer.run(cli + ["wallpaper", "fetch", answers["theme"]], "downloading wallpapers:",
                 f"would run: {RICE_ID} wallpaper fetch {answers['theme']}", quiet=False)
    if extras:  # pacman asks for the password right here, in this terminal
        doer.run(cli + ["apps", "install", *extras], "installing apps:",
                 f"would run: {RICE_ID} apps install {' '.join(extras)}", quiet=False)
        if dry:
            subprocess.run(cli + ["apps", "install", *extras, "--dry-run"])

    if dry:
        say("Dry run: nothing was written or changed.")
    elif mode == "install":
        if asking:
            command = pacman_command(wizard.deps)
            if command:
                say(f"  still to install, by you: {command}")
        say("Done. Log out and pick \"Hyprland\" on the login screen (GNOME stays available there).")
        if asking:
            say(ui.dim(f"  Change your mind later: {RICE_ID} setup, or Super + , for the settings window."))
    else:
        say("Done. The desktop follows at once.")
    return 0


def cmd_uninstall(args, rice):
    ui = UI()
    paths = Paths(rice)
    dry, say = args.dry_run, ui.say
    manifest = read_json(paths.manifest)
    backups = manifest.get("backups", {}) if isinstance(manifest.get("backups"), dict) else {}
    say(f"{'Dry run: ' if dry else ''}Removing {RICE_NAME} from this account")

    def note(done, would):
        say("  " + (would if dry else done))

    def restore(target):
        """Put the backed-up file back; False when there is none."""
        saved = backups.get(str(target))
        if not saved or not (Path(saved).exists() or Path(saved).is_symlink()):
            return False
        note(f"restored {target} from {saved}", f"would restore {target} from {saved}")
        if not dry:
            if target.exists() or target.is_symlink():
                target.unlink()
            shutil.copy2(saved, target, follow_symlinks=False)
        return True

    cli = [sys.executable, "-B", str(REPO / "bin" / "rice")]
    for adapter in manifest.get("adapters", []) if not args.keep_agents else []:
        note(f"agent hooks removed: {adapter}", f"would run: {RICE_ID} agent uninstall {adapter}")
        if not dry:
            subprocess.run(cli + ["agent", "uninstall", adapter], stdout=subprocess.DEVNULL)

    link = paths.link
    if link.is_symlink() and Path(os.path.realpath(link)) == (REPO / "bin" / "rice").resolve():
        note(f"removed {link}", f"would remove {link}")
        if not dry:
            link.unlink()
        restore(link)

    entry = paths.entry
    try:
        ours = f"{MARK}{RICE_ID}" in entry.read_text()
    except OSError:
        ours = False
    if ours:
        if not restore(entry):
            note(f"removed {entry}", f"would remove {entry}")
            if not dry:
                entry.unlink()
        if not paths.old_conf.exists():
            restore(paths.old_conf)

    kitty = paths.kitty
    try:
        text = kitty.read_text()
    except OSError:
        text = ""
    if paths.kitty_include in text:
        block = f"\n# {RICE_NAME} theme colours\n{paths.kitty_include}\n"
        cleaned = text.replace(block, "") if block in text else \
            "\n".join(line for line in text.splitlines() if line.strip() != paths.kitty_include) + "\n"
        if not cleaned.strip() and str(kitty) not in backups:  # it only ever held our line
            note(f"removed {kitty}", f"would remove {kitty}")
            if not dry:
                kitty.unlink()
        else:
            note(f"include line taken out of {kitty}", f"would take the include line out of {kitty}")
            if not dry:
                kitty.write_text(cleaned)

    # The GTK and Qt colour files: ours go, yours come back
    marker = "HotCoffee: made from the theme"
    for target in (paths.config / "gtk-3.0" / "gtk.css", paths.config / "gtk-4.0" / "gtk.css",
                   paths.config / "qt6ct" / "colors" / "hotcoffee.conf", paths.config / "qt6ct" / "qt6ct.conf"):
        saved = target.with_name(target.name + ".hotcoffee-backup")
        try:
            ours = marker in target.read_text(errors="replace")
        except OSError:
            ours = False
        if saved.exists():
            note(f"restored {target}", f"would restore {target} from {saved.name}")
            if not dry:
                shutil.move(saved, target)
        elif ours:
            note(f"removed {target}", f"would remove {target}")
            if not dry:
                target.unlink()

    # The app colours (VS Code, Discord, Obsidian, Spotify, Firefox, zathura, mpv, btop, cava)
    from hub import apps as catalogue
    if dry:
        note("", "would take the app colours out and put backed-up app configs back")
    else:
        catalogue.undo(catalogue.Places(config=paths.config), say=lambda text: say(text))

    if args.purge:
        for target in (paths.settings, paths.manifest, paths.state, paths.data / "wallpapers"):
            if target.exists():
                note(f"removed {target}", f"would remove {target}")
                if not dry:
                    shutil.rmtree(target) if target.is_dir() else target.unlink()
        if not dry:
            for folder in (paths.settings.parent,):
                try:
                    folder.rmdir()  # only if nothing of yours is left in it
                except OSError:
                    pass
    else:
        if paths.manifest.exists():
            note(f"removed {paths.manifest}", f"would remove {paths.manifest}")
            if not dry:
                paths.manifest.unlink()
        kept = [str(p) for p in (paths.settings, paths.state, paths.data / "wallpapers") if p.exists()]
        if kept:
            say("  kept (remove them too with --purge): " + ", ".join(kept))
    if paths.backups.exists():
        say(f"  your backups stay in {paths.backups}")
    say("Dry run: nothing was removed." if dry else
        "Done. Log out and pick your other desktop on the login screen; the repo folder itself is untouched.")
    return 0


def cmd_deps(args, rice):
    ui = UI()
    rows = check_deps()
    for row in rows:
        mark = "ok     " if row["found"] else "MISSING"
        ui.say(f"  {mark} {row['package']:<24} {'needed' if row['required'] else 'optional':<9} {row['purpose']}")
    command = pacman_command(rows)
    ui.say(("\nInstall what is missing yourself:\n  " + command) if command else "\nEverything is installed.")
    return 0


RICE_NAME, RICE_ID = "HotCoffee", "hotcoffee"


def main(argv=None):
    global RICE_NAME, RICE_ID
    rice = load_rice()
    RICE_NAME, RICE_ID = rice.BRAND["RICE_NAME"], rice.RICE_ID
    parser = argparse.ArgumentParser(prog="install.sh", description=f"Set up {RICE_NAME} for this user.")
    sub = parser.add_subparsers(dest="command", required=True)
    for name in ("install", "setup"):
        p = sub.add_parser(name, prog="./install.sh" if name == "install" else f"{RICE_ID} setup",
                           description="With no options in a terminal: asks. With options: asks nothing.")
        p.add_argument("--layout", help="keyboard layout, e.g. us, tr, de")
        p.add_argument("--variant", help="keyboard variant, e.g. f for Turkish F")
        p.add_argument("--theme", help="a theme id, e.g. sakura")
        p.add_argument("--bar-position", choices=[x[0] for x in POSITIONS])
        p.add_argument("--bar-shape", choices=[x[0] for x in SHAPES])
        p.add_argument("--scale", help="screen scale: fit, auto or a number such as 1.25")
        p.add_argument("--clock", choices=["24", "12"], help="24-hour or 12-hour clock")
        p.add_argument("--apps", help="extra apps to install, e.g. spotify,vscode,discord (see: hotcoffee apps list)")
        p.add_argument("-y", "--yes", action="store_true", help="ask nothing; take what is already set or detected")
        p.add_argument("--dry-run", action="store_true", help="print what would be written and changed; touch nothing")
    p = sub.add_parser("uninstall", prog="./uninstall.sh", description=f"Remove what install.sh set up for {RICE_NAME}.")
    p.add_argument("--dry-run", action="store_true", help="print what would be removed and restored; touch nothing")
    p.add_argument("--purge", action="store_true", help="also remove your settings, generated files and wallpapers")
    p.add_argument("--keep-agents", action="store_true", help="leave the agent hooks the installer added")
    sub.add_parser("deps", prog=f"{RICE_ID} setup deps", description="List the packages the desktop uses.")
    args = parser.parse_args(argv)
    if args.command in ("install", "setup"):
        return cmd_install(args, rice, args.command)
    if args.command == "uninstall":
        return cmd_uninstall(args, rice)
    return cmd_deps(args, rice)


if __name__ == "__main__":
    sys.exit(main())
