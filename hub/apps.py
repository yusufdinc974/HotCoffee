"""Common apps the installer offers, and how each one wears the theme.

`CATALOGUE` is the list the installer shows as checkboxes. Installing uses
pacman for what Arch ships (with your password, in your terminal) and a
checked download from the app's own GitHub releases for the two it does not
ship (Vesktop for Discord, Spicetify for Spotify), into your home folder.

`apply(theme, ...)` recolours every catalogue app that is installed. It is
called by `hotcoffee apply`, so changing the theme recolours them too. Most
follow at once (VS Code, Discord, Obsidian, Spotify, cava); the rest on their
next start (Firefox, btop) or next window (zathura, mpv).

Files that are only ours carry MARK. A file of yours that we have to change
(VS Code's settings.json, mpv.conf, zathurarc, cava's config, userChrome.css)
is copied once to `<name>.hotcoffee-backup` first, and only our lines or keys
are touched.
"""
import colorsys
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import tarfile
import tempfile
import urllib.request
from pathlib import Path

from hub import claudeapp
from hub.apptheme import BACKUP, MARK, light, mix, palette, set_ini, write_ours

# id, name, what for, pacman packages, download, commands that show it is installed, how it is themed
CATALOGUE = [
    {"id": "spotify", "name": "Spotify", "what": "music", "packages": ["spotify-launcher"], "download": "spicetify",
     "commands": ["spotify-launcher", "spotify"], "themed": "live, through Spicetify"},
    {"id": "vscode", "name": "VS Code", "what": "code editor (Code - OSS)", "packages": ["code"],
     "commands": ["code", "codium"], "themed": "live"},
    {"id": "discord", "name": "Discord", "what": "chat, through Vesktop", "download": "vesktop",
     "commands": ["vesktop"], "themed": "live"},
    {"id": "obsidian", "name": "Obsidian", "what": "notes", "packages": ["obsidian"],
     "commands": ["obsidian"], "themed": "live, in every vault"},
    {"id": "firefox", "name": "Firefox", "what": "web browser", "packages": ["firefox"],
     "commands": ["firefox"], "themed": "from its next start"},
    {"id": "zathura", "name": "Zathura", "what": "PDF reader, all keyboard", "packages": ["zathura", "zathura-pdf-mupdf"],
     "commands": ["zathura"], "themed": "every new window"},
    {"id": "mpv", "name": "mpv", "what": "video player, all keyboard", "packages": ["mpv"],
     "commands": ["mpv"], "themed": "every new window"},
    {"id": "btop", "name": "btop", "what": "system monitor in the terminal", "packages": ["btop"],
     "commands": ["btop"], "themed": "from its next start"},
    {"id": "cava", "name": "cava", "what": "music visualiser in the terminal", "packages": ["cava"],
     "commands": ["cava"], "themed": "live"},
    {"id": "libreoffice", "name": "LibreOffice", "what": "documents and spreadsheets", "packages": ["libreoffice-fresh"],
     "commands": ["libreoffice", "soffice"], "themed": "through the GTK colours"},
    {"id": "obs", "name": "OBS Studio", "what": "recording and streaming", "packages": ["obs-studio"],
     "commands": ["obs"], "themed": "through the Qt colours"},
    {"id": "chess", "name": "Chess.com", "what": "chess.com in its own window, no browser around it",
     "packages": ["firefox"], "webapp": ("Chess.com", "https://www.chess.com/home"), "commands": [],
     "themed": "the site's own look"},
    {"id": "claude", "name": "Claude", "what": "Anthropic's desktop app: chat, Cowork and Claude Code", "download": "claude",
     "commands": ["claude-desktop"], "themed": "light or dark with the theme; the colours are Anthropic's own"},
    {"id": "steam", "name": "Steam", "what": "games", "packages": ["steam"], "multilib": True,
     "commands": ["steam"], "themed": "not themed: Steam draws its own look"},
]
BY_ID = {app["id"]: app for app in CATALOGUE}

DOWNLOADS = {  # GitHub repo, asset name pattern, where the program ends up
    "vesktop": ("Vencord/Vesktop", r"^vesktop-[\d.]+\.x86_64\.rpm$"),
    "spicetify": ("spicetify/cli", r"^spicetify-[\d.]+-linux-amd64\.tar\.gz$"),
}


class Places:
    """Where things live. Tests point all of it at a sandbox."""

    def __init__(self, config=None, data=None, home=None, cache=None):
        real = Path.home()
        self.home = Path(home or os.environ.get("HOTCOFFEE_HOME") or real)
        self.config = Path(config or os.environ.get("XDG_CONFIG_HOME") or self.home / ".config")
        if not home and not os.environ.get("HOTCOFFEE_HOME") and self.config != real / ".config":
            self.home = self.config.parent   # a sandboxed config never reaches into the real ~/.mozilla and co.
        self.data = Path(data or os.environ.get("XDG_DATA_HOME") or self.home / ".local/share")
        self.cache = Path(cache or os.environ.get("XDG_CACHE_HOME") or self.home / ".cache")
        self.state = Path(os.environ.get("XDG_STATE_HOME") or self.home / ".local/state")
        self.bin = self.home / ".local/bin"
        self.apps = self.data / "hotcoffee" / "apps"
        self.downloads = self.cache / "hotcoffee" / "downloads"


# ---------- is it there ----------

def which(command, places):
    for folder in (places.bin, places.home / ".spicetify"):
        if (folder / command).exists():
            return str(folder / command)
    return shutil.which(command)


def installed(app, places):
    if app.get("webapp"):
        from hub import webapps
        return (folders_of(places)[1] / webapps.desktop_name(app["id"])).exists()
    return any(which(c, places) for c in app["commands"])


def folders_of(places):
    from hub import webapps
    return webapps.folders(places)


def package_installed(package):
    return subprocess.run(["pacman", "-Q", package], capture_output=True).returncode == 0


def multilib_on():
    try:
        return re.search(r"^\[multilib\]", Path("/etc/pacman.conf").read_text(), re.M) is not None
    except OSError:
        return False


