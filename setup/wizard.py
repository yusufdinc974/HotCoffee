#!/usr/bin/env python3
"""The installer and the setup wizard of the rice.

    wizard.py install [flags]     what ./install.sh runs
    wizard.py setup [flags]       what `hotcoffee setup` runs: the questions again, no file steps
    wizard.py uninstall [flags]   what ./uninstall.sh runs
    wizard.py deps                only the package check

In a terminal it opens with two ways in: Default (HotCoffee exactly as it
ships, only keyboard and screen are checked) and Custom (every part chosen
by you). Before anything happens a page lists every package, app and
wallpaper, and where each one comes from. With flags (or --yes, --default)
it asks nothing. Only the Python standard library is used. Packages are
installed with one `sudo pacman` in your terminal, so pacman asks for your
password itself; nothing else needs root.
"""
import argparse
import copy
import importlib.machinery
import importlib.util
import json
import os
import re
import shutil
import subprocess
import sys
import textwrap
import time
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(REPO))

from setup import plan as P                                        # noqa: E402
from setup.tui import UI, Opt, Back, Quit, vlen, hex_rgb, pad      # noqa: E402

DEPS = P.DEPS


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
# What Default answers, apart from keyboard and screen (which are detected): HotCoffee as it ships.
SHIPPED = {"bar.clock24h": True, "bar.position": "top", "bar.shape": "strip", "game.enabled": True,
           "agents.approve": True, "agents.sound": True,
           "apps.terminal": "kitty", "apps.files": "nautilus", "apps.browser": "firefox"}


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


def check_deps(which=shutil.which, fonts=None, has_module=None):
    """[{package, purpose, required, group, found}] for everything the desktop calls."""
    if has_module is None:
        return P.check_deps(which=which, fonts=fonts)
    return P.check_deps(which=which, fonts=fonts, has_module=has_module)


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


CUP = [r"   ( (", r"    ) )", r"  ........", r"  |      |]", r"  \      /", r"   `----'"]


# ---------- the questions ----------

DEFAULT_SECTIONS = ["Check", "Review"]
CUSTOM_SECTIONS = ["Keyboard", "Screen", "Clock", "Theme", "Bar", "Agents", "Programs", "Packages", "Apps",
                   "Wallpapers", "Extras", "Review"]


def screen_size():
    """'1920×1080' of the first connected screen, from the kernel; '' when it cannot tell."""
    for modes in sorted(Path("/sys/class/drm").glob("card*-*/modes")):
        try:
            if (modes.parent / "status").read_text().strip() == "connected":
                return modes.read_text().split()[0].rstrip("i").replace("x", "×")
        except (OSError, IndexError):
            continue
    return ""


def layout_name(layout, variant):
    names = dict(LAYOUTS)
    name = names.get(layout, layout)
    for code, label in VARIANTS.get(layout, []):
        if code == variant:
            name = label if layout == "tr" or not code else f"{name}, {label}"
            break
    else:
        if variant:
            name = f"{name}, {variant}"
    code = (layout + " " + variant).strip()
    return f"{name} ({code})"


