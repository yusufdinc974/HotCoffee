"""The games on this machine, across launchers, for the Games page.

Only reads. Every launcher is optional: what is not there is skipped without
a word. HOTCOFFEE_HOME moves the home folder that is searched (for tests).
"""
import configparser
import hashlib
import json
import os
import re
import shlex
import sqlite3
from datetime import datetime
from pathlib import Path

SOURCES = {"steam": "Steam", "heroic": "Heroic", "lutris": "Lutris", "prism": "Prism", "desktop": "Apps"}
# Things Steam installs beside games: compatibility layers and runtimes
STEAM_TOOLS = re.compile(r"^(Proton\b|Steam Linux Runtime|Steamworks Common|SteamVR$|Steam Controller Configs)", re.I)
# Launchers have Categories=Game too, but they are not games
LAUNCHER_ENTRIES = re.compile(r"(steam|heroic|lutris|prismlauncher|bottles|gamescope|protonup|minigalaxy|gamehub)", re.I)


def home():
    return Path(os.environ.get("HOTCOFFEE_HOME") or Path.home())


def game(source, key, name, command, cover="", icon="", last_played=0):
    return {"id": f"{source}:{key}", "source": source, "launcher": SOURCES[source], "name": name,
            "cover": str(cover or ""), "icon": str(icon or ""), "last_played": int(last_played or 0),
            "command": command}


def first_file(*candidates):
    for path in candidates:
        if path and Path(path).is_file():
            return path
    return ""


def read_json(path):
    try:
        return json.loads(Path(path).read_text(encoding="utf-8", errors="replace"))
    except (OSError, ValueError):
        return None


# ---------- Steam ----------

def parse_vdf(text):
    """Valve's text KeyValues ("key" "value" and "key" { ... }) as nested dicts."""
    def plain(quoted):
        return quoted.replace("\\\\", "\\").replace('\\"', '"')

    root = {}
    stack = [root]
    key = None
    for quoted, brace in re.findall(r'"((?:[^"\\]|\\.)*)"|([{}])', text):
        if brace == "{":
            child = {}
            if key is not None:
                stack[-1][key] = child
            stack.append(child)
            key = None
        elif brace == "}":
            if len(stack) > 1:
                stack.pop()
            key = None
        elif key is None:
            key = plain(quoted)
        else:
            stack[-1][key] = plain(quoted)
            key = None
    return root


def steam_roots(base):
    found = []
    for root in (base / ".local/share/Steam", base / ".steam/steam",
                 base / ".var/app/com.valvesoftware.Steam/.local/share/Steam"):
        try:
            real = root.resolve()
        except OSError:
            continue
        if (real / "steamapps").is_dir() and real not in found:
            found.append(real)
    return found


def steam_cover(root, appid):
    cache = root / "appcache/librarycache"
    flat = first_file(cache / f"{appid}_library_600x900.jpg", cache / f"{appid}_library_600x900.png")
    if flat:
        return flat
    folder = cache / str(appid)   # newer clients: one folder per game, sometimes with a hashed folder inside
    if not folder.is_dir():
        return ""
    for name in ("library_600x900.jpg", "library_600x900.png", "library_capsule.jpg", "header.jpg"):
        hits = sorted(folder.rglob(name))
        if hits:
            return hits[0]
    return ""


def scan_steam(base):
    games = {}
    for root in steam_roots(base):
        libraries = [root / "steamapps"]
        for name in ("steamapps/libraryfolders.vdf", "config/libraryfolders.vdf"):
            try:
                text = (root / name).read_text(encoding="utf-8", errors="replace")
            except OSError:
                continue
            folders = {k.lower(): v for k, v in parse_vdf(text).items()}.get("libraryfolders", {})
            for entry in folders.values() if isinstance(folders, dict) else []:
                # new files: "0" { "path" "..." }; very old ones: "1" "/path"
                path = entry.get("path") if isinstance(entry, dict) else entry
                if path and path.startswith("/") and (Path(path) / "steamapps") not in libraries:
                    libraries.append(Path(path) / "steamapps")
        for library in libraries:
            for manifest in sorted(library.glob("appmanifest_*.acf")):
                try:
                    state = parse_vdf(manifest.read_text(encoding="utf-8", errors="replace")).get("AppState", {})
                except OSError:
                    continue
                appid, name = state.get("appid"), state.get("name")
                if not appid or not name or not appid.isdigit() or STEAM_TOOLS.search(name) or appid in games:
                    continue
                played = state.get("LastPlayed", "0")
                games[appid] = game("steam", appid, name, ["steam", f"steam://rungameid/{appid}"],
                                    cover=steam_cover(root, appid), last_played=played if played.isdigit() else 0)
    return list(games.values())


