"""A pretend home folder with games in every launcher the scanner knows.

    python3 tests/games_fixture.py <folder>     # build it there, then:
    HOTCOFFEE_HOME=<folder> hotcoffee games

The cover files are placeholders (a few bytes): the scanner only needs them to exist.
"""
import hashlib
import json
import sqlite3
import sys
import time
from datetime import datetime, timezone
from pathlib import Path

DAY = 86400
NOW = 1765000000   # a fixed "today", so the order never depends on the clock
WITCHER_ART = "https://images.gog.com/witcher3_square.jpg"
ROCKET_ART = "https://cdn.epicgames.com/sugar/square.jpg"


def write(path, text):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text)
    return path


def manifest(appid, name, played):
    return (f'"AppState"\n{{\n\t"appid"\t\t"{appid}"\n\t"Universe"\t\t"1"\n\t"name"\t\t"{name}"\n'
            f'\t"StateFlags"\t\t"4"\n\t"installdir"\t\t"{name}"\n\t"LastPlayed"\t\t"{played}"\n'
            f'\t"InstalledDepots"\n\t{{\n\t\t"621"\n\t\t{{\n\t\t\t"manifest"\t\t"1"\n\t\t}}\n\t}}\n}}\n')


def build(root, now=NOW):
    root = Path(root)

    def iso(days_ago):   # the way Heroic writes a time
        return datetime.fromtimestamp(now - days_ago * DAY, timezone.utc).strftime("%Y-%m-%dT%H:%M:%S.000Z")

    # ----- Steam: two libraries, three cover layouts, two tools that are not games -----
    steam = root / ".local/share/Steam"
    second = root / "games/SteamLibrary"
    write(steam / "steamapps/libraryfolders.vdf",
          '"libraryfolders"\n{\n\t"0"\n\t{\n\t\t"path"\t\t"%s"\n\t\t"apps"\n\t\t{\n\t\t\t"620"\t\t"1"\n\t\t}\n\t}\n'
          '\t"1"\n\t{\n\t\t"path"\t\t"%s"\n\t}\n}\n' % (steam, second))
    write(steam / "steamapps/appmanifest_620.acf", manifest(620, "Portal 2", now - 40 * DAY))
    write(steam / "steamapps/appmanifest_1145360.acf", manifest(1145360, "Hades", now - 1 * DAY))
    write(steam / "steamapps/appmanifest_413150.acf", manifest(413150, "Stardew Valley", now - 9 * DAY))
    write(steam / "steamapps/appmanifest_1493710.acf", manifest(1493710, "Proton Experimental", now))
    write(steam / "steamapps/appmanifest_228980.acf", manifest(228980, "Steamworks Common Redistributables", 0))
    write(second / "steamapps/appmanifest_367520.acf", manifest(367520, "Hollow Knight", 0))
    cache = steam / "appcache/librarycache"
    write(cache / "620_library_600x900.jpg", "jpg")                       # the old flat layout
    write(cache / "1145360/0a1b2c3d4e5f/library_600x900.jpg", "jpg")      # a folder per game, hashed inside
    write(cache / "413150/library_600x900.jpg", "jpg")                    # a folder per game

    # ----- Heroic: Epic (legendary), GOG, and one added by hand -----
    heroic = root / ".config/heroic"
    write(heroic / "store_cache/legendary_library.json", json.dumps({"library": [
        {"runner": "legendary", "app_name": "Sugar", "title": "Rocket League", "art_square": ROCKET_ART,
         "art_cover": "", "is_installed": True, "install": {"is_dlc": False}},
        {"runner": "legendary", "app_name": "Fortnite", "title": "Fortnite", "art_square": "", "is_installed": False,
         "install": {}},
    ]}))
    write(heroic / "legendaryConfig/legendary/installed.json", json.dumps({"Sugar": {"title": "Rocket League"}}))
    write(heroic / "images-cache" / hashlib.sha256(ROCKET_ART.encode()).hexdigest(), "jpg")
    write(heroic / "store_cache/gog_library.json", json.dumps({"games": [
        {"runner": "gog", "app_name": "1207664663", "title": "The Witcher 3: Wild Hunt", "art_square": WITCHER_ART,
         "is_installed": False, "install": {}},
        {"runner": "gog", "app_name": "1207658924", "title": "Unreal Gold", "art_square": "", "is_installed": False},
    ]}))
    write(heroic / "gog_store/installed.json", json.dumps({"installed": [
        {"appName": "1207664663", "platform": "windows", "install_path": "/games/witcher3"}]}))
    write(heroic / "sideload_apps/library.json", json.dumps({"games": [
        {"runner": "sideload", "app_name": "celesteAbC", "title": "Celeste", "art_square": "", "is_installed": True,
         "install": {"executable": "/games/celeste/Celeste"}}]}))
    write(heroic / "store/timestamp.json", json.dumps({
        "Sugar": {"firstPlayed": "2025-01-01T10:00:00.000Z", "lastPlayed": iso(2.5), "totalPlayed": 90},
        "1207664663": {"firstPlayed": "2025-02-01T10:00:00.000Z", "lastPlayed": iso(16)}}))

    # ----- Lutris: a real sqlite file -----
    lutris = root / ".local/share/lutris"
    lutris.mkdir(parents=True, exist_ok=True)
    (lutris / "pga.db").unlink(missing_ok=True)
    db = sqlite3.connect(lutris / "pga.db")
    db.execute("CREATE TABLE games (id INTEGER PRIMARY KEY, name TEXT, sortname TEXT, slug TEXT, installer_slug TEXT, "
               "parent_slug TEXT, platform TEXT, runner TEXT, executable TEXT, directory TEXT, updated DATETIME, "
               "lastplayed INTEGER, installed INTEGER, installed_at INTEGER, year INTEGER, configpath TEXT, "
               "has_custom_banner INTEGER, has_custom_icon INTEGER, has_custom_coverart_big INTEGER, playtime REAL, "
               "service TEXT, service_id TEXT, discord_id TEXT)")
    rows = [(1, "Guild Wars 2", "guild-wars-2", "wine", now - 3 * DAY, 1),
            (2, "osu!", "osu", "wine", None, 1),
            (3, "Old Uninstalled Game", "old-game", "linux", now - 300 * DAY, 0)]
    db.executemany("INSERT INTO games (id, name, slug, runner, lastplayed, installed) VALUES (?, ?, ?, ?, ?, ?)", rows)
    db.commit()
    db.close()
    write(lutris / "coverart/guild-wars-2.jpg", "jpg")

    # ----- Prism Launcher -----
    prism = root / ".local/share/PrismLauncher"
    write(prism / "instances/1.21 Fabric/instance.cfg",
          "[General]\nConfigVersion=1.2\nInstanceType=OneSix\niconKey=grass\n"
          f"lastLaunchTime={(now - 2 * DAY) * 1000}\nname=Survival World\n")
    write(prism / "instances/instgroups.json", "{}")
    write(prism / "icons/grass.png", "png")

    # ----- plain desktop entries -----
    apps = root / ".local/share/applications"
    entry = "[Desktop Entry]\nType=Application\nName=%s\nExec=%s\nIcon=%s\nCategories=%s\n%s"
    write(apps / "supertuxkart.desktop", entry % ("SuperTuxKart", "supertuxkart %U", "supertuxkart", "Game;ArcadeGame;", ""))
    write(apps / "0ad.desktop", entry % ("0 A.D.", '"/usr/bin/0ad" --fullscreen', "0ad", "Game;StrategyGame;", ""))
    write(apps / "steam.desktop", entry % ("Steam", "steam %U", "steam", "Network;FileTransfer;Game;", ""))
    write(apps / "Portal 2.desktop", entry % ("Portal 2", "steam steam://rungameid/620", "steam_icon_620", "Game;", ""))
    write(apps / "hidden-game.desktop", entry % ("Hidden", "hidden", "", "Game;", "NoDisplay=true\n"))
    write(apps / "editor.desktop", entry % ("Editor", "editor %F", "editor", "Utility;TextEditor;", ""))
    return root


if __name__ == "__main__":
    print(build(sys.argv[1], int(time.time())))   # played "yesterday" counts from today