class Wizard:
    def __init__(self, ui, rice, user, answers, mode, dry=False, detected=("", "")):
        from hub import apps
        self.ui, self.rice, self.user, self.mode, self.dry = ui, rice, user, mode, dry
        self.apps_mod = apps
        self.catalogue = apps.BY_ID
        self.places = apps.Places()
        self.detected = detected
        self.themes = {t: rice.load_theme(t) for t in rice.theme_ids()}
        self.manifest = P.wallpaper_manifest()
        self.found_adapters = [a for a in ADAPTERS if shutil.which(a[2])]
        self.current = dict(answers)          # what you have now (or what is detected)
        self.plan = P.Plan(answers, "custom")
        before = get_path(user, "setup.adapters")
        self.plan.adapters = [a for a in before if a in [f[0] for f in self.found_adapters]] if isinstance(before, list) \
            else [a[0] for a in self.found_adapters]
        self.plan.wallpapers = P.default_wallpapers(list(self.themes), self.plan.answers["theme"])
        self.deps = P.check_deps()
        self.multilib = P.multilib_on()
        every = P.DEP_NAMES + P.packages_of_apps(list(self.catalogue), self.catalogue) + P.GREETER_PACKAGES + P.SPLASH_PACKAGES
        self.info = P.package_info(every)
        for row in self.deps:   # a font or command found another way counts as installed
            if row["found"]:
                self.info.setdefault(row["package"], {})["installed"] = True

    # ----- helpers -----
    def at(self, section):
        names = DEFAULT_SECTIONS if self.plan.mode == "default" else CUSTOM_SECTIONS
        self.ui.sections = len(names)
        self.ui.section = (names.index(section) + 1, section)
        theme = self.themes.get(self.plan.answers["theme"])
        if theme:   # the installer wears the theme you picked
            accent = theme.get("accent", "#2fbf8f")
            if sum(hex_rgb(accent)) < 200 and theme.get("mode") == "dark":
                accent = theme.get("title", accent)
            self.ui.accent, self.ui.soft = accent, theme.get("muted", "#8fb3a6")
            if theme.get("mode") == "light" and sum(hex_rgb(self.ui.soft)) < 200:
                self.ui.soft = "#8a9a95"

    def theme_name(self, theme_id):
        return self.themes.get(theme_id, {}).get("name", theme_id)

    def scale_text(self, value):
        fit = self.rice.screen_scale("fit")
        size = screen_size()
        here = f" on this {size} screen" if size else " here"
        if value == "fit":
            return f"Fit: drawn at {percent(fit)}{here}"
        if value == "auto":
            return "Auto: Hyprland decides"
        return f"{percent(value)}{here}"

    def pkg_status(self, package):
        row = self.info.get(package, {})
        if row.get("installed"):
            return "installed"
        if not row.get("repo"):
            return "not in your package lists" if shutil.which("pacman") else "pacman not found"
        size = P.human(row.get("download"))
        return f"Arch {row['repo']}" + (f" · {size}" if size else "")

    def app_here(self, app_id):
        return self.apps_mod.installed(self.catalogue[app_id], self.places)

    # ----- the first screen -----
    def welcome(self):
        ui = self.ui
        ui.section = (0, "Welcome")
        a = self.current
        missing = [r["package"] for r in self.deps if r["required"] and not r["found"]]
        cup = [ui.fg(ui.accent, line) for line in CUP] if ui.arrows and ui.size()[1] >= 32 else []
        body = cup + ([""] if cup else []) + [
            f"{RICE_NAME} turns Hyprland into a small, retro, keyboard-first desktop.",
            "Pick a way in. Nothing happens until you have seen the full list and pressed Install.",
            "",
            ui.dim("Found on this computer"),
            f"  Keyboard   {layout_name(a['keyboard.layout'], a['keyboard.variant'])}",
            f"  Screen     {self.scale_text(a['look.scale'])}",
            "  Packages   " + (f"{len(missing)} the desktop needs are missing: {', '.join(missing)}" if missing
                               else "everything the desktop needs is installed"),
        ]
        if self.dry:
            body += ["", ui.warn("Dry run: you can go through every step; nothing is installed or written.")]
        options = [
            Opt("default", "Default", "HotCoffee exactly as it ships: Mint Soda, bar on top, every app and wallpaper"),
            Opt("custom", "Custom", "choose the theme, bar, packages, apps and wallpapers yourself"),
            Opt("quit", "Quit", "nothing has been changed"),
        ]
        if self.mode == "setup":
            body[1] = "Only what you answer here changes; the rest of your settings stays."
        answer = ui.choose(f"Welcome to {RICE_NAME}", options, "default", body=body, eof_default="quit")
        if answer == "quit":
            raise Quit()
        return answer

    def use_default(self):
        """Default: the shipped setup on top of what was detected."""
        p = self.plan
        p.mode = "default"
        p.answers = dict(self.current, **SHIPPED, theme=self.rice.DEFAULT_SETTINGS["theme"])
        p.adapters = [a[0] for a in self.found_adapters]
        p.packages = list(P.DEP_NAMES)
        p.apps = list(P.DEFAULT_APPS)
        p.wallpapers = P.default_wallpapers(list(self.themes), p.answers["theme"])
        p.greeter = p.splash = False

    def use_custom(self):
        p = self.plan
        p.mode = "custom"
        p.answers = dict(self.current)

    # ----- Default: check the two things that differ per computer -----
    def check(self):
        while True:
            self.at("Check")
            a = self.plan.answers
            body = [
                f"Keyboard   {self.ui.bold(layout_name(a['keyboard.layout'], a['keyboard.variant']))}",
                f"Screen     {self.ui.bold(self.scale_text(a['look.scale']))}",
                "",
                self.ui.dim("Everything else is HotCoffee as it ships; the next page lists all of it."),
            ]
            options = [Opt("ok", "Yes, that is right", "go on to the list"),
                       Opt("keyboard", "Change the keyboard"),
                       Opt("screen", "Change the screen size")]
            answer = self.ui.choose("Are these right for this computer?", options, "ok", body=body, eof_default="ok")
            if answer == "ok":
                return
            try:
                if answer == "keyboard":
                    self.layout(section="Check")
                    self.variant(section="Check")
                else:
                    self.scale(section="Check")
            except Back:
                pass

    # ----- Custom: one question at a time -----
    def layout(self, section="Keyboard"):
        self.at(section)
        a = self.plan.answers
        options = [Opt(code, f"{code:<6}{name}") for code, name in LAYOUTS]
        current = a["keyboard.layout"]
        if current not in [o.value for o in options]:
            options.insert(0, Opt(current, f"{current:<6}(current)"))
        hint = f"Found: {layout_name(*self.detected)}. " if self.detected[0] else ""
        chosen = self.ui.choose("Keyboard layout", options, current, other="Other (type the code)",
                                subtitle=hint + "Any XKB layout code works; the list is just the common ones.")
        if chosen != current:
            a["keyboard.variant"] = ""
        a["keyboard.layout"] = chosen

    def variant(self, section="Keyboard"):
        self.at(section)
        a = self.plan.answers
        layout, current = a["keyboard.layout"], a["keyboard.variant"]
        known = VARIANTS.get(layout, [("", "Standard")])
        options = [Opt(code, f"{(layout + ' ' + code).strip():<14}{name}") for code, name in known]
        if current not in [o.value for o in options]:
            options.append(Opt(current, f"{layout + ' ' + current:<14}(current)"))
        a["keyboard.variant"] = self.ui.choose(f"Which kind of \"{layout}\" keyboard?", options, current,
                                               other="Other (type the variant)")

    def scale(self, section="Screen"):
        self.at(section)
        a = self.plan.answers
        current = a["look.scale"]
        fit = self.rice.screen_scale("fit")
        size = screen_size()
        options = [Opt("fit", "Fit", f"by your screen's resolution: {percent(fit)}" + (f" on this {size} screen" if size else ""))]
        options += [Opt(n, percent(n), "everything larger" if n > 1 else "one pixel is one pixel") for n in (1, 1.25, 1.5, 2)]
        if current not in [o.value for o in options] + ["auto"]:
            options.append(Opt(current, percent(current), "current"))
        options.append(Opt("auto", "Auto", "Hyprland decides; often too big on a small sharp laptop screen"))
        chosen = self.ui.choose("How big should everything be drawn?", options, current, other="Other (type a number, e.g. 1.1)",
                                subtitle="Fit keeps a 1080p laptop at 100%. Settings (Super + ,) can change it later.")
        a["look.scale"] = clean_scale(chosen)

    def clock(self):
        self.at("Clock")
        a = self.plan.answers
        options = [Opt(True, "24-hour", "16:05"), Opt(False, "12-hour", "4:05 PM")]
        a["bar.clock24h"] = self.ui.choose("How should the clock read?", options, a["bar.clock24h"])

    def theme_card(self, opt, here):
        ui, t = self.ui, self.themes[opt.value]
        inner = 24
        line = ui.g("─", "-") * inner
        edge = (lambda s: ui.fg(ui.accent, s)) if here else ui.dim
        tl, tr, bl, br, v = (("┏", "┓", "┗", "┛", "┃") if here else ("┌", "┐", "└", "┘", "│")) if ui.unicode \
            else ("+", "+", "+", "+", "|")
        if here and ui.unicode:
            line = "━" * inner
        name = t["name"][:inner - 7]
        mode = t.get("mode", "dark")
        title = pad(" " + (ui.bold(name) if here else name), inner - len(mode) - 1) + ui.dim(mode) + " "
        colours = [t.get("desk", t["bg"]), t.get("title", t["accent"])] + list(t.get("fills", []))[:5]
        sw = " " + ui.swatch(colours[:7], 3) if ui.colour else " " + t.get("pattern", {}).get("kind", "")
        count = len(t.get("wallpapers", []))
        note = " " + ("pictures from yours" if t.get("auto") else f"{count} pictures")
        if opt.value == self.rice.DEFAULT_SETTINGS["theme"]:
            note += ui.dim(" · default")
        return [edge(tl + line + tr), edge(v) + pad(title, inner) + edge(v), edge(v) + pad(sw, inner) + edge(v),
                edge(v) + pad(note, inner) + edge(v), edge(bl + line + br)]

    def theme_preview(self, theme_id):
        t = self.themes.get(theme_id, {})
        out = [self.ui.bold(t.get("name", theme_id)) + "  " + self.ui.dim(t.get("description", ""))]
        return out

    def theme(self):
        self.at("Theme")
        options = [Opt(t, self.themes[t]["name"]) for t in self.themes]
        chosen = self.ui.grid("Colour theme", options, self.plan.answers["theme"], self.theme_card,
                              subtitle="A theme changes colours and wallpapers, never the layout. Switch any time with Super + Shift + T.",
                              preview=self.theme_preview)
        self.plan.answers["theme"] = chosen if chosen in self.themes else self.plan.answers["theme"]

    def position(self):
        self.at("Bar")
        ui, a = self.ui, self.plan.answers
        body = []
        if not ui.arrows:   # no live preview without arrow keys: show all four at once
            arts = [bar_art(ui, p, a["bar.shape"]) for p, _ in POSITIONS]
            body = ["  ".join(x[i] for x in arts) for i in range(7)]
            body.append("  ".join(f"{i + 1}) {p}".ljust(26) for i, (p, _) in enumerate(POSITIONS)).rstrip())
        options = [Opt(p, p, hint) for p, hint in POSITIONS]
        a["bar.position"] = ui.choose("Where does the bar sit?", options, a["bar.position"], body=body,
                                      preview=lambda p: bar_art(ui, p, a["bar.shape"]))

    def shape(self):
        self.at("Bar")
        ui, a = self.ui, self.plan.answers
        table = str.maketrans({"#": "█", "-": "─", "(": "▐", ")": "▌"}) if ui.unicode else {}
        options = [Opt(s, s, (ui.fg(ui.accent, BAR_ACROSS[s].translate(table)) + "  " if not ui.arrows else "") + ui.dim(hint))
                   for s, hint in SHAPES]
        a["bar.shape"] = ui.choose("What shape is it?", options, a["bar.shape"],
                                   preview=lambda s: bar_art(ui, a["bar.position"], s))

    def agents(self):
        self.at("Agents")
        a, p = self.plan.answers, self.plan
        where = {"claude-code": "hooks in ~/.claude/settings.json (a backup is kept)",
                 "codex": "hooks in ~/.codex/hooks.json; run /hooks in Codex once to trust them"}
        options = [Opt("adapter:" + x, label, where[x], "Coding agents found here") for x, label, _ in self.found_adapters]
        options += [Opt("game.enabled", "Game layer", "levels, titles, quests and badges; XP only from real work", "Extras"),
                    Opt("agents.approve", "Allow and Deny on the desktop", "answer an agent's permission question without the terminal", "Extras"),
                    Opt("agents.sound", "Chime", "a soft sound when an agent needs you or fails", "Extras")]
        ticked = ["adapter:" + x for x in p.adapters] + [k for k in ("game.enabled", "agents.approve", "agents.sound") if a[k]]
        subtitle = "Agents show their state in the island, on window borders and in the Party window (Super + A)."
        if not self.found_adapters:
            subtitle += " No Claude Code or Codex was found; `hotcoffee agent install claude-code` adds one later."
        chosen = self.ui.choose("Coding agents and the game layer", options, ticked, multi=True, subtitle=subtitle,
                                eof_default=[k for k in ticked if not k.startswith("adapter:")])  # never wire agents unasked
        p.adapters = [c.split(":", 1)[1] for c in chosen if c.startswith("adapter:")]
        for k in ("game.enabled", "agents.approve", "agents.sound"):
            a[k] = k in chosen

    def program(self, key, title):
        self.at("Programs")
        a = self.plan.answers
        current = a[key]
        names = [c for c in APPS[key] if shutil.which(c)]
        if current not in names:
            names.insert(0, current)
        options = [Opt(n, n, "installed" if shutil.which(n) else
                       ("installed with the packages" if n in self.plan.packages or n in P.packages_of_apps(self.plan.apps, self.catalogue)
                        else "not installed")) for n in names]
        a[key] = self.ui.choose(title, options, current, other="Other (type the command)",
                                subtitle="What the keys and the bar open. Settings (Super + ,) can change it later.")

    def dep_preview(self, package):
        row = next((r for r in self.deps if r["package"] == package), None)
        info = self.info.get(package, {})
        ui = self.ui
        where = f"Arch {info['repo']} repository, with pacman" if info.get("repo") else "not in your package lists"
        out = [ui.bold(package) + "  " + ui.dim(row["purpose"] if row else ""),
               f"From      {where}",
               "Status    " + ("installed already" if info.get("installed") else
                              f"to download, {P.human(info.get('download')) or 'size unknown'}")]
        if row and row["required"]:
            out.append(ui.dim("Needed: the desktop does not start without it."))
        return out

    def packages(self):
        self.at("Packages")
        options = []
        for package, purpose, group, _ in P.DEPS:
            status = self.pkg_status(package)
            hint = self.ui.dim(purpose) + "  " + (self.ui.good(status) if status == "installed" else self.ui.dim(status))
            options.append(Opt(package, package, hint, "Needed" if group == "needed" else "Recommended: each one is a feature",
                               locked=group == "needed"))
        chosen = self.ui.choose("Packages from the Arch repos", options, self.plan.packages, multi=True,
                                subtitle="All are from Arch's own repositories, installed with one sudo pacman that asks your password.",
                                preview=self.dep_preview, eof_default=[])
        self.plan.packages = [p for p in P.DEP_NAMES if p in chosen]

    def app_preview(self, app_id):
        ui, app = self.ui, self.catalogue[app_id]
        out = [ui.bold(app["name"]) + "  " + ui.dim(app["what"])]
        for where, what, size in P.app_sources(app, self.info):
            out.append(f"From      {where}: {what}" + (f" ({P.human(size)})" if size else ""))
        if app.get("multilib") and not self.multilib:
            out.append(ui.warn("Needs the multilib repository: uncomment [multilib] in /etc/pacman.conf first."))
        out.append(f"Theme     {app['themed']}")
        out.append("Status    " + ("installed already" if self.app_here(app_id) else "not installed"))
        return out

    def apps(self):
        self.at("Apps")
        options = []
        for app in self.apps_mod.CATALOGUE:
            sources = sorted({where for where, _, _ in P.app_sources(app, self.info)})
            here = self.app_here(app["id"])
            hint = self.ui.dim(app["what"]) + "  " + (self.ui.good("installed") if here else self.ui.dim(", ".join(sources)))
            options.append(Opt(app["id"], app["name"], hint))
        chosen = self.ui.choose("Apps, each in the theme's colours", options, self.plan.apps, multi=True,
                                subtitle="Ticked: the apps of the Default setup. The panel below says where each one comes from.",
                                preview=self.app_preview, eof_default=[])
        self.plan.apps = chosen

    def wall_preview(self, theme_id):
        ui = self.ui
        pics = P.theme_pictures(self.themes[theme_id], self.manifest)
        here = {p.stem for p in self.rice.theme_wallpapers(theme_id)} if theme_id != "auto" else set()
        cols, _ = ui.size()
        out = [ui.bold(self.theme_name(theme_id)) + ui.dim(f"  {len(pics)} pictures from wallhaven.cc, "
                                                           f"into ~/.local/share/{RICE_ID}/wallpapers/{theme_id}")]
        cells = []
        for wall_id, info in pics:
            mark = ui.good(ui.g("✓", "ok")) if wall_id in here else ui.dim(ui.g("↓", "+"))
            size = P.human(info.get("bytes")) or ""
            cells.append(f"{mark} {wall_id}  {info.get('resolution', ''):<9} {size:>6}  {ui.dim(P.credit(info))}")
        two = cols >= 130 and len(cells) > 6
        if two:
            half = (len(cells) + 1) // 2
            for i in range(half):
                right = cells[half + i] if half + i < len(cells) else ""
                out.append(pad(cells[i], 60) + right)
        else:
            out += cells
        out.append(ui.dim("Each picture's page: https://wallhaven.cc/w/<id>. Who made it is kept next to it in SOURCES.txt."))
        return out

    def wallpapers(self):
        self.at("Wallpapers")
        options = []
        total = 0
        for theme_id, t in self.themes.items():
            if theme_id == "auto":
                continue
            pics = P.theme_pictures(t, self.manifest)
            size = sum(info.get("bytes", 0) for _, info in pics)
            total += size
            have = len(self.rice.theme_wallpapers(theme_id))
            hint = self.ui.dim(f"{len(pics)} pictures, {P.human(size)}") + (self.ui.good(f"  {have} here already") if have else "")
            options.append(Opt(theme_id, t["name"], hint))
        chosen = self.ui.choose("Wallpapers to download now", options, self.plan.wallpapers, multi=True,
                                subtitle=f"From wallhaven.cc ({P.human(total)} for all). A theme you skip gets its pictures "
                                         "the first time you use it.",
                                preview=self.wall_preview, eof_default=[])
        first = self.plan.answers["theme"]
        self.plan.wallpapers = ([first] if first in chosen else []) + [c for c in chosen if c != first]

    def extras_preview(self, what):
        if what == "greeter":
            return [self.ui.bold("Login screen") + self.ui.dim("  the theme's own login screen, through greetd"),
                    "From      Arch extra: greetd, cage. Its files go to /var/lib/hotcoffee-greeter.",
                    "Safety    your current login screen stays installed; if this one fails it falls back to a",
                    "          text login. You switch over yourself after a test: hotcoffee greeter test, then enable."]
        return [self.ui.bold("Boot splash") + self.ui.dim("  the theme's colours while the computer starts"),
                "From      Arch extra: plymouth. The theme goes to /usr/share/plymouth/themes/hotcoffee.",
                "Safety    nothing changes how the computer boots until you run hotcoffee splash enable",
                "          (it adds the splash to the boot image; hotcoffee splash disable takes it out)."]

    def extras(self):
        self.at("Extras")
        options = [Opt("greeter", "Login screen", "off in Default; set up now, switched on by you after a test"),
                   Opt("splash", "Boot splash", "off in Default; set up now, switched on by you")]
        ticked = [k for k in ("greeter", "splash") if getattr(self.plan, k)]
        chosen = self.ui.choose("Login screen and boot splash", options, ticked, multi=True,
                                subtitle="Both touch system files (with sudo), so both are off unless you tick them.",
                                preview=self.extras_preview, eof_default=[])
        self.plan.greeter, self.plan.splash = "greeter" in chosen, "splash" in chosen

    # ----- the list of everything -----
    def plan_lines(self):
        return plan_lines(self.ui, self.plan, self)

    def review(self):
        self.at("Review")
        word = "Install" if self.mode == "install" else "Apply"
        buttons = [("go", f"{word} (dry run)" if self.dry else word), ("back", "Go back"), ("cancel", "Cancel")]
        subtitle = "Every package, app and wallpaper, and where each one comes from. Tab jumps to the next part."
        lines = self.plan_lines()
        marks = [i for i, line in enumerate(lines) if line and not line.startswith(" ")]
        answer = self.ui.page("Here is everything that will happen", lines, buttons, "go",
                              subtitle=subtitle, eof_default="go", marks=marks)
        if answer == "back":
            raise Back()
        if answer == "cancel":
            raise Quit()

    def run(self):
        try:
            while True:
                way = self.welcome()
                if way == "default":
                    self.use_default()
                    steps = [self.check, self.review]
                else:
                    self.use_custom()
                    steps = [self.layout, self.variant, self.scale, self.clock, self.theme, self.position, self.shape,
                             self.agents,
                             lambda: self.program("apps.terminal", "Terminal"),
                             lambda: self.program("apps.files", "File manager"),
                             lambda: self.program("apps.browser", "Browser"),
                             self.packages, self.apps, self.wallpapers, self.extras, self.review]
                i = 0
                while 0 <= i < len(steps):
                    try:
                        steps[i]()
                        i += 1
                    except Back:
                        i -= 1
                if i >= len(steps):
                    return self.plan
        finally:
            self.ui.leave()


