"""What the installer can put on this computer, where each piece comes from,
and the Default plan, which is HotCoffee exactly as it ships.

Pure data and small lookups: nothing here writes anything. The wizard asks,
this file says what the answers mean.
"""
import json
import re
import shutil
import subprocess
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
MANIFEST = Path(__file__).resolve().parent / "wallpapers.json"

# package, what it is for, group, how to tell it is there (any command, a font family, or a file)
# group: "needed" (the desktop does not start without it) or "recommended" (a feature uses it)
DEPS = [
    ("hyprland", "the window manager", "needed", {"commands": ["Hyprland", "hyprland"]}),
    ("quickshell", "the bar, the island and every window of the desktop", "needed", {"commands": ["qs", "quickshell"]}),
    ("python", "the hotcoffee command", "needed", {"commands": ["python3"]}),
    ("kitty", "the terminal that wears the theme", "needed", {"commands": ["kitty"]}),
    ("ttf-jetbrains-mono-nerd", "the one typeface of the desktop, with its icons", "needed", {"font": "JetBrainsMono Nerd Font"}),
    ("inter-font", "text in GTK apps", "recommended", {"font": "Inter"}),
    ("awww", "wallpapers", "recommended", {"commands": ["awww"]}),
    ("graphicsmagick", "wallpaper and theme thumbnails, the Auto theme", "recommended", {"commands": ["gm"]}),
    ("pipewire", "sound, and the agent chime", "recommended", {"commands": ["pw-play"]}),
    ("wireplumber", "volume keys", "recommended", {"commands": ["wpctl"]}),
    ("networkmanager", "Wi-Fi and the network window", "recommended", {"commands": ["nmcli"]}),
    ("brightnessctl", "brightness keys", "recommended", {"commands": ["brightnessctl"]}),
    ("playerctl", "media keys and the music chip", "recommended", {"commands": ["playerctl"]}),
    ("libnotify", "notices from scripts (notify-send)", "recommended", {"commands": ["notify-send"]}),
    ("grim", "screenshots", "recommended", {"commands": ["grim"]}),
    ("slurp", "screenshots of a region", "recommended", {"commands": ["slurp"]}),
    ("wl-clipboard", "copy and paste for screenshots and pickers", "recommended", {"commands": ["wl-copy"]}),
    ("cliphist", "clipboard history (Super + Shift + V)", "recommended", {"commands": ["cliphist"]}),
    ("wl-clip-persist", "copied text outlives the app it came from", "recommended", {"commands": ["wl-clip-persist"]}),
    ("satty", "drawing on screenshots", "recommended", {"commands": ["satty"]}),
    ("tesseract", "copying the text in a part of the screen", "recommended", {"commands": ["tesseract"]}),
    ("tesseract-data-eng", "English for the text copier", "recommended", {"file": "/usr/share/tessdata/eng.traineddata"}),
    ("hyprpicker", "the colour picker", "recommended", {"commands": ["hyprpicker"]}),
    ("gpu-screen-recorder", "recording the screen", "recommended", {"commands": ["gpu-screen-recorder"]}),
    ("ffmpeg", "thumbnails of your recordings", "recommended", {"commands": ["ffmpeg"]}),
    ("hyprpolkitagent", "password prompts for apps that need root", "recommended",
     {"commands": ["/usr/lib/hyprpolkitagent/hyprpolkitagent"]}),
    ("hypridle", "dim, screen off and sleep when idle", "recommended", {"commands": ["hypridle"]}),
    ("hyprsunset", "night light", "recommended", {"commands": ["hyprsunset"]}),
    ("power-profiles-daemon", "power profiles in quick settings", "recommended", {"commands": ["powerprofilesctl"]}),
    ("udiskie", "USB drives mount with a notice", "recommended", {"commands": ["udiskie"]}),
    ("python-dbus", "pairing Bluetooth devices from the desktop", "recommended", {"python": "dbus"}),
    ("python-gobject", "pairing Bluetooth devices from the desktop", "recommended", {"python": "gi"}),
    ("adw-gtk-theme", "GTK 3 apps in the theme's colours", "recommended", {"file": "/usr/share/themes/adw-gtk3/index.theme"}),
    ("qt6ct", "Qt apps in the theme's colours", "recommended", {"commands": ["qt6ct"]}),
    ("nautilus", "the file manager", "recommended", {"commands": ["nautilus"]}),
    ("xdg-utils", "opening files and links in the right app", "recommended", {"commands": ["xdg-open"]}),
    ("poppler", "page counts in the reading corner", "recommended", {"commands": ["pdfinfo"]}),
    ("github-cli", "GitHub quests and worlds (read-only, through gh)", "recommended", {"commands": ["gh"]}),
    ("khal", "the calendar", "recommended", {"commands": ["khal"]}),
    ("vdirsyncer", "syncing the calendar with Google or Nextcloud", "recommended", {"commands": ["vdirsyncer"]}),
    ("noto-fonts-cjk", "names in Chinese, Japanese or Korean", "recommended", {"font": "Noto Sans CJK"}),
    ("noto-fonts-emoji", "emoji in the emoji picker", "recommended", {"font": "Noto Color Emoji"}),
]
DEP_NAMES = [d[0] for d in DEPS]

