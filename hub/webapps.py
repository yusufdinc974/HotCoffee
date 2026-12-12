"""Web apps: a site in its own window, with no browser around it.

Each web app is a small Firefox profile of its own (so it keeps its own
sign-in and never mixes with your browser's tabs) whose toolbars are hidden,
plus a launcher entry with the site's icon. Nothing new has to be installed:
it is the Firefox you already have.

    hotcoffee webapp add "Chess.com" https://www.chess.com
    hotcoffee webapp list | remove chess-com | open chess-com

Keys inside the window: Alt + Left / Right go back and forward, F5 reloads,
Ctrl + Q or Super + Q closes.
"""
import html.parser
import json
import re
import shutil
import subprocess
import sys
import urllib.parse
import urllib.request
from pathlib import Path

AGENT = "Mozilla/5.0 (X11; Linux x86_64; rv:140.0) Gecko/20100101 Firefox/140.0"
PRESETS = {"chess": ("Chess.com", "https://www.chess.com/home")}

USER_JS = """// HotCoffee web app: no first-run pages, no session questions, toolbars hidden by userChrome.css
user_pref("toolkit.legacyUserProfileCustomizations.stylesheets", true);
user_pref("browser.startup.homepage", "{url}");
user_pref("browser.startup.page", 1);
user_pref("browser.aboutwelcome.enabled", false);
user_pref("browser.startup.homepage_override.mstone", "ignore");
user_pref("startup.homepage_welcome_url", "");
user_pref("startup.homepage_override_url", "");
user_pref("datareporting.policy.dataSubmissionPolicyBypassNotification", true);
user_pref("browser.shell.checkDefaultBrowser", false);
user_pref("browser.sessionstore.resume_from_crash", false);
user_pref("browser.tabs.warnOnClose", false);
user_pref("browser.warnOnQuit", false);
user_pref("browser.link.open_newwindow", 3);
user_pref("sidebar.revamp", false);
user_pref("browser.toolbars.bookmarks.visibility", "never");
user_pref("media.autoplay.default", 0);
"""

USER_CHROME = """/* HotCoffee web app: only the page, no tabs or address bar */
#navigator-toolbox { visibility: collapse !important; }
#sidebar-main, #sidebar-box, #sidebar-splitter { display: none !important; }
"""


def tint_css(app_id):
    """The page in the theme's colours: a see-through layer that lends every colour on the page the
    theme's hue (CSS `mix-blend-mode: color`), keeping light and dark as the site made them. Its colour
    comes live from hub/tintserver.py, so a theme change recolours open pages at once."""
    from hub import tintserver
    return f"""/* HotCoffee web app tint. The colour comes live from HotCoffee (127.0.0.1); nothing runs in the page. */
html::after {{
    content: ""; position: fixed; inset: 0; pointer-events: none; z-index: 2147483647;
    background: url("{tintserver.URL}?app={app_id}") 0 0 / 100% 100% no-repeat; mix-blend-mode: color;
}}
"""


def state_file(places):
    return places.state / "hotcoffee" / "webapp-tint.json"