# ---------- Heroic ----------

def heroic_cover(root, info):
    art = (info.get("overrides") or {}).get("art_square") or info.get("art_square") or info.get("art_cover") or ""
    if art.startswith("file://"):
        art = art[7:]
    if art.startswith(("http://", "https://")):
        # Heroic keeps what it downloaded under the sha256 of the address
        cached = root / "images-cache" / hashlib.sha256(art.encode()).hexdigest()
        return str(cached) if cached.is_file() else art
    return art if art and Path(art).is_file() else ""


def iso_time(text):
    try:
        return int(datetime.fromisoformat(str(text).replace("Z", "+00:00")).timestamp())
    except ValueError:
        return 0


def scan_heroic(base):
    games = []
    for root in (base / ".config/heroic", base / ".var/app/com.heroicgameslauncher.hgl/config/heroic"):
        if not root.is_dir() or games:
            continue
        stamps = read_json(root / "store/timestamp.json") or {}
        installed = set((read_json(root / "legendaryConfig/legendary/installed.json") or {}).keys())
        for name in ("gog_store/installed.json", "nile_config/nile/installed.json"):
            data = read_json(root / name)
            rows = data.get("installed", []) if isinstance(data, dict) else data or []
            installed.update(str(row.get("appName") or row.get("id") or "") for row in rows if isinstance(row, dict))
        libraries = (("legendary", "store_cache/legendary_library.json", "library"),
                     ("gog", "store_cache/gog_library.json", "games"),
                     ("nile", "store_cache/nile_library.json", "library"),
                     ("sideload", "sideload_apps/library.json", "games"))
        for runner, name, key in libraries:
            for info in (read_json(root / name) or {}).get(key) or []:
                app = str(info.get("app_name") or "")
                title = (info.get("overrides") or {}).get("title") or info.get("title")
                if not app or not title or not (info.get("is_installed") or app in installed):
                    continue
                if (info.get("install") or {}).get("is_dlc"):
                    continue
                stamp = (stamps.get(app) or {}).get("lastPlayed", "")
                games.append(game("heroic", f"{runner}:{app}", title, ["xdg-open", f"heroic://launch/{runner}/{app}"],
                                  cover=heroic_cover(root, info), last_played=iso_time(stamp)))
    return games


# ---------- Lutris ----------

def scan_lutris(base):
    games = []
    places = ((base / ".local/share/lutris", base / ".cache/lutris"),
              (base / ".var/app/net.lutris.Lutris/data/lutris", base / ".var/app/net.lutris.Lutris/cache/lutris"))
    for data, cache in places:
        db = data / "pga.db"
        if not db.is_file() or games:
            continue
        try:
            # mode=ro: never create, never write, even while Lutris is running
            link = sqlite3.connect(f"file:{db}?mode=ro", uri=True, timeout=1)
            link.row_factory = sqlite3.Row
            rows = [dict(row) for row in link.execute("SELECT * FROM games")]
            link.close()
        except sqlite3.Error:
            continue
        for row in rows:
            if not row.get("installed") or not row.get("name"):
                continue
            slug = row.get("slug") or ""
            cover = first_file(*(folder / f"{slug}{ext}" for folder in (data / "coverart", cache / "coverart")
                                 for ext in (".jpg", ".png")))
            games.append(game("lutris", row["id"], row["name"], ["lutris", f"lutris:rungameid/{row['id']}"],
                              cover=cover, last_played=row.get("lastplayed")))
    return games


# ---------- Prism Launcher (Minecraft instances) ----------