# The apps HotCoffee ships with in its Default setup: the ones its owner uses every day.
DEFAULT_APPS = ["spotify", "vscode", "discord", "obsidian", "firefox", "zathura", "mpv", "btop", "cava", "chess", "claude"]

# Where the downloads that are not packages come from
DOWNLOAD_SOURCES = {
    "spicetify": ("GitHub", "github.com/spicetify/cli", "release archive, checksum checked, into ~/.spicetify"),
    "vesktop": ("GitHub", "github.com/Vencord/Vesktop", "release package, checksum checked, into ~/.local/share/hotcoffee/apps"),
    "claude": ("Anthropic", "downloads.claude.ai", "Anthropic's signed Linux package, into ~/.local/share/hotcoffee/apps"),
}

GREETER_PACKAGES = ["greetd", "cage"]
SPLASH_PACKAGES = ["plymouth"]


# ---------- is it here ----------

def installed_fonts():
    try:
        return subprocess.run(["fc-list", ":", "family"], capture_output=True, text=True, timeout=10).stdout
    except (OSError, subprocess.SubprocessError):
        return ""


def python_has(module):
    try:
        return subprocess.run(["python3", "-c", f"import {module}"], capture_output=True, timeout=10).returncode == 0
    except (OSError, subprocess.SubprocessError):
        return False


def check_deps(which=shutil.which, fonts=None, has_module=python_has):
    """[{package, purpose, required, group, found}] for everything the desktop calls."""
    if fonts is None:
        fonts = installed_fonts()
    families = [name.strip() for line in fonts.splitlines() for name in line.split(",")]
    rows = []
    for package, purpose, group, how in DEPS:
        if "font" in how:
            wanted = how["font"]
            found = any(f == wanted or f.startswith(wanted + " ") or (" " in wanted and wanted in f) for f in families)
        elif "file" in how:
            found = Path(how["file"]).exists()
        elif "python" in how:
            found = has_module(how["python"])
        else:
            found = any(which(command) for command in how["commands"])
        rows.append({"package": package, "purpose": purpose, "group": group, "required": group == "needed",
                     "found": found})
    return rows


def run(command, timeout=30):
    try:
        return subprocess.run(command, capture_output=True, text=True, timeout=timeout)
    except (OSError, subprocess.SubprocessError):
        return None


def parse_si(text):
    """{name: {repo, download, installed_size}} from `pacman -Si a b c` (sizes in bytes)."""
    out, block = {}, {}

    def size(value):
        m = re.match(r"([\d.,]+)\s*(B|KiB|MiB|GiB)", value or "")
        if not m:
            return 0
        number = float(m.group(1).replace(",", "."))
        return int(number * {"B": 1, "KiB": 1024, "MiB": 1024 ** 2, "GiB": 1024 ** 3}[m.group(2)])

    def flush():
        if block.get("Name"):
            out.setdefault(block["Name"], {"repo": block.get("Repository", ""), "download": size(block.get("Download Size")),
                                           "installed_size": size(block.get("Installed Size")),
                                           "version": block.get("Version", "")})
    for line in text.splitlines() + [""]:
        if not line.strip():
            flush()
            block = {}
            continue
        name, sep, value = line.partition(":")
        if sep and not line.startswith(" "):
            block[name.strip()] = value.strip()
    return out