def plan_lines(ui, plan, w):
    """The review page: every choice, file, package, app and wallpaper, with where it comes from."""
    a = plan.answers
    rice = w.rice
    tick, skip, down = ui.good(ui.g("✓", "ok")), ui.dim(ui.g("·", "-")), ui.fg(ui.accent, ui.g("↓", "+"))
    out = []

    def section(title, note=""):
        if out:
            out.append("")
        out.append(ui.bold(ui.fg(ui.accent, title.upper())) + ("  " + ui.dim(note) if note else ""))

    def row(name, value, width=12):
        out.append(f"  {ui.fg(ui.soft, name.ljust(width))} {value}")

    theme = w.themes[a["theme"]]
    catalogue = w.catalogue
    wanted = plan.all_packages(catalogue, w.multilib)
    missing = [p for p in wanted if not w.info.get(p, {}).get("installed")]
    size = sum(w.info.get(p, {}).get("download", 0) for p in missing)
    new_apps = [x for x in plan.apps if not w.app_here(x)]
    glance_pics = [(t, i, info) for t in plan.wallpapers if t in w.themes for i, info in P.theme_pictures(w.themes[t], w.manifest)]
    glance_have = {t: {p.stem for p in rice.theme_wallpapers(t)} for t in plan.wallpapers if t in w.themes}
    glance_get = [info.get("bytes", 0) for t, i, info in glance_pics if i not in glance_have[t]]
    section("At a glance")
    row("Theme", f"{theme['name']}, the bar {a['bar.shape']} along the {a['bar.position']}")
    row("Packages", f"{len(wanted)} from the Arch repos: " + (f"{len(missing)} to install ({P.human(size)})" if missing
                                                              else "all installed already"))
    row("Apps", f"{len(plan.apps)}: " + (f"{len(new_apps)} to install" if new_apps else "all installed already"))
    row("Wallpapers", f"{len(glance_pics)} from wallhaven.cc: " + (f"{len(glance_get)} to download ({P.human(sum(glance_get))})"
                                                                     if glance_get else "all here already" if glance_pics else "none now"))
    row("Login, boot", ("login screen " + ("on" if plan.greeter else "off")) + ", " + ("boot splash " + ("on" if plan.splash else "off")))
    section("Your choices", "Default: HotCoffee as it ships" if plan.mode == "default" else "Custom")
    row("Keyboard", layout_name(a["keyboard.layout"], a["keyboard.variant"]))
    row("Screen", w.scale_text(a["look.scale"]))
    row("Clock", "24-hour" if a["bar.clock24h"] else "12-hour")
    row("Theme", f"{theme['name']}  " + ui.swatch([theme.get("desk", theme["bg"]), theme.get("title", theme["accent"])]
                                                  + list(theme.get("fills", []))[:5]))
    row("Bar", f"{a['bar.shape']}, {a['bar.position']}")
    labels = {x: label for x, label, _ in ADAPTERS}
    on = lambda v: "on" if v else "off"
    row("Agents", (", ".join(labels[x] for x in plan.adapters) + " report to the desktop") if plan.adapters
        else "no agent hooks")
    row("", f"game layer {on(a['game.enabled'])} · Allow/Deny {on(a['agents.approve'])} · chime {on(a['agents.sound'])}")
    row("Programs", f"terminal {a['apps.terminal']} · files {a['apps.files']} · browser {a['apps.browser']}")

    section("Files in your home folder", "anything replaced is backed up first; ./uninstall.sh puts it back")
    entry = Path(rice.CONFIG_DIR.parent) / "hypr" / "hyprland.lua"
    files = [(rice.SETTINGS, "your settings")]
    if w.mode == "install":
        files += [(Path.home() / ".local/bin" / RICE_ID, f"the {RICE_ID} command"),
                  (entry, f"a few lines that point Hyprland at {ui.short(str(REPO))}/hypr" + (" (yours is backed up)" if entry.exists() else "")),
                  (Path(rice.CONFIG_DIR.parent) / "kitty" / "kitty.conf", "one line for the theme's terminal colours")]
    files += [(rice.STATE_DIR, "generated colours and state")]
    for path, what in files:
        out.append(f"  {ui.short(str(path)):<46} {ui.dim(what)}")

    section("Packages", "from Arch's own repositories (core, extra, multilib) with sudo pacman; no AUR, no Flatpak")
    if missing:
        out.append(f"  {len(wanted)} wanted: {len(wanted) - len(missing)} installed already, {len(missing)} to download"
                   + (f" ({P.human(size)}, plus what they need)" if size else ""))
    else:
        out.append(f"  {len(wanted)} wanted, every one installed already: pacman is not run")
    deps = {d[0]: d for d in P.DEPS}
    for package in wanted:
        info = w.info.get(package, {})
        mark = tick if info.get("installed") else down
        repo = info.get("repo") or "?"
        why = deps[package][1] if package in deps else next(
            (f"for {app['name']}" for app in catalogue.values() if package in app.get("packages", []) and app["id"] in plan.apps),
            "for the login screen" if package in P.GREETER_PACKAGES else "for the boot splash")
        state = "installed" if info.get("installed") else P.human(info.get("download")) or ""
        out.append(f"  {mark} {package:<26} {pad(ui.dim(repo), 9)}{state:>9}  {ui.dim(why)}")
    skipped = [d[0] for d in P.DEPS if d[0] not in plan.packages]
    if skipped:
        out.append(f"  {skip} " + ui.dim("left out: " + ", ".join(skipped)))

    section("Apps", f"{len(plan.apps)} of {len(catalogue)}, each in the theme's colours")
    for app in w.apps_mod.CATALOGUE:
        chosen = app["id"] in plan.apps
        here = w.app_here(app["id"])
        mark = (tick if here else down) if chosen else skip
        name = app["name"] if chosen else ui.dim(app["name"])
        sources = "; ".join(f"{where}: {what}" for where, what, _ in P.app_sources(app, w.info))
        state = ("installed" if here else "to install") if chosen else "not chosen"
        out.append(f"  {mark} {pad(name, 13)} {pad(ui.dim(state), 11)} {ui.dim(sources)}")
        if chosen and app.get("multilib") and not w.multilib:
            out.append("      " + ui.warn("skipped: turn on [multilib] in /etc/pacman.conf, then run the installer again"))

    manifest = w.manifest
    themes = [t for t in plan.wallpapers if t in w.themes]
    pics = [(t, i, info) for t in themes for i, info in P.theme_pictures(w.themes[t], manifest)]
    here_all = {t: {p.stem for p in rice.theme_wallpapers(t)} for t in themes}
    get = [(t, i, info) for t, i, info in pics if i not in here_all[t]]
    section("Wallpapers", f"from wallhaven.cc into ~/.local/share/{RICE_ID}/wallpapers; never stored in the repo")
    if not themes:
        out.append("  none now: each theme gets its pictures the first time you use it")
    else:
        out.append(f"  {len(pics)} pictures for {len(themes)} themes: {len(pics) - len(get)} here already, {len(get)} to download"
                   + (f" ({P.human(sum(info.get('bytes', 0) for _, _, info in get))})" if get else ""))
    for t in themes:
        out.append("  " + ui.bold(w.theme_name(t)))
        for _, wall_id, info in [x for x in pics if x[0] == t]:
            mark = tick if wall_id in here_all[t] else down
            size = P.human(info.get("bytes")) or ""
            out.append(f"    {mark} {wall_id}  {info.get('resolution', ''):<9} {size:>6}  {P.credit(info):<24} "
                       + ui.dim(info.get("page", "")))
    left = [w.theme_name(t) for t in w.themes if t not in themes and t != "auto"]
    if left and themes:
        out.append("  " + skip + " " + ui.dim("later, on first use: " + ", ".join(left)))

    section("Login screen and boot splash", "system files, so off unless chosen")
    row("Login screen", "set up now (greetd + cage from Arch extra); you switch to it after a test" if plan.greeter
        else "off; any time: hotcoffee greeter install", 14)
    row("Boot splash", "set up now (plymouth from Arch extra); you turn it on with hotcoffee splash enable" if plan.splash
        else "off; any time: hotcoffee splash install", 14)

    section("Afterwards")
    out.append("  Log out and pick Hyprland on the login screen. Super + / shows every key; Super + , opens Settings.")
    out.append(f"  Change your mind any time: {RICE_ID} setup asks again, ./uninstall.sh takes it all back out.")
    return out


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