def scan_prism(base):
    games = []
    for root in (base / ".local/share/PrismLauncher",
                 base / ".var/app/org.prismlauncher.PrismLauncher/data/PrismLauncher"):
        folder = root / "instances"
        if not folder.is_dir() or games:
            continue
        for instance in sorted(p for p in folder.iterdir() if (p / "instance.cfg").is_file()):
            values = {}
            for line in (instance / "instance.cfg").read_text(encoding="utf-8", errors="replace").splitlines():
                key, sep, value = line.partition("=")
                if sep:
                    values[key.strip()] = value.strip()
            icon = first_file(root / "icons" / (values.get("iconKey", "") + ".png"))
            stamp = values.get("lastLaunchTime", "0")   # milliseconds
            games.append(game("prism", instance.name, values.get("name") or instance.name,
                              ["prismlauncher", "--launch", instance.name], icon=icon,
                              last_played=int(stamp) // 1000 if stamp.isdigit() else 0))
    return games


# ---------- desktop entries ----------

def desktop_dirs(base, alone=None):
    dirs = [base / ".local/share/applications", base / ".local/share/flatpak/exports/share/applications"]
    alone = bool(os.environ.get("HOTCOFFEE_HOME")) if alone is None else alone
    if not alone:   # a test home stands alone when games are scanned
        shared = os.environ.get("XDG_DATA_DIRS") or "/usr/local/share:/usr/share"
        dirs += [Path(p) / "applications" for p in shared.split(":") if p]
        dirs.append(Path("/var/lib/flatpak/exports/share/applications"))
    return dirs


def read_entry(path):
    parser = configparser.RawConfigParser(strict=False, interpolation=None)
    parser.optionxform = str
    try:
        parser.read(path, encoding="utf-8")
        return dict(parser["Desktop Entry"])
    except (OSError, configparser.Error, KeyError, UnicodeDecodeError):
        return None


def exec_words(line):
    """An Exec= line as a command, without the %f %U ... placeholders."""
    try:
        words = shlex.split(line)
    except ValueError:
        return []
    return [w.replace("%%", "%") for w in words if not re.fullmatch(r"%[a-zA-Z]", w)]


def find_entry(name, base=None):
    """The desktop entry with this id (with or without .desktop), or None."""
    name = name if name.endswith(".desktop") else name + ".desktop"
    for folder in desktop_dirs(Path(base) if base else home(), alone=False):
        entry = read_entry(folder / name) if (folder / name).is_file() else None
        if entry:
            return entry
    return None


def scan_desktop(base):
    games = {}
    for folder in desktop_dirs(base):
        if not folder.is_dir():
            continue
        for path in sorted(folder.glob("*.desktop")):
            entry = read_entry(path)
            if not entry or path.stem in games:
                continue
            line = entry.get("Exec", "")
            command = exec_words(line)
            categories = [c for c in entry.get("Categories", "").split(";") if c]
            if "Game" not in categories or not command or entry.get("Type", "Application") != "Application":
                continue
            if entry.get("NoDisplay", "").lower() == "true" or entry.get("Hidden", "").lower() == "true":
                continue
            # shortcuts a launcher made for its own games are already in that launcher's list
            if LAUNCHER_ENTRIES.search(path.stem) or re.search(r"steam://|heroic://|lutris:|prismlauncher", line):
                continue
            games[path.stem] = game("desktop", path.stem, entry.get("Name") or path.stem, command,
                                    icon=entry.get("Icon", ""))
    return list(games.values())


# ---------- all together ----------

def scan(base=None):
    """Every game found: the ones played most recently first, the rest by name."""
    base = Path(base) if base else home()
    games = []
    for look in (scan_steam, scan_heroic, scan_lutris, scan_prism, scan_desktop):
        try:
            games += look(base)
        except Exception:   # one launcher's odd file must not hide the others
            continue
    games.sort(key=lambda g: (-g["last_played"], g["name"].lower()))
    return games


def table(games):
    if not games:
        return "No games found. Looked for Steam, Heroic, Lutris, Prism Launcher and apps in the Game category."
    width = max(len(g["name"]) for g in games)
    return "\n".join(f"{g['name']:<{width}}  {g['launcher']:<7} {g['id']}" for g in games)