def package_info(names):
    """{name: {repo, download, installed, version}} for these packages, from pacman's own lists.
    A name pacman does not know has repo "" (it may be in the AUR, or misspelt)."""
    names = list(dict.fromkeys(n for n in names if n))
    info = {n: {"repo": "", "download": 0, "installed_size": 0, "version": "", "installed": False} for n in names}
    if not names or not shutil.which("pacman"):
        return info
    result = run(["pacman", "-Si", *names])
    for name, row in parse_si(result.stdout if result else "").items():
        if name in info:
            info[name].update(row)
    missing = set(missing_of(names))
    for n in names:
        info[n]["installed"] = n not in missing
    return info


def missing_of(names):
    """The packages of these that are not installed (one pacman call)."""
    names = [n for n in names if n]
    if not names or not shutil.which("pacman"):
        return list(names)
    result = run(["pacman", "-T", *names])
    if result is None:
        return list(names)
    return [line.strip() for line in result.stdout.splitlines() if line.strip()]


def multilib_on(conf="/etc/pacman.conf"):
    try:
        return re.search(r"^\[multilib\]", Path(conf).read_text(), re.M) is not None
    except OSError:
        return False


def human(size):
    if not size:
        return ""
    for unit, step in (("GB", 1e9), ("MB", 1e6), ("kB", 1e3)):
        if size >= step:
            value = size / step
            return f"{value:.1f} {unit}" if value < 10 else f"{value:.0f} {unit}"
    return f"{size} B"


# ---------- wallpapers ----------

def wallpaper_manifest():
    """{wallhaven id: {theme, page, file, uploader, resolution, bytes, source}}: the pictures and who made them."""
    try:
        data = json.loads(MANIFEST.read_text())
        return {k: v for k, v in data.items() if not k.startswith("_") and isinstance(v, dict)} if isinstance(data, dict) else {}
    except (OSError, ValueError):
        return {}


def theme_pictures(theme, manifest):
    """[(id, info)] of a theme, in the theme's own order. Ids missing from the manifest still count."""
    return [(i, manifest.get(i, {"page": f"https://wallhaven.cc/w/{i}"})) for i in theme.get("wallpapers", [])]


def credit(info):
    who = info.get("uploader") or ""
    return "uploader unknown" if who in ("", "deleted") else f"by {who}"


# ---------- apps ----------

def app_sources(app, info):
    """[(where, what, size)] for one catalogue app: every place a piece of it comes from."""
    out = []
    for package in app.get("packages", []):
        row = info.get(package, {})
        repo = row.get("repo") or ("multilib" if app.get("multilib") else "Arch repos")
        out.append((f"Arch {repo}" if row.get("repo") else repo, f"package {package}",
                    0 if row.get("installed") else row.get("download", 0)))
    kind = app.get("download")
    if kind in DOWNLOAD_SOURCES:
        where, url, how = DOWNLOAD_SOURCES[kind]
        out.append((where, f"{url}: {how}", 0))
    if app.get("webapp"):
        name, url = app["webapp"]
        out.append(("made here", f"a Firefox window of its own for {url}", 0))
    return out


def packages_of_apps(ids, catalogue, multilib=True):
    out = []
    for i in ids:
        app = catalogue.get(i)
        if not app or (app.get("multilib") and not multilib):
            continue
        for package in app.get("packages", []):
            if package not in out:
                out.append(package)
    return out


# ---------- the plan ----------

class Plan:
    """Everything one run of the installer will do."""

    def __init__(self, answers, mode="default"):
        self.mode = mode                   # "default" or "custom"
        self.answers = dict(answers)       # dotted setting -> value
        self.adapters = []                 # coding agents whose hooks are added
        self.packages = list(DEP_NAMES)    # packages from DEPS that are wanted
        self.apps = list(DEFAULT_APPS)     # catalogue ids
        self.wallpapers = []               # theme ids whose pictures are downloaded
        self.greeter = False               # set up the login screen
        self.splash = False                # set up the boot splash

    def all_packages(self, catalogue, multilib=True):
        """Every package the plan wants, DEPS first, then the apps', then the login screen's and the splash's."""
        out = [p for p in DEP_NAMES if p in self.packages]
        for p in packages_of_apps(self.apps, catalogue, multilib) + \
                (GREETER_PACKAGES if self.greeter else []) + (SPLASH_PACKAGES if self.splash else []):
            if p not in out:
                out.append(p)
        return out


def default_wallpapers(theme_ids, first):
    """Every theme's pictures, the chosen theme's first (they are the ones shown at once)."""
    ids = [t for t in theme_ids if t != "auto"]
    return ([first] if first in ids else []) + [t for t in ids if t != first]