def sudo_prefix():
    """How root commands are run: `sudo` in your terminal (HOTCOFFEE_SUDO stands in for it in tests)."""
    if os.geteuid() == 0:
        return []
    return (os.environ.get("HOTCOFFEE_SUDO") or "sudo").split()


class Steps:
    """The install, step by step: each one says what it does and remembers whether it worked."""

    def __init__(self, ui, dry):
        self.ui, self.dry = ui, dry
        self.results = []      # (title, ok, how to try again)
        self.count, self.total = 0, 0

    def begin(self, title):
        self.count += 1
        ui = self.ui
        self.ui.say("")
        self.ui.say(ui.bold(ui.fg(ui.accent, f"[{self.count}/{self.total}] {title}")))

    def end(self, title, ok, retry=""):
        self.results.append((title, ok, retry))

    def summary(self):
        ui = self.ui
        bad = [r for r in self.results if not r[1]]
        ui.say("")
        ui.say(ui.bold("Summary" + (" of the dry run" if self.dry else "")))
        for title, ok, retry in self.results:
            ui.say(f"  {ui.good(ui.g('✓', 'ok')) if ok else ui.bad(ui.g('✗', '!!'))} {title}"
                   + ("" if ok or not retry else ui.dim(f"   try again: {retry}")))
        return not bad