def missing_packages(ids):
    out = []
    for i in ids:
        for package in BY_ID[i].get("packages", []):
            if package not in out and not package_installed(package):
                out.append(package)
    return out


def pacman_line(ids):
    packages = missing_packages(ids)
    return "sudo pacman -S --needed " + " ".join(packages) if packages else ""


# ---------- downloads (no root needed) ----------

def github_asset(repo, pattern):
    """(url, file name, sha256) of the newest release asset whose name matches."""
    request = urllib.request.Request(f"https://api.github.com/repos/{repo}/releases/latest",
                                     headers={"Accept": "application/vnd.github+json", "User-Agent": "hotcoffee"})
    with urllib.request.urlopen(request, timeout=30) as reply:
        release = json.load(reply)
    for asset in release.get("assets", []):
        if re.match(pattern, asset["name"]):
            digest = asset.get("digest") or ""
            return asset["browser_download_url"], asset["name"], digest.split(":", 1)[1] if digest.startswith("sha256:") else ""
    raise RuntimeError(f"no download for {repo} matches {pattern}")


def sha256(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for block in iter(lambda: f.read(1 << 20), b""):
            h.update(block)
    return h.hexdigest()


def fetch(url, name, digest, places, say):
    """Download into the cache (resuming a half-done one) and check it against GitHub's sha256."""
    places.downloads.mkdir(parents=True, exist_ok=True)
    final = places.downloads / name
    if final.exists() and digest and sha256(final) == digest:
        return final
    part = final.with_name(name + ".part")
    if part.exists() and digest and sha256(part) == digest:   # a finished download, not yet renamed
        part.rename(final)
        return final
    say(f"  downloading {name}")
    command = ["curl", "-fL", "--retry", "5", "-C", "-", "-o", str(part), url]
    if curl_has_http3():   # some networks slow every TCP download to a crawl and leave QUIC alone
        command.insert(1, "--http3")
    if subprocess.run(command).returncode != 0:
        raise RuntimeError(f"download of {name} failed; run the same step again to resume it")
    if digest and sha256(part) != digest:
        part.unlink()
        raise RuntimeError(f"{name} did not match its checksum; it was deleted")
    part.rename(final)
    return final


def curl_has_http3():
    try:
        return "HTTP3" in subprocess.run(["curl", "--version"], capture_output=True, text=True).stdout
    except OSError:
        return False


def link(target, name, places):
    places.bin.mkdir(parents=True, exist_ok=True)
    path = places.bin / name
    if path.is_symlink() or not path.exists():
        path.unlink(missing_ok=True)
        path.symlink_to(target)


def install_vesktop(places, say):
    url, name, digest = github_asset(*DOWNLOADS["vesktop"])
    package = fetch(url, name, digest, places, say)
    target = places.apps / "vesktop"
    with tempfile.TemporaryDirectory(dir=places.apps.parent) as temp:
        subprocess.run(["bsdtar", "-xf", str(package), "-C", temp], check=True)
        root = Path(temp)
        program = next(root.glob("opt/*/vesktop"))
        if target.exists():
            shutil.rmtree(target)
        shutil.move(str(program.parent), target)
        icons = places.data / "icons" / "hicolor"
        for icon in root.glob("usr/share/icons/hicolor/*/apps/vesktop.png"):
            dest = icons / icon.parent.parent.name / "apps" / icon.name
            dest.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(icon, dest)
    link(target / "vesktop", "vesktop", places)
    desktop = places.data / "applications" / "vesktop.desktop"
    desktop.parent.mkdir(parents=True, exist_ok=True)
    desktop.write_text("[Desktop Entry]\nName=Vesktop\nGenericName=Discord\nComment=Discord, themed by HotCoffee\n"
                       f"Exec={target / 'vesktop'} %U\nIcon=vesktop\nType=Application\n"
                       "Categories=Network;InstantMessaging;Chat;\nStartupWMClass=vesktop\nKeywords=discord;vencord;\n")
    say(f"  Vesktop is in {target}")


def install_spicetify(places, say):
    url, name, digest = github_asset(*DOWNLOADS["spicetify"])
    archive = fetch(url, name, digest, places, say)
    target = places.home / ".spicetify"   # where Spicetify's own installer puts it
    target.mkdir(parents=True, exist_ok=True)
    with tarfile.open(archive) as tar:
        tar.extractall(target, filter="data")
    (target / "spicetify").chmod(0o755)
    link(target / "spicetify", "spicetify", places)
    say(f"  Spicetify is in {target}")


def install(ids, places=None, say=print, dry=False):
    """Install the apps with these ids. Packages go through `sudo pacman` in this terminal."""
    places = places or Places()
    ids = [i for i in ids if i in BY_ID]
    ok = True
    if any(BY_ID[i].get("multilib") for i in ids) and not multilib_on():
        say("  Steam needs the multilib repository: uncomment [multilib] in /etc/pacman.conf, then run this again.")
        ids = [i for i in ids if not BY_ID[i].get("multilib")]
    packages = missing_packages(ids)
    if packages:
        command = ["sudo", "pacman", "-S", "--needed", *packages]
        say("  " + ("would run: " if dry else "running: ") + " ".join(command))
        if not dry and subprocess.run(command).returncode != 0:
            say("  pacman did not finish; nothing else was changed for those packages")
            ok = False
    for i in ids:
        if BY_ID[i].get("webapp"):
            from hub import webapps
            name, url = BY_ID[i]["webapp"]
            if dry:
                say(f"  would add {name} ({url}) as a window of its own")
                continue
            webapps.add(name, url, places, app_id=i, say=say)
    for i in ids:
        kind = BY_ID[i].get("download")
        if kind == "claude":   # also updates it when Anthropic has a newer one
            say(f"  {'would get' if dry else 'getting'} Claude from Anthropic's Linux packages ({claudeapp.SUITE})")
            if dry:
                continue
            try:
                claudeapp.install(places, say, fetch=fetch)
            except (OSError, RuntimeError, ValueError, subprocess.CalledProcessError, StopIteration) as error:
                say(f"  Claude: {error}")
                ok = False
            continue
        if not kind or which(kind, places):
            continue
        say(f"  {'would download' if dry else 'getting'} {kind} from github.com/{DOWNLOADS[kind][0]}")
        if dry:
            continue
        try:
            (install_vesktop if kind == "vesktop" else install_spicetify)(places, say)
        except (OSError, RuntimeError, subprocess.CalledProcessError, StopIteration) as error:
            say(f"  {kind}: {error}")
            ok = False
    return ok


# ---------- colours ----------

def colours(theme):
    """apptheme's palette plus what the apps below want."""
    p = palette(theme)
    fills = theme.get("fills") or [p["accent"]]
    # Panels, side bars and title bars carry the theme's own tint, so a light theme does not read as plain white
    tint = theme.get("title", p["accent"])
    p["window"] = mix(p["window"], tint, 0.3)
    p["card"] = mix(p["window"], tint, 0.35)
    p["view"] = mix(p["view"], tint, 0.08)
    p["border"] = mix(p["window"], p["ink"] if "ink" in p else p["fg"], 0.45)
    p["header"] = tint
    p["header_fg"] = readable(theme.get("ink", p["fg"]) if light(tint) else "#ffffff", tint)
    p["muted"] = readable(p["muted"], p["window"])
    p.update({
        "ink": theme.get("ink", p["fg"]), "fills": fills, "yellow": fills[1] if len(fills) > 1 else p["accent"],
        "select": mix(p["view"], p["accent"], 0.3), "hover": mix(p["window"], p["fg"], 0.08),
        "faint": mix(p["muted"], p["window"], 0.35), "line": mix(p["view"], p["fg"], 0.06),
        "deep": mix(p["window"], "#000000" if p["dark"] else p["fg"], 0.08),
    })
    # A colour readable as text on both the window and the view
    p["accent_text"] = readable(p["accent_text"], p["view"])
    return p


def lum(c):
    def ch(v):
        v /= 255
        return v / 12.92 if v <= 0.03928 else ((v + 0.055) / 1.055) ** 2.4
    r, g, b = (int(c.lstrip("#")[i:i + 2], 16) for i in (0, 2, 4))
    return 0.2126 * ch(r) + 0.7152 * ch(g) + 0.0722 * ch(b)


def contrast(a, b):
    x, y = sorted((lum(a), lum(b)), reverse=True)
    return (x + 0.05) / (y + 0.05)


def readable(colour, background, ratio=4.5):
    """`colour`, pushed towards black or white until it reads on `background`."""
    towards = "#000000" if lum(background) > 0.4 else "#ffffff"
    out = colour
    for step in range(1, 11):
        if contrast(out, background) >= ratio:
            break
        out = mix(colour, towards, step / 10)
    return out


def hsl(c):
    r, g, b = (int(c.lstrip("#")[i:i + 2], 16) / 255 for i in (0, 2, 4))
    h, l, s = colorsys.rgb_to_hls(r, g, b)
    return round(h * 360), round(s * 100), round(l * 100)


def rgb(c):
    return ",".join(str(int(c.lstrip("#")[i:i + 2], 16)) for i in (0, 2, 4))


# ---------- JSON with comments (VS Code, Vesktop) ----------

def load_jsonc(text):
    """Parse JSON that may hold // and /* */ comments and trailing commas."""
    out, i, n = [], 0, len(text)
    while i < n:
        c = text[i]
        if c == '"':
            j = i + 1
            while j < n and text[j] != '"':
                j += 2 if text[j] == "\\" else 1
            out.append(text[i:j + 1])
            i = j + 1
        elif text.startswith("//", i):
            i = text.find("\n", i) if "\n" in text[i:] else n
        elif text.startswith("/*", i):
            end = text.find("*/", i + 2)
            i = n if end < 0 else end + 2
        else:
            out.append(c)
            i += 1
    clean = re.sub(r",(\s*[}\]])", r"\1", "".join(out))
    return json.loads(clean) if clean.strip() else {}


def keep_once(path):
    """Copy a file of yours aside once, before we first change it."""
    backup = path.with_name(path.name + BACKUP)
    if path.exists() and not backup.exists():
        shutil.copy2(path, backup)


def update_json(path, change):
    """Read a (JSONC) settings file, let `change` edit the dict, write it back as JSON."""
    try:
        data = load_jsonc(path.read_text()) if path.exists() else {}
    except (OSError, ValueError):
        return False  # a file we cannot read safely is left alone
    if not isinstance(data, dict):
        return False
    before = json.dumps(data, sort_keys=True)
    change(data)
    if json.dumps(data, sort_keys=True) == before:
        return True
    keep_once(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(data, indent=4, ensure_ascii=False) + "\n")
    return True


def include_line(path, line, comment="#"):
    """Make sure a config file of yours holds one include line of ours."""
    text = path.read_text() if path.exists() else ""
    if line in text:
        return
    keep_once(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text + ("" if not text or text.endswith("\n") else "\n") + f"{comment} {MARK}\n{line}\n")


def remove_include(path, line, comment="#"):
    try:
        text = path.read_text()
    except OSError:
        return
    text = text.replace(f"{comment} {MARK}\n{line}\n", "").replace(line + "\n", "")
    path.write_text(text)


# ---------- the apps ----------

def vscode_colours(p):
    c = {
        "focusBorder": p["accent"], "foreground": p["fg"], "descriptionForeground": p["muted"],
        "widget.border": p["border"], "contrastBorder": p["border"], "selection.background": p["select"],
        "textLink.foreground": p["accent_text"], "textLink.activeForeground": p["accent_text"],
        "button.background": p["accent"], "button.foreground": p["accent_fg"], "button.hoverBackground": mix(p["accent"], p["fg"], 0.15),
        "button.secondaryBackground": p["card"], "button.secondaryForeground": p["fg"],
        "badge.background": p["accent"], "badge.foreground": p["accent_fg"],
        "activityBarBadge.background": p["accent"], "activityBarBadge.foreground": p["accent_fg"],
        "progressBar.background": p["accent"],
        "input.background": p["view"], "input.foreground": p["fg"], "input.border": p["border"],
        "input.placeholderForeground": p["faint"], "dropdown.background": p["view"], "dropdown.border": p["border"],
        "checkbox.background": p["view"], "checkbox.border": p["border"],
        "titleBar.activeBackground": p["header"], "titleBar.activeForeground": p["header_fg"],
        "titleBar.inactiveBackground": p["window"], "titleBar.inactiveForeground": p["muted"], "titleBar.border": p["border"],
        "activityBar.background": p["window"], "activityBar.foreground": p["fg"], "activityBar.inactiveForeground": p["faint"],
        "activityBar.activeBorder": p["accent"], "activityBar.border": p["border"],
        "sideBar.background": p["window"], "sideBar.foreground": p["fg"], "sideBar.border": p["border"],
        "sideBarSectionHeader.background": p["card"], "sideBarSectionHeader.foreground": p["fg"],
        "sideBarTitle.foreground": p["fg"],
        "list.activeSelectionBackground": p["select"], "list.activeSelectionForeground": p["fg"],
        "list.inactiveSelectionBackground": p["hover"], "list.hoverBackground": p["hover"],
        "list.focusOutline": p["accent"], "list.highlightForeground": p["accent_text"],
        "editor.background": p["view"], "editor.foreground": p["fg"],
        "editor.lineHighlightBackground": p["line"], "editor.selectionBackground": p["select"],
        "editorCursor.foreground": p["accent"], "editorLineNumber.foreground": p["faint"],
        "editorLineNumber.activeForeground": p["fg"], "editorIndentGuide.background1": p["line"],
        "editorWidget.background": p["window"], "editorWidget.border": p["border"],
        "editorGroupHeader.tabsBackground": p["window"], "editorGroupHeader.tabsBorder": p["border"],
        "editorGroup.border": p["border"],
        "tab.activeBackground": p["view"], "tab.activeForeground": p["fg"], "tab.activeBorderTop": p["accent"],
        "tab.inactiveBackground": p["window"], "tab.inactiveForeground": p["muted"], "tab.border": p["border"],
        "panel.background": p["window"], "panel.border": p["border"], "panelTitle.activeBorder": p["accent"],
        "terminal.background": p["view"], "terminal.foreground": p["fg"], "terminalCursor.foreground": p["accent"],
        "statusBar.background": p["header"], "statusBar.foreground": p["header_fg"], "statusBar.border": p["border"],
        "statusBar.noFolderBackground": p["header"], "statusBar.debuggingBackground": p["red"],
        "statusBarItem.remoteBackground": p["accent"], "statusBarItem.remoteForeground": p["accent_fg"],
        "quickInput.background": p["window"], "quickInput.foreground": p["fg"],
        "quickInputList.focusBackground": p["select"], "quickInputList.focusForeground": p["fg"],
        "menu.background": p["window"], "menu.foreground": p["fg"], "menu.selectionBackground": p["select"],
        "menu.border": p["border"], "notifications.background": p["window"], "notifications.border": p["border"],
        "scrollbarSlider.background": p["border"] + "66", "scrollbarSlider.hoverBackground": p["border"] + "99",
        "errorForeground": readable(p["red"], p["view"]), "gitDecoration.modifiedResourceForeground": readable(p["blue"], p["view"]),
        "gitDecoration.untrackedResourceForeground": readable(p["green"], p["view"]),
    }
    return c


def theme_vscode(p, places):
    """VS Code and its builds: colours in settings.json, which VS Code re-reads at once."""
    done = []
    folders = [f for f in ("Code - OSS", "Code", "VSCodium") if (places.config / f).exists()]
    if not folders and which("code", places):
        folders = ["Code - OSS"]   # Arch's code, not opened yet
    for folder in folders:
        user = places.config / folder / "User"

        def change(data):
            data["workbench.colorTheme"] = "Dark Modern" if p["dark"] else "Light Modern"
            data["workbench.colorCustomizations"] = vscode_colours(p)
        if update_json(user / "settings.json", change):
            done.append(folder)
    return done


def discord_css(p):
    return f"""/**
 * @name HotCoffee
 * @description {MARK}. Changing the theme rewrites it.
 * @author HotCoffee
 * @version 1.0.0
*/
/* Midnight by refact0r (MIT) carries the layout; HotCoffee only sets its colours */
@import url('https://refact0r.github.io/midnight-discord/build/midnight.css');

body {{
    --font: '';
    --code-font: '';
    --gap: 8px;
    --border-thickness: 1px;
    --top-bar-height: var(--gap);
    --top-bar-button-position: titlebar;
    --custom-window-controls: off;
    --custom-dms-icon: off;
    --small-user-panel: on;
}}

:root {{
    --colors: on;
    --text-0: {p['accent_fg']};
    --text-1: {p['fg']};
    --text-2: {mix(p['fg'], p['muted'], 0.3)};
    --text-3: {mix(p['fg'], p['muted'], 0.5)};
    --text-4: {p['muted']};
    --text-5: {p['faint']};
    --bg-1: {mix(p['window'], p['fg'], 0.16)};
    --bg-2: {mix(p['window'], p['fg'], 0.1)};
    --bg-3: {p['window']};
    --bg-4: {p['view']};
    --hover: {p['hover']};
    --active: {p['select']};
    --active-2: {mix(p['select'], p['accent'], 0.25)};
    --message-hover: {p['line']};
    --accent-1: {p['accent_text']};
    --accent-2: {p['accent']};
    --accent-3: {p['accent']};
    --accent-4: {mix(p['accent'], p['fg'], 0.12)};
    --accent-5: {mix(p['accent'], p['fg'], 0.24)};
    --accent-new: {p['red']};
    --online: {p['green']};
    --dnd: {p['red']};
    --idle: {p['yellow']};
    --streaming: {p['accent']};
    --offline: {p['faint']};
    --border-light: {p['line']};
    --border: {p['border']};
    --border-hover: {p['accent']};
    --button-border: {p['border']};
    --red-1: {p['red']}; --red-2: {p['red']}; --red-3: {p['red']}; --red-4: {p['red']}; --red-5: {p['red']};
    --green-1: {p['green']}; --green-2: {p['green']}; --green-3: {p['green']}; --green-4: {p['green']}; --green-5: {p['green']};
    --blue-1: {p['blue']}; --blue-2: {p['blue']}; --blue-3: {p['blue']}; --blue-4: {p['blue']}; --blue-5: {p['blue']};
    --radius-xs: 0px; --radius-sm: 0px; --radius-md: 0px; --radius-lg: 0px; --radius-xl: 0px;
}}
"""


def theme_discord(p, places):
    """Vesktop: a theme file it watches (so it changes at once), switched on in Vencord's settings."""
    done = []
    for root in (places.config / "vesktop", places.home / ".var/app/dev.vencord.Vesktop/config/vesktop"):
        if not root.exists() and not (root == places.config / "vesktop" and which("vesktop", places)):
            continue
        write_ours(root / "themes" / "hotcoffee.theme.css", discord_css(p))

        def change(data):
            themes = data.setdefault("enabledThemes", [])
            if "hotcoffee.theme.css" not in themes:
                themes.append("hotcoffee.theme.css")
        if not running("vesktop"):  # a running Vesktop writes its settings back over ours
            update_json(root / "settings" / "settings.json", change)
        done.append(str(root))
    return done


def obsidian_css(p):
    h, s, l = hsl(p["accent"])
    return f"""/* {MARK}. Changing the theme rewrites it. */
body, body.theme-light, body.theme-dark {{
    --accent-h: {h}; --accent-s: {s}%; --accent-l: {l}%;
    --color-accent: {p['accent']};
    --background-primary: {p['view']};
    --background-primary-alt: {p['card']};
    --background-secondary: {p['window']};
    --background-secondary-alt: {p['card']};
    --background-modifier-border: {p['border']};
    --background-modifier-border-hover: {p['accent']};
    --background-modifier-hover: {p['hover']};
    --background-modifier-active-hover: {p['select']};
    --text-normal: {p['fg']};
    --text-muted: {p['muted']};
    --text-faint: {p['faint']};
    --text-accent: {p['accent_text']};
    --text-accent-hover: {p['accent_text']};
    --text-on-accent: {p['accent_fg']};
    --text-selection: {p['select']};
    --interactive-accent: {p['accent']};
    --interactive-accent-hover: {mix(p['accent'], p['fg'], 0.12)};
    --titlebar-background: {p['header']};
    --titlebar-background-focused: {p['header']};
    --titlebar-text-color: {p['header_fg']};
    --titlebar-text-color-focused: {p['header_fg']};
    --ribbon-background: {p['window']};
    --ribbon-background-collapsed: {p['window']};
    --tab-container-background: {p['window']};
    --h1-color: {p['accent_text']};
    --link-color: {p['accent_text']};
    --link-external-color: {p['accent_text']};
    --radius-s: 0px; --radius-m: 0px; --radius-l: 0px; --radius-xl: 0px;
}}
"""


def obsidian_vaults(places):
    try:
        data = json.loads((places.config / "obsidian" / "obsidian.json").read_text())
        return [Path(v["path"]) for v in data.get("vaults", {}).values() if v.get("path")]
    except (OSError, ValueError, AttributeError):
        return []


def theme_obsidian(p, places):
    """Every vault Obsidian knows gets a CSS snippet it watches, switched on in its appearance settings."""
    done = []
    for vault in obsidian_vaults(places):
        conf = vault / ".obsidian"
        if not conf.is_dir():
            continue
        write_ours(conf / "snippets" / "hotcoffee.css", obsidian_css(p))

        def change(data):
            snippets = data.setdefault("enabledCssSnippets", [])
            if "hotcoffee" not in snippets:
                snippets.append("hotcoffee")
            data["theme"] = "obsidian" if p["dark"] else "moonstone"
        update_json(conf / "appearance.json", change)
        done.append(str(vault))
    return done


SPICE_KEYS = ["text", "subtext", "main", "main-elevated", "highlight", "highlight-elevated", "sidebar", "player",
              "card", "shadow", "selected-row", "button", "button-active", "button-disabled", "tab-active",
              "notification", "notification-error", "misc"]


def spotify_colours(p):
    return {
        "text": p["fg"], "subtext": p["muted"], "main": p["view"], "main-elevated": p["card"],
        "highlight": p["hover"], "highlight-elevated": p["select"], "sidebar": p["window"], "player": p["window"],
        "card": p["card"], "shadow": p["ink"] if not p["dark"] else "#000000", "selected-row": p["fg"],
        "button": readable(p["accent"], p["view"], 3), "button-active": p["accent"], "button-disabled": p["faint"],
        "tab-active": p["select"], "notification": p["accent"], "notification-error": p["red"], "misc": p["border"],
    }


def spotify_colors_css(colours):
    """The file Spicetify makes from color.ini, written straight away so Spotify can follow live."""
    lines = [":root {"]
    for key in SPICE_KEYS:
        lines.append(f"--spice-{key}: {colours[key]};")
    for key in SPICE_KEYS:
        lines.append(f"--spice-rgb-{key}: {rgb(colours[key])};")
    return "\n".join(lines) + "\n}\n"


SPOTIFY_CSS = f"""/* {MARK}: the retro shape. The colours are in color.ini. */
* {{ border-radius: 0 !important; }}
.main-nowPlayingBar-container, .Root__nav-bar, .Root__main-view, .Root__right-sidebar {{
    border: 1px solid var(--spice-misc) !important;
}}
"""

SPOTIFY_JS = """// HotCoffee: when the theme changes, colors.css and user.css change on disk; swap them in
(function hotcoffee() {
    const seen = {};
    async function look() {
        for (const name of ["colors.css", "user.css"]) {
            try {
                const reply = await fetch(name + "?t=" + Date.now(), { cache: "no-store" });
                if (!reply.ok) continue;
                const text = await reply.text();
                if (seen[name] !== undefined && seen[name] !== text) {
                    for (const link of document.querySelectorAll(`link[href*="${name}"]`))
                        link.href = name + "?t=" + Date.now();
                }
                seen[name] = text;
            } catch (e) {}
        }
    }
    setInterval(look, 2000);
    look();
})();
"""


def spotify_paths(places):
    install = places.data / "spotify-launcher" / "install" / "usr" / "share" / "spotify"
    for path in (install, Path("/opt/spotify")):
        if (path / "Apps").exists():
            return path
    return None


def spicetify(places, *args):
    program = which("spicetify", places)
    if not program:
        return None
    return subprocess.run([program, "--no-restart", "-q", *args], capture_output=True, text=True,
                          env=dict(os.environ, HOME=str(places.home)))


def theme_spotify(p, places):
    """Spicetify theme files; the live helper in Spotify swaps the colours in without a restart."""
    if not which("spicetify", places):
        return []
    root = places.config / "spicetify"
    colours = spotify_colours(p)
    write_ours(root / "Themes" / "HotCoffee" / "color.ini",
               f"; {MARK}\n[hotcoffee]\n" + "".join(f"{k:<20}= {colours[k].lstrip('#')}\n" for k in SPICE_KEYS))
    write_ours(root / "Themes" / "HotCoffee" / "user.css", SPOTIFY_CSS)
    write_ours(root / "Extensions" / "hotcoffee.js", "// " + MARK + "\n" + SPOTIFY_JS)
    spotify = spotify_paths(places)
    xpui = spotify / "Apps" / "xpui" if spotify else None
    if xpui and (xpui / "colors.css").exists():   # already patched: change the live files too
        (xpui / "colors.css").write_text(spotify_colors_css(colours))
        (xpui / "user.css").write_text(SPOTIFY_CSS)
        return ["live"]
    if spotify and (root / "config-xpui.ini").exists() and (places.config / "spotify" / "prefs").exists() \
            and places.config == Path.home() / ".config" and not os.environ.get("HOTCOFFEE_REPATCHING"):
        # Spotify was updated (spotify-launcher unpacks a fresh copy): patch it again, in the background
        subprocess.Popen([sys.executable, "-B", str(Path(__file__).resolve().parent.parent / "bin" / "rice"),
                          "apps", "setup", "spotify"], start_new_session=True,
                         env=dict(os.environ, HOTCOFFEE_REPATCHING="1"),
                         stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        return ["patching again after a Spotify update"]
    return ["next start"]


def setup_spicetify(places, say=print):
    """First time only: point Spicetify at Spotify, pick our theme and patch Spotify (closes nothing)."""
    spotify = spotify_paths(places)
    if not spotify:
        say("  Spotify is not unpacked yet: start Spotify once, then run: hotcoffee apps setup spotify")
        return False
    prefs = places.config / "spotify" / "prefs"
    if not prefs.exists():
        say("  start Spotify once (it writes its prefs file), then run: hotcoffee apps setup spotify")
        return False
    spicetify(places, "config", "spotify_path", str(spotify), "prefs_path", str(prefs))
    spicetify(places, "config", "current_theme", "HotCoffee", "color_scheme", "hotcoffee",
              "inject_css", "1", "replace_colors", "1", "extensions", "hotcoffee.js")
    result = spicetify(places, "backup", "apply")
    if result and result.returncode != 0:
        result = spicetify(places, "restore", "backup", "apply")  # Spotify updated since the last backup
    ok = bool(result) and result.returncode == 0
    say("  Spotify patched by Spicetify; it wears the theme from its next start" if ok else
        "  Spicetify could not patch Spotify:\n    " + ((result.stdout + result.stderr).strip() if result else ""))
    return ok


def zathura_conf(p):
    rows = {
        "default-bg": p["view"], "default-fg": p["fg"], "statusbar-bg": p["header"], "statusbar-fg": p["header_fg"],
        "inputbar-bg": p["window"], "inputbar-fg": p["fg"], "notification-bg": p["window"], "notification-fg": p["fg"],
        "notification-error-bg": p["red"], "notification-error-fg": p["ink"], "notification-warning-bg": p["yellow"],
        "notification-warning-fg": p["ink"], "highlight-color": p["accent"] + "66", "highlight-active-color": p["accent"] + "aa",
        "completion-bg": p["window"], "completion-fg": p["fg"], "completion-highlight-bg": p["accent"],
        "completion-highlight-fg": p["accent_fg"], "completion-group-bg": p["card"], "completion-group-fg": p["muted"],
        "index-bg": p["view"], "index-fg": p["fg"], "index-active-bg": p["select"], "index-active-fg": p["fg"],
        "recolor-lightcolor": p["view"], "recolor-darkcolor": p["fg"],
    }
    return f"# {MARK}. Changing the theme rewrites it.\n" + "".join(f'set {k} "{v}"\n' for k, v in rows.items()) + \
        "set recolor-keephue true\n"


def theme_zathura(p, places):
    folder = places.config / "zathura"
    write_ours(folder / "hotcoffee", zathura_conf(p))
    include_line(folder / "zathurarc", "include hotcoffee")
    return ["new windows"]


def theme_mpv(p, places):
    folder = places.config / "mpv"
    bar = p["accent"]
    opts = {"background_color": p["window"], "timecode_color": p["fg"], "title_color": p["fg"],
            "time_pos_color": p["fg"], "buttons_color": p["fg"], "top_buttons_color": p["fg"],
            "held_element_color": bar}
    text = f"# {MARK}. Changing the theme rewrites it.\n" + \
        f"osd-color='{p['fg']}'\nosd-border-color='{p['window']}'\nosd-bar-align-y=0.9\n" + \
        f"background-color='{p['deep']}'\n" + \
        "".join(f"script-opts-append=osc-{k}={v}\n" for k, v in opts.items())
    write_ours(folder / "hotcoffee.conf", text)
    include_line(folder / "mpv.conf", 'include="~~/hotcoffee.conf"')
    return ["new windows"]


def btop_theme(p):
    f = p["fills"]
    rows = {
        "main_bg": p["view"], "main_fg": p["fg"], "title": p["fg"], "hi_fg": readable(p["accent"], p["view"]),
        "selected_bg": p["select"], "selected_fg": p["fg"], "inactive_fg": p["faint"], "graph_text": p["muted"],
        "meter_bg": p["line"], "proc_misc": readable(p["accent"], p["view"]), "cpu_box": p["border"],
        "mem_box": p["border"], "net_box": p["border"], "proc_box": p["border"], "div_line": p["border"],
        "temp_start": p["green"], "temp_mid": p["yellow"], "temp_end": p["red"],
        "cpu_start": p["accent"], "cpu_mid": p["blue"], "cpu_end": p["red"],
        "free_start": p["green"], "free_mid": p["green"], "free_end": p["green"],
        "cached_start": p["blue"], "cached_mid": p["blue"], "cached_end": p["blue"],
        "available_start": f[0], "available_mid": f[0], "available_end": f[0],
        "used_start": p["accent"], "used_mid": p["accent"], "used_end": p["red"],
        "download_start": p["blue"], "download_mid": p["accent"], "download_end": p["red"],
        "upload_start": p["green"], "upload_mid": p["accent"], "upload_end": p["red"],
        "process_start": p["accent"], "process_mid": p["blue"], "process_end": p["red"],
    }
    return f"# {MARK}. Changing the theme rewrites it.\n" + "".join(f'theme[{k}]="{v}"\n' for k, v in rows.items())


def terminal_colours(places):
    """kitty's colours as HotCoffee wrote them: btop and cava live in the terminal, so they use these."""
    out = {}
    try:
        for line in (places.state / "hotcoffee" / "kitty.conf").read_text().splitlines():
            parts = line.split()
            if len(parts) == 2 and re.match(r"^#[0-9a-fA-F]{6}$", parts[1]):
                out[parts[0]] = parts[1]
    except OSError:
        pass
    return out


def terminal_palette(p, places):
    """A palette for terminal apps: kitty's background and text, the theme's accent made readable on it."""
    k = terminal_colours(places)
    if "background" not in k or "foreground" not in k:
        return p
    bg, fg = k["background"], k["foreground"]
    q = dict(p)
    q.update({"view": bg, "window": bg, "fg": fg, "ink": fg,
              "accent": readable(k.get("cursor", p["accent"]), bg, 3),
              "muted": readable(k.get("color8", mix(fg, bg, 0.4)), bg, 3),
              "faint": mix(fg, bg, 0.55), "border": readable(k.get("inactive_border_color", mix(fg, bg, 0.6)), bg, 1.8),
              "select": mix(bg, p["accent"], 0.45), "line": mix(bg, fg, 0.12),
              "red": readable(k.get("color1", p["red"]), bg, 3), "green": readable(k.get("color2", p["green"]), bg, 3),
              "yellow": readable(k.get("color3", p["yellow"]), bg, 3), "blue": readable(k.get("color4", p["blue"]), bg, 3)})
    q["fills"] = [readable(c, bg, 3) for c in p["fills"]]
    return q


def theme_btop(p, places):
    p = terminal_palette(p, places)
    folder = places.config / "btop"
    write_ours(folder / "themes" / "hotcoffee.theme", btop_theme(p))
    conf = folder / "btop.conf"
    text = conf.read_text() if conf.exists() else ""
    if 'color_theme = "hotcoffee"' not in text or "theme_background = True" in text:
        keep_once(conf)
        if re.search(r"^color_theme\s*=.*$", text, re.M):
            text = re.sub(r"^color_theme\s*=.*$", 'color_theme = "hotcoffee"', text, flags=re.M)
        else:
            text += 'color_theme = "hotcoffee"\n'
        # the terminal's own see-through background, not a painted one
        text = re.sub(r"^theme_background\s*=.*$", "theme_background = False", text, flags=re.M)
        conf.parent.mkdir(parents=True, exist_ok=True)
        conf.write_text(text)
    return ["next start"]


def theme_cava(p, places):
    p = terminal_palette(p, places)
    conf = places.config / "cava" / "config"
    text = conf.read_text() if conf.exists() else f"; {MARK}: the [color] section\n"
    keep_once(conf)
    stops = [p["accent"], p["blue"], p["green"], p["yellow"], p["red"]]
    values = {"background": "default", "foreground": f"'{p['accent']}'", "gradient": "1",
              "gradient_count": str(len(stops))}
    values.update({f"gradient_color_{i + 1}": f"'{c}'" for i, c in enumerate(stops)})
    conf.parent.mkdir(parents=True, exist_ok=True)
    conf.write_text(set_ini(text, "color", values))
    subprocess.run(["pkill", "-USR2", "-x", "cava"], capture_output=True)  # cava re-reads its colours
    return ["live"]


def firefox_css(p):
    return f"""/* {MARK}. Changing the theme rewrites it; Firefox reads it when it starts. */
:root {{
    --toolbox-bgcolor: {p['header']} !important;
    --toolbox-bgcolor-inactive: {p['window']} !important;
    --toolbox-textcolor: {p['header_fg']} !important;
    --toolbox-textcolor-inactive: {p['muted']} !important;
    --lwt-accent-color: {p['header']} !important;
    --lwt-text-color: {p['header_fg']} !important;
    --toolbar-bgcolor: {p['window']} !important;
    --toolbar-color: {p['fg']} !important;
    --tab-selected-bgcolor: {p['window']} !important;
    --tab-selected-textcolor: {p['fg']} !important;
    --toolbar-field-background-color: {p['view']} !important;
    --toolbar-field-color: {p['fg']} !important;
    --toolbar-field-focus-background-color: {p['view']} !important;
    --toolbar-field-focus-color: {p['fg']} !important;
    --toolbar-field-focus-border-color: {p['accent']} !important;
    --toolbar-field-border-color: {p['border']} !important;
    --arrowpanel-background: {p['window']} !important;
    --arrowpanel-color: {p['fg']} !important;
    --arrowpanel-border-color: {p['border']} !important;
    --focus-outline-color: {p['accent']} !important;
    --urlbarView-highlight-background: {p['select']} !important;
    --urlbarView-highlight-color: {p['fg']} !important;
    --sidebar-background-color: {p['window']} !important;
    --sidebar-text-color: {p['fg']} !important;
    --tab-border-radius: 0px !important;
    --toolbarbutton-border-radius: 0px !important;
    --arrowpanel-border-radius: 0px !important;
}}
#navigator-toolbox, #titlebar, #TabsToolbar {{ background: {p['header']} !important; color: {p['header_fg']} !important; }}
#navigator-toolbox {{ border-bottom: 1px solid {p['border']} !important; }}
#nav-bar, #PersonalToolbar, #sidebar-box, #sidebar-main {{ background: {p['window']} !important; color: {p['fg']} !important; }}
#urlbar-background {{ background: {p['view']} !important; border: 1px solid {p['border']} !important; border-radius: 0 !important; }}
#urlbar[focused] #urlbar-background {{ border-color: {p['accent']} !important; }}
.tab-background {{ border-radius: 0 !important; }}
.tab-background:is([selected], [multiselected]) {{ background: {p['window']} !important; outline: 1px solid {p['border']} !important; }}
"""


def firefox_content(p):
    return f"""/* {MARK} */
@-moz-document url("about:newtab"), url("about:home"), url("about:blank") {{
    body {{ --newtab-background-color: {p['view']} !important; --newtab-background-color-secondary: {p['window']} !important;
           --newtab-text-primary-color: {p['fg']} !important; background-color: {p['view']} !important; }}
}}
"""


def firefox_profiles(places):
    out = []
    for root in (places.config / "mozilla" / "firefox", places.home / ".mozilla" / "firefox"):
        ini = root / "profiles.ini"
        if not ini.exists():
            continue
        for match in re.finditer(r"^Path=(.+)$", ini.read_text(errors="replace"), re.M):
            path = Path(match.group(1).strip())
            path = path if path.is_absolute() else root / path
            if path.is_dir() and path not in out:
                out.append(path)
    return out


PREF = 'user_pref("toolkit.legacyUserProfileCustomizations.stylesheets", true);'


def theme_firefox(p, places):
    done = []
    for profile in firefox_profiles(places):
        chrome = profile / "chrome"
        write_ours(chrome / "hotcoffee.css", firefox_css(p))
        write_ours(chrome / "hotcoffee-content.css", firefox_content(p))
        for name, ours in (("userChrome.css", "hotcoffee.css"), ("userContent.css", "hotcoffee-content.css")):
            path = chrome / name
            text = path.read_text() if path.exists() else ""
            line = f'@import url("{ours}");'
            if line not in text:
                keep_once(path)
                path.write_text(f"/* {MARK} */\n{line}\n" + text)  # @import has to come first
        include_line(profile / "user.js", PREF, comment="//")
        done.append(profile.name)
    return done


THEMERS = {"vscode": theme_vscode, "discord": theme_discord, "obsidian": theme_obsidian, "spotify": theme_spotify,
           "zathura": theme_zathura, "mpv": theme_mpv, "btop": theme_btop, "cava": theme_cava, "firefox": theme_firefox}


def running(name):
    return subprocess.run(["pgrep", "-x", name], capture_output=True).returncode == 0


def apply(theme, places=None, only=None, webapp_strength=15):
    """Recolour every catalogue app that is installed. Returns {app id: what was done}."""
    places = places or Places()
    p = colours(theme)
    out = {}
    for app_id, themer in THEMERS.items():
        if only and app_id not in only:
            continue
        if not installed(BY_ID[app_id], places):
            continue
        try:
            out[app_id] = themer(p, places)
        except (OSError, ValueError, subprocess.SubprocessError) as error:
            out[app_id] = [f"failed: {error}"]
    if not only or "webapps" in only:
        from hub import webapps
        try:
            out["webapps"] = webapps.theme_all(p, places, strength=webapp_strength / 100,
                                               serve=places.config == Path.home() / ".config")
        except OSError as error:
            out["webapps"] = [f"failed: {error}"]
    return out


def undo(places=None, say=print):
    """Take our files and lines out again; put backed-up files of yours back (for uninstall)."""
    places = places or Places()
    c = places.config
    ours = [c / "zathura" / "hotcoffee", c / "mpv" / "hotcoffee.conf", c / "btop" / "themes" / "hotcoffee.theme",
            c / "vesktop" / "themes" / "hotcoffee.theme.css", c / "spicetify" / "Themes" / "HotCoffee",
            c / "spicetify" / "Extensions" / "hotcoffee.js"]
    ours += [v / ".obsidian" / "snippets" / "hotcoffee.css" for v in obsidian_vaults(places)]
    for profile in firefox_profiles(places):
        ours += [profile / "chrome" / "hotcoffee.css", profile / "chrome" / "hotcoffee-content.css"]
    changed = [c / "zathura" / "zathurarc", c / "mpv" / "mpv.conf", c / "btop" / "btop.conf", c / "cava" / "config"]
    for folder in ("Code - OSS", "Code", "VSCodium"):
        path = c / folder / "User" / "settings.json"
        if path.with_name(path.name + BACKUP).exists():
            changed.append(path)
        elif path.exists():  # a settings file that only ever had our two keys: take them out
            try:
                data = load_jsonc(path.read_text())
                data.pop("workbench.colorCustomizations", None)
                data.pop("workbench.colorTheme", None)
                path.write_text(json.dumps(data, indent=4, ensure_ascii=False) + "\n")
                say(f"  colours taken out of {path}")
            except (OSError, ValueError):
                pass
    for profile in firefox_profiles(places):
        changed += [profile / "chrome" / "userChrome.css", profile / "chrome" / "userContent.css", profile / "user.js"]
    for path in ours:
        if path.exists():
            shutil.rmtree(path) if path.is_dir() else path.unlink()
            say(f"  removed {path}")
    for path in changed:
        backup = path.with_name(path.name + BACKUP)
        if backup.exists():
            shutil.move(backup, path)
            say(f"  restored {path}")
        elif path.exists() and MARK in path.read_text(errors="replace"):
            path.unlink()
            say(f"  removed {path}")
