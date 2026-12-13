"""Tests for the games scanner, on a pretend home folder.   python3 -m unittest discover tests"""
import hashlib
import json
import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(REPO))
sys.path.insert(0, str(REPO / "tests"))

import games_fixture  # noqa: E402
from library import games, media  # noqa: E402


class Scanner(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.TemporaryDirectory()
        cls.home = games_fixture.build(Path(cls.tmp.name) / "home")
        os.environ["HOTCOFFEE_HOME"] = str(cls.home)
        cls.found = games.scan()
        cls.by_id = {g["id"]: g for g in cls.found}

    @classmethod
    def tearDownClass(cls):
        os.environ.pop("HOTCOFFEE_HOME", None)
        cls.tmp.cleanup()

    def test_every_launcher_is_found(self):
        self.assertEqual({g["source"] for g in self.found}, {"steam", "heroic", "lutris", "prism", "desktop"})
        self.assertEqual(len(self.found), 12)

    def test_steam_games_and_second_library(self):
        self.assertEqual(self.by_id["steam:620"]["name"], "Portal 2")
        self.assertEqual(self.by_id["steam:620"]["command"], ["steam", "steam://rungameid/620"])
        self.assertIn("steam:367520", self.by_id)   # lives in the library named in libraryfolders.vdf

    def test_steam_tools_are_not_games(self):
        self.assertNotIn("steam:1493710", self.by_id)   # Proton
        self.assertNotIn("steam:228980", self.by_id)    # redistributables

    def test_steam_cover_layouts(self):
        self.assertTrue(self.by_id["steam:620"]["cover"].endswith("620_library_600x900.jpg"))
        self.assertTrue(self.by_id["steam:1145360"]["cover"].endswith("1145360/0a1b2c3d4e5f/library_600x900.jpg"))
        self.assertTrue(self.by_id["steam:413150"]["cover"].endswith("413150/library_600x900.jpg"))
        self.assertEqual(self.by_id["steam:367520"]["cover"], "")

    def test_heroic(self):
        rocket = self.by_id["heroic:legendary:Sugar"]
        self.assertEqual(rocket["command"], ["xdg-open", "heroic://launch/legendary/Sugar"])
        digest = hashlib.sha256(games_fixture.ROCKET_ART.encode()).hexdigest()
        self.assertTrue(rocket["cover"].endswith("images-cache/" + digest))   # the copy Heroic downloaded
        self.assertGreater(rocket["last_played"], 0)
        witcher = self.by_id["heroic:gog:1207664663"]                          # installed says gog_store
        self.assertEqual(witcher["cover"], games_fixture.WITCHER_ART)          # not downloaded: the address
        self.assertIn("heroic:sideload:celesteAbC", self.by_id)
        self.assertNotIn("heroic:legendary:Fortnite", self.by_id)              # owned, not installed
        self.assertNotIn("heroic:gog:1207658924", self.by_id)

    def test_lutris(self):
        gw = self.by_id["lutris:1"]
        self.assertEqual(gw["command"], ["lutris", "lutris:rungameid/1"])
        self.assertTrue(gw["cover"].endswith("coverart/guild-wars-2.jpg"))
        self.assertEqual(self.by_id["lutris:2"]["last_played"], 0)   # NULL in the database
        self.assertNotIn("lutris:3", self.by_id)                     # not installed

    def test_lutris_database_is_left_alone(self):
        db = self.home / ".local/share/lutris/pga.db"
        before = (db.stat().st_mtime_ns, db.read_bytes())
        games.scan()
        self.assertEqual(before, (db.stat().st_mtime_ns, db.read_bytes()))
        self.assertEqual(sorted(p.name for p in db.parent.iterdir()), ["coverart", "pga.db"])   # no journal files

    def test_prism(self):
        world = self.by_id["prism:1.21 Fabric"]
        self.assertEqual(world["name"], "Survival World")
        self.assertEqual(world["command"], ["prismlauncher", "--launch", "1.21 Fabric"])
        self.assertEqual(world["last_played"], games_fixture.NOW - 2 * games_fixture.DAY)
        self.assertTrue(world["icon"].endswith("icons/grass.png"))

    def test_desktop_entries(self):
        self.assertEqual(self.by_id["desktop:supertuxkart"]["command"], ["supertuxkart"])   # %U dropped
        self.assertEqual(self.by_id["desktop:0ad"]["command"], ["/usr/bin/0ad", "--fullscreen"])
        for skipped in ("steam", "Portal 2", "hidden-game", "editor"):   # launcher, shortcut, hidden, not a game
            self.assertNotIn("desktop:" + skipped, self.by_id)

    def test_newest_played_first_then_by_name(self):
        names = [g["name"] for g in self.found]
        self.assertEqual(names[:4], ["Hades", "Survival World", "Rocket League", "Guild Wars 2"])
        never = [g["name"] for g in self.found if g["last_played"] == 0]
        self.assertEqual(never, sorted(never, key=str.lower))
        self.assertEqual(names[-len(never):], never)

    def test_broken_files_are_skipped(self):
        with tempfile.TemporaryDirectory() as tmp:
            home = games_fixture.build(tmp)
            (home / ".local/share/lutris/pga.db").write_text("not a database")
            (home / ".config/heroic/store_cache/legendary_library.json").write_text("{ half a file")
            (home / ".local/share/Steam/steamapps/appmanifest_1.acf").write_bytes(b"\xff\xfe garbage {{{")
            found = games.scan(home)
            self.assertFalse([g for g in found if g["source"] == "lutris"])
            self.assertTrue([g for g in found if g["source"] == "steam"])
            self.assertIn("heroic:gog:1207664663", {g["id"] for g in found})

    def test_empty_home(self):
        with tempfile.TemporaryDirectory() as tmp:
            self.assertEqual(games.scan(tmp), [])
            self.assertIn("No games found", games.table([]))


class Parsers(unittest.TestCase):
    def test_vdf(self):
        tree = games.parse_vdf('"a"\n{\n\t"b"\t\t"C:\\\\x \\"q\\""\n\t"c"\n\t{\n\t\t"d"\t"1"\n\t}\n\t"e" "2"\n}')
        self.assertEqual(tree, {"a": {"b": 'C:\\x "q"', "c": {"d": "1"}, "e": "2"}})

    def test_exec_words(self):
        self.assertEqual(games.exec_words('env A=1 "my game" --x %f %U'), ["env", "A=1", "my game", "--x"])
        self.assertEqual(games.exec_words('broken "quote'), [])

    def test_pip_box(self):
        monitor = {"x": 0, "y": 0, "width": 1920, "height": 1080, "scale": 1, "reserved": [0, 50, 0, 0]}
        self.assertEqual(media.pip_box(monitor, {}), [1416, 786, 480, 270])
        self.assertEqual(media.pip_box(monitor, {"corner": "top-left", "width": 320, "margin": 10}), [10, 60, 320, 180])
        hidpi = {"x": 1920, "y": 0, "width": 3840, "height": 2160, "scale": 2}
        self.assertEqual(media.pip_box(hidpi, {})[:2], [1920 + 1920 - 24 - 480, 1080 - 24 - 270])


class CommandLine(unittest.TestCase):
    def run_cli(self, home, *words, **env):
        full = {**os.environ, "HOTCOFFEE_HOME": str(home), "XDG_CONFIG_HOME": str(Path(home) / "cfg"),
                "XDG_STATE_HOME": str(Path(home) / "state"), **env}
        return subprocess.run([sys.executable, str(REPO / "bin/rice"), *words], capture_output=True, text=True, env=full)

    def test_json_and_dry_run_launch(self):
        with tempfile.TemporaryDirectory() as tmp:
            home = games_fixture.build(tmp)
            listed = json.loads(self.run_cli(home, "games", "--json").stdout)
            self.assertEqual(len(listed), 12)
            self.assertIn("Portal 2", self.run_cli(home, "games").stdout)
            done = self.run_cli(home, "games", "launch", "steam:620", HOTCOFFEE_DRY_RUN="1",
                                HOTCOFFEE_SYS=str(Path(tmp) / "no-sys"))     # no NVIDIA card
            self.assertEqual(done.returncode, 0, done.stderr)
            self.assertIn("steam steam://rungameid/620", done.stdout)
            log = (Path(home) / "state/hotcoffee/launch.log").read_text()
            self.assertIn("dry-run Portal 2: steam steam://rungameid/620", log)
            self.assertNotEqual(self.run_cli(home, "games", "launch", "steam:1", HOTCOFFEE_DRY_RUN="1").returncode, 0)

    def test_launch_on_nvidia(self):
        with tempfile.TemporaryDirectory() as tmp:
            home = games_fixture.build(tmp)
            sysfs = Path(tmp) / "sys"
            (sysfs / "bus/pci/drivers/nvidia/0000:01:00.0").mkdir(parents=True)
            done = self.run_cli(home, "games", "launch", "steam:620", HOTCOFFEE_DRY_RUN="1", HOTCOFFEE_SYS=str(sysfs))
            self.assertIn("__NV_PRIME_RENDER_OFFLOAD=1", done.stdout)
            self.assertIn("steam steam://rungameid/620", done.stdout)
            settings = Path(home) / "cfg/hotcoffee/settings.json"
            settings.parent.mkdir(parents=True, exist_ok=True)
            settings.write_text(json.dumps({"games": {"gpu": "intel"}}))
            done = self.run_cli(home, "games", "launch", "steam:620", HOTCOFFEE_DRY_RUN="1", HOTCOFFEE_SYS=str(sysfs))
            self.assertNotIn("__NV_PRIME_RENDER_OFFLOAD", done.stdout)


if __name__ == "__main__":
    unittest.main()