def run_shell(command, dry, say, quiet=False):
    """Run one command (a list), showing it first. True when it worked."""
    shown = " ".join(command)
    say(("  would run: " if dry else "  running: ") + shown)
    if dry:
        return True
    try:
        result = subprocess.run(command, stdout=subprocess.DEVNULL if quiet else None,
                                stderr=subprocess.PIPE if quiet else None, text=True)
    except OSError as error:
        say(f"    could not start it: {error}")
        return False
    if result.returncode != 0:
        say(f"    it stopped with code {result.returncode}"
            + (f": {result.stderr.strip().splitlines()[-1]}" if quiet and result.stderr and result.stderr.strip() else ""))
    return result.returncode == 0


def stream(command, env, say):
    """Run a command and pass every line it prints on, so the install log has it too."""
    try:
        with subprocess.Popen(command, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True) as proc:
            for line in proc.stdout:
                say(line.rstrip())
        return proc.returncode == 0
    except OSError as error:
        say(f"  could not start it: {error}")
        return False


def cmd_install(args, rice, mode):
    ui = UI()
    ui.name = RICE_NAME
    ui.title = "installer" if mode == "install" else "setup, again"
    dry = args.dry_run
    if dry:
        ui.badge = "DRY RUN"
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
    from hub import apps as catalogue
    extras = [x.strip() for x in (args.apps or "").split(",") if x.strip()]
    if any(x not in catalogue.BY_ID for x in extras):
        sys.exit(f"Unknown app in --apps. Available: {', '.join(catalogue.BY_ID)}")
    walls = None if args.wallpapers is None else [x.strip() for x in args.wallpapers.split(",") if x.strip()]
    if walls and walls not in (["all"], ["none"], ["theme"]) and any(w not in rice.theme_ids() for w in walls):
        sys.exit(f"Unknown theme in --wallpapers. Use all, theme, none or theme ids: {', '.join(rice.theme_ids())}")
    asking = not flags and not args.yes and not args.default and args.apps is None and args.wallpapers is None
    detected = detect_layout() if ("keyboard.layout" not in flags) else ("", "")
    defaults = default_answers(user, rice.load_settings(), detected)

    if asking:
        wizard = Wizard(ui, rice, user, dict(defaults), mode, dry=dry, detected=detected)
        try:
            chosen = wizard.run()
        except (Quit, KeyboardInterrupt):
            ui.leave()
            ui.say("Cancelled. Nothing was changed.")
            return 1
        records = {"adapters": chosen.adapters, "apps": chosen.apps, "mode": chosen.mode}
    else:
        wizard = Wizard(ui, rice, user, dict(defaults), mode, dry=dry, detected=detected)   # asks nothing
        chosen = wizard.plan
        if args.default:
            wizard.use_default()
            chosen.answers.update(flags)
            chosen.wallpapers = P.default_wallpapers(list(wizard.themes), chosen.answers["theme"])
        elif args.yes:
            chosen.answers = {**defaults, **flags}
        else:
            chosen.answers = dict(flags)
            if get_path(user, "keyboard.layout") is None and "keyboard.layout" not in flags:
                # a first install always gets a keyboard layout, as it always has
                chosen.answers["keyboard.layout"] = defaults["keyboard.layout"]
                chosen.answers["keyboard.variant"] = defaults["keyboard.variant"]
        if not args.default:   # flags alone: no packages, no apps, no wallpapers unless asked for
            chosen.packages, chosen.apps, chosen.wallpapers, chosen.adapters = [], [], [], []
        if args.packages:
            chosen.packages = list(P.DEP_NAMES)
        if args.no_packages:
            chosen.packages = []
        if args.apps is not None:
            chosen.apps = extras
        if walls is not None:
            theme = chosen.answers.get("theme") or defaults["theme"]
            every = [t for t in rice.theme_ids() if t != "auto"]
            chosen.wallpapers = (P.default_wallpapers(every, theme) if walls == ["all"] else [] if walls == ["none"]
                                 else [theme] if walls == ["theme"] else walls)
        chosen.greeter = chosen.greeter or args.greeter
        chosen.splash = chosen.splash or args.splash
        records = {"adapters": chosen.adapters, "apps": chosen.apps, "mode": chosen.mode} if args.default else {}
        ui.say(f"{'Dry run: ' if dry else ''}{'Installing' if mode == 'install' else 'Setting up'} {RICE_NAME} from {REPO}"
               + (" (Default)" if args.default else ""))
        if args.default or args.show_plan:
            for line in plan_lines(ui, chosen, wizard):
                ui.say("  " + line)
    return carry_out(ui, rice, paths, user, chosen, records, mode, dry, wizard)