def start_server(places):
    """The colour server, if it is not running yet (it outlives this command)."""
    from hub import tintserver
    if tintserver.listening():
        return
    subprocess.Popen([sys.executable, "-I", str(Path(tintserver.__file__).resolve()), str(state_file(places))],
                     start_new_session=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def slug(name):
    return re.sub(r"[^a-z0-9]+", "-", name.lower()).strip("-") or "webapp"


class IconFinder(html.parser.HTMLParser):
    def __init__(self):
        super().__init__()
        self.icons = []

    def handle_starttag(self, tag, attrs):
        a = dict(attrs)
        rel = (a.get("rel") or "").lower()
        if tag == "link" and "icon" in rel and a.get("href") and "mask" not in rel:
            size = re.match(r"(\d+)", a.get("sizes") or "")
            score = (3 if "apple-touch" in rel else 0) + (2 if a["href"].endswith(".png") else 0) + \
                (int(size.group(1)) / 1000 if size else 0) - (5 if a["href"].endswith(".svg") else 0)
            self.icons.append((score, a["href"]))


def get(url, limit=4 << 20):
    request = urllib.request.Request(url, headers={"User-Agent": AGENT})
    with urllib.request.urlopen(request, timeout=20) as reply:
        return reply.read(limit), reply.geturl()


def fetch_icon(url, dest):
    """The site's best icon (apple-touch-icon first) as a PNG next to the profile; False if none."""
    try:
        page, final = get(url)
        finder = IconFinder()
        finder.feed(page.decode("utf-8", "replace"))
        candidates = [h for _, h in sorted(finder.icons, reverse=True)] + ["/apple-touch-icon.png", "/favicon.ico"]
        for href in candidates:
            try:
                data, _ = get(urllib.parse.urljoin(final, href))
            except OSError:
                continue
            if data[:8] == b"\x89PNG\r\n\x1a\n":
                dest.write_bytes(data)
                return True
            if data[:4] == b"\x00\x00\x01\x00":  # .ico: keep it under its own name
                dest.with_suffix(".ico").write_bytes(data)
                return True
    except (OSError, ValueError):
        pass
    return False


def folders(places):
    return places.data / "hotcoffee" / "webapps", places.data / "applications"


def desktop_name(app_id):
    return f"hotcoffee-webapp-{app_id}.desktop"


def command(app_id, places):
    root, _ = folders(places)
    profile = root / app_id / "profile"
    url = json.loads((root / app_id / "app.json").read_text())["url"]
    wm = f"hotcoffee-{app_id}"
    return ["firefox", "--profile", str(profile), "--class", wm, "--name", wm, url]


def add(name, url, places, app_id=None, say=print):
    if not re.match(r"^https?://", url):
        url = "https://" + url
    app_id = app_id or slug(name)
    root, apps_dir = folders(places)
    folder = root / app_id
    profile = folder / "profile"
    (profile / "chrome").mkdir(parents=True, exist_ok=True)
    (profile / "user.js").write_text(USER_JS.replace("{url}", url))
    (profile / "chrome" / "userChrome.css").write_text(USER_CHROME)
    old = read(folder)
    (folder / "app.json").write_text(json.dumps({"id": app_id, "name": name, "url": url,
                                                 "tint": old.get("tint", True)}, indent=2) + "\n")
    icon = folder / "icon.png"
    if not (icon.exists() or icon.with_suffix(".ico").exists()):
        fetch_icon(url, icon)
    icon_path = icon if icon.exists() else icon.with_suffix(".ico") if icon.with_suffix(".ico").exists() else "web-browser"
    apps_dir.mkdir(parents=True, exist_ok=True)
    exec_line = " ".join(f'"{c}"' if " " in c else c for c in command(app_id, places))
    (apps_dir / desktop_name(app_id)).write_text(
        f"[Desktop Entry]\nType=Application\nName={name}\nComment={url} as an app (HotCoffee web app)\n"
        f"Exec={exec_line}\nIcon={icon_path}\nStartupWMClass=hotcoffee-{app_id}\nCategories=Network;\n"
        f"Keywords=web;app;{app_id};\n")
    say(f"  {name}: in the launcher (Super + Space); its window is hotcoffee-{app_id}")
    return app_id


def read(folder):
    try:
        return json.loads((folder / "app.json").read_text())
    except (OSError, ValueError):
        return {}


def set_tint(app_id, on, places):
    root, _ = folders(places)
    data = read(root / app_id)
    if not data:
        raise SystemExit(f"No web app called {app_id}")
    data["tint"] = on
    (root / app_id / "app.json").write_text(json.dumps(data, indent=2) + "\n")


def describe_tint(app):
    tint = app.get("tint", True)
    return "on" if tint is True else "off" if tint is False else f"{tint}%"


def theme_all(p, places, strength=0.15, serve=True):
    """Every web app: its tint layer, and the colour the server sends (open pages change at once).
    `strength` (0 to 1) is Settings > Theme > Colour over web apps; an app can have its own percent."""
    root, _ = folders(places)
    apps = listing(places)
    own = {}
    for app in apps:
        tint = app.get("tint", True)
        if tint is not True:
            own[app["id"]] = 0 if tint is False else max(0, min(100, int(tint))) / 100
        css = root / app["id"] / "profile" / "chrome" / "userContent.css"
        css.write_text(tint_css(app["id"]))
    path = state_file(places)
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps({"color": p["accent"], "alpha": strength, "apps": own}) + "\n")
    if apps and serve:
        start_server(places)
    return [f"{a['id']} ({describe_tint(a)})" for a in apps]


def remove(app_id, places, say=print):
    root, apps_dir = folders(places)
    (apps_dir / desktop_name(app_id)).unlink(missing_ok=True)
    if (root / app_id).exists():
        shutil.rmtree(root / app_id)
        say(f"  removed {app_id} (its sign-ins too)")


def listing(places):
    root, _ = folders(places)
    out = []
    for path in sorted(root.glob("*/app.json")) if root.exists() else []:
        try:
            out.append(json.loads(path.read_text()))
        except (OSError, ValueError):
            pass
    return out


def open_app(app_id, places):
    subprocess.Popen(command(app_id, places), start_new_session=True,
                     stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