def carry_out(ui, rice, paths, user, chosen, records, mode, dry, wizard):
    """Do what the plan says, in an order where every step has what it needs."""
    from hub import apps as catalogue
    say = ui.say
    if not dry:
        try:
            paths.state.mkdir(parents=True, exist_ok=True)
            ui.log = open(paths.state / "install.log", "w")
            ui.log.write(f"{RICE_NAME} {mode} {time.strftime('%Y-%m-%d %H:%M:%S')} from {REPO}\n")
        except OSError:
            ui.log = None
    answers = chosen.answers
    steps = Steps(ui, dry)
    cli = [sys.executable, "-B", str(REPO / "bin" / "rice")]
    wanted = chosen.all_packages(catalogue.BY_ID, P.multilib_on())
    missing = P.missing_of(wanted)
    downloads = [i for i in chosen.apps if catalogue.BY_ID[i].get("download") or catalogue.BY_ID[i].get("webapp")]
    plan_steps = ["files"] + (["packages"] if missing else []) + (["apps"] if downloads else []) + ["theme"] \
        + (["agents"] if chosen.adapters else []) + (["wallpapers"] if chosen.wallpapers else []) \
        + (["greeter"] if chosen.greeter else []) + (["splash"] if chosen.splash else [])
    steps.total = len(plan_steps)
    say("")
    say(ui.bold(ui.fg(ui.accent, f"{RICE_NAME} {'dry run: nothing is written or installed' if dry else 'is being installed'}")))

    # 1. settings and the files in your home folder
    steps.begin("Settings and files in your home folder")
    doer = Doer(paths, dry, say)
    try:
        doer.write_settings(user, merge_answers(user, answers, records))
        if mode == "install":
            doer.link()
            doer.entry()
            doer.kitty()
        doer.save_manifest(chosen.adapters if mode == "install" or paths.manifest.exists() else ())
        steps.end("settings and files", True)
    except OSError as error:
        say(f"  could not write: {error}")
        steps.end("settings and files", False, f"./install.sh")

    # 2. packages: one pacman for everything, so one password
    if "packages" in plan_steps:
        steps.begin(f"Packages from the Arch repos: {len(missing)} to install")
        say("  " + ", ".join(missing))
        if not shutil.which("pacman"):
            say("  pacman was not found. Install these with your own package manager, then run this again.")
            steps.end("packages", False, "sudo pacman -S --needed " + " ".join(missing))
        else:
            if not dry:
                say(ui.dim("  pacman asks for your password and then for a yes."))
            ok = run_shell(sudo_prefix() + ["pacman", "-S", "--needed", *missing], dry, say)
            steps.end("packages", ok, "sudo pacman -S --needed " + " ".join(missing))

    # 3. the apps that are not packages: Vesktop, Spicetify, Claude, the chess.com window
    if "apps" in plan_steps:
        steps.begin("Apps from their own makers: " + ", ".join(catalogue.BY_ID[i]["name"] for i in downloads))
        try:
            ok = catalogue.install(downloads, dry=dry, say=say)
            if "spotify" in downloads and not dry:
                catalogue.setup_spicetify(catalogue.Places(), say=say)
        except Exception as error:   # a failed download must not stop the rest of the install
            say(f"  {error}")
            ok = False
        steps.end("apps", ok, f"{RICE_ID} apps install " + " ".join(downloads))

    # 4. colours for Hyprland, the shell, kitty and every themed app
    steps.begin("Theme: " + wizard.theme_name(answers.get("theme") or rice.load_settings()["theme"]))
    ok = run_shell(cli + ["apply"], dry, say, quiet=True)
    steps.end("theme files", ok, f"{RICE_ID} apply")

    # 5. agents
    if "agents" in plan_steps:
        steps.begin("Coding agents")
        labels = {a: label for a, label, _ in ADAPTERS}
        ok = True
        for adapter in chosen.adapters:
            say(f"  {labels[adapter]}")
            ok = run_shell(cli + ["agent", "install", adapter], dry, say, quiet=True) and ok
        steps.end("agent hooks", ok, f"{RICE_ID} agent install " + " ".join(chosen.adapters))

    # 6. wallpapers, the chosen theme's first
    if "wallpapers" in plan_steps:
        names = ", ".join(wizard.theme_name(t) for t in chosen.wallpapers)
        steps.begin(f"Wallpapers from wallhaven.cc: {names}")
        ok = True
        env = dict(os.environ, HOTCOFFEE_FETCHING="1")   # one apply at the end, not one per theme
        for theme_id in chosen.wallpapers:
            say(ui.dim(f"  {wizard.theme_name(theme_id)}"))
            if dry:
                say(f"  would run: {RICE_ID} wallpaper fetch {theme_id}")
                continue
            before = len(rice.theme_wallpapers(theme_id))
            stream(cli + ["wallpaper", "fetch", theme_id], env, say)
            want = len(wizard.themes.get(theme_id, {}).get("wallpapers", []))
            got = len(rice.theme_wallpapers(theme_id))
            if got < want:
                ok = False
            elif got == before:
                say("  all here already")
        if not dry:
            subprocess.run(cli + ["apply"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        steps.end("wallpapers", ok, f"{RICE_ID} wallpaper fetch all")

    # 7. login screen and 8. boot splash: set up, switched on by you
    if "greeter" in plan_steps:
        steps.begin("Login screen (set up; you switch to it after a test)")
        from hub import greeter
        user_name = os.environ.get("USER") or os.environ.get("LOGNAME") or "you"
        ok = run_shell(sudo_prefix() + ["install", "-d", "-o", user_name, "-m", "755", str(greeter.DIR)], dry, say) \
            and run_shell(cli + ["greeter", "sync"], dry, say, quiet=True)
        if ok:
            say("  To try it, then switch to it:")
            for line in greeter.steps("test") + greeter.steps("enable"):
                say("    " + ui.dim(line))
        steps.end("login screen", ok, f"{RICE_ID} greeter install")

    if "splash" in plan_steps:
        steps.begin("Boot splash (set up; you turn it on)")
        from hub import splash
        ok = run_shell(cli + ["splash", "build"], dry, say, quiet=True)
        target = f"/usr/share/plymouth/themes/{splash.NAME}"
        ok = ok and run_shell(sudo_prefix() + ["rm", "-rf", target], dry, say) \
            and run_shell(sudo_prefix() + ["cp", "-r", str(splash.OUT), "/usr/share/plymouth/themes/"], dry, say) \
            and run_shell(sudo_prefix() + ["plymouth-set-default-theme", splash.NAME], dry, say)
        if ok:
            say("  To turn it on (it goes into the boot image):")
            for line in splash.steps("enable"):
                say("    " + ui.dim(line))
        steps.end("boot splash", ok, f"{RICE_ID} splash install")

    fine = steps.summary()
    still = [r["package"] for r in check_deps() if r["required"] and not r["found"]] if not dry else []
    if dry:
        say("Dry run: nothing was written or changed.")
    elif mode == "install":
        if still:
            say(ui.warn(f"  The desktop still needs: {', '.join(still)}  (sudo pacman -S --needed {' '.join(still)})"))
        say("")
        say(ui.bold("Done." if fine else "Done, with the problems above.")
            + " Log out and pick \"Hyprland\" on the login screen (your other desktops stay there too).")
        say(ui.dim(f"  Super + / lists every key. {RICE_ID} setup asks again; ./uninstall.sh takes it all back out."))
        if ui.log:
            say(ui.dim(f"  The whole install is written down in {paths.state / 'install.log'}"))
    else:
        say("Done. The desktop follows at once.")
    if ui.log:
        ui.log.close()
        ui.log = None
    return 0 if fine else 2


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
    info = P.package_info([r["package"] for r in rows])
    for row in rows:
        mark = "ok     " if row["found"] else "MISSING"
        repo = info.get(row["package"], {}).get("repo") or "?"
        ui.say(f"  {mark} {row['package']:<24} {row['group']:<12} {repo:<8} {row['purpose']}")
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
        p.add_argument("--apps", help="apps to install, e.g. spotify,vscode,discord (see: hotcoffee apps list)")
        p.add_argument("--wallpapers", help="pictures to download now: all, theme (the chosen one's), none, or theme ids")
        p.add_argument("--packages", action="store_true", help="also install the packages the desktop uses (sudo pacman)")
        p.add_argument("--no-packages", action="store_true", help="install no packages, not even with --default")
        p.add_argument("--greeter", action="store_true", help="set up the login screen (you switch to it after a test)")
        p.add_argument("--splash", action="store_true", help="set up the boot splash (you turn it on)")
        p.add_argument("--default", action="store_true",
                       help="ask nothing: HotCoffee as it ships, with every package, app and wallpaper; keyboard and screen detected")
        p.add_argument("--show-plan", action="store_true", help="print the list of everything before doing it")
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
