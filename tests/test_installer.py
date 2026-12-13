"""Tests for the installer: the Default plan, where things come from, the wallpaper list, the screens.

Everything happens in a temporary HOME; no network, no sudo (a stand-in), no package is installed.
Run: python3 -m unittest tests.test_installer
"""
import importlib.machinery
import importlib.util
import io
import json
import os
import sys
import tempfile
import unittest
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
sys.dont_write_bytecode = True
sys.path.insert(0, str(REPO))

from setup import plan as P   # noqa: E402
from setup import tui         # noqa: E402


def load(name, path):
    loader = importlib.machinery.SourceFileLoader(name, str(path))
    module = importlib.util.module_from_spec(importlib.util.spec_from_loader(name, loader))
    loader.exec_module(module)
    return module


class Sandbox(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.home = Path(self.tmp.name)
        self.old_env = dict(os.environ)
        self.sudo_log = self.home.parent / (self.home.name + "-sudo.log")
        fake = self.home.parent / (self.home.name + "-sudo")
        fake.write_text(f"#!/bin/sh\necho \"$@\" >> {self.sudo_log}\n")
        fake.chmod(0o755)
        self.fake = fake
        os.environ.update(HOME=str(self.home), XDG_CONFIG_HOME=str(self.home / ".config"),
                          XDG_STATE_HOME=str(self.home / ".local/state"), XDG_DATA_HOME=str(self.home / ".local/share"),
                          XDG_CACHE_HOME=str(self.home / ".cache"), HOTCOFFEE_NO_LINK="1", HOTCOFFEE_SUDO=str(fake),
                          HOTCOFFEE_GREETER_DIR=str(self.home / "greeter"))
        os.environ.pop("HYPRLAND_INSTANCE_SIGNATURE", None)
        self.rice = load("rice_installer_test", REPO / "bin" / "rice")
        self.wizard = load("wizard_installer_test", REPO / "setup" / "wizard.py")

    def tearDown(self):
        os.environ.clear()
        os.environ.update(self.old_env)
        self.tmp.cleanup()
        self.fake.unlink(missing_ok=True)
        self.sudo_log.unlink(missing_ok=True)

    def run_wizard(self, *argv, stdin=""):
        old = sys.stdin, sys.stdout
        sys.stdin, sys.stdout = io.StringIO(stdin), io.StringIO()
        try:
            code = self.wizard.main(list(argv))
            return code, sys.stdout.getvalue()
        finally:
            sys.stdin, sys.stdout = old


class ManifestTest(unittest.TestCase):
    def test_every_theme_picture_is_in_the_manifest(self):
        manifest = P.wallpaper_manifest()
        for path in sorted((REPO / "themes").glob("*.json")):
            for wall_id in json.loads(path.read_text()).get("wallpapers", []):
                self.assertIn(wall_id, manifest, f"{wall_id} of {path.stem}: run setup/wallpaper_manifest.py")
                info = manifest[wall_id]
                self.assertEqual(info["theme"], path.stem)
                self.assertTrue(info["file"].startswith("https://w.wallhaven.cc/full/"), info["file"])
                self.assertEqual(info["page"], f"https://wallhaven.cc/w/{wall_id}")
                self.assertGreater(info["bytes"], 0)

    def test_no_picture_is_in_two_themes(self):
        seen = {}
        for path in (REPO / "themes").glob("*.json"):
            for wall_id in json.loads(path.read_text()).get("wallpapers", []):
                self.assertNotIn(wall_id, seen, f"{wall_id} is in {path.stem} and {seen.get(wall_id)}")
                seen[wall_id] = path.stem

    def test_credit(self):
        self.assertEqual(P.credit({"uploader": "jrmnt"}), "by jrmnt")
        self.assertEqual(P.credit({"uploader": "deleted"}), "uploader unknown")
        self.assertEqual(P.credit({}), "uploader unknown")


class PlanTest(unittest.TestCase):
    def test_default_apps_are_in_the_catalogue(self):
        from hub import apps
        self.assertTrue(set(P.DEFAULT_APPS) <= set(apps.BY_ID))
        self.assertEqual(len(P.DEP_NAMES), len(set(P.DEP_NAMES)))

    def test_every_app_says_where_it_comes_from(self):
        from hub import apps
        for app in apps.CATALOGUE:
            self.assertTrue(P.app_sources(app, {}), app["id"])

    def test_packages_of_the_plan(self):
        from hub import apps
        plan = P.Plan({"theme": "mint"})
        plan.packages, plan.apps = ["hyprland", "kitty"], ["steam", "zathura"]
        self.assertEqual(plan.all_packages(apps.BY_ID, multilib=False), ["hyprland", "kitty", "zathura", "zathura-pdf-mupdf"])
        self.assertIn("steam", plan.all_packages(apps.BY_ID, multilib=True))
        plan.greeter, plan.splash = True, True
        self.assertEqual(plan.all_packages(apps.BY_ID, False)[-3:], ["greetd", "cage", "plymouth"])

    def test_default_wallpapers_start_with_the_theme(self):
        self.assertEqual(P.default_wallpapers(["lavender", "mint", "night", "auto"], "mint"), ["mint", "lavender", "night"])

    def test_pacman_si(self):
        text = ("Repository      : extra\nName            : grim\nVersion         : 1.5-1\n"
                "Download Size   : 18,93 KiB\nInstalled Size  : 41.00 KiB\n\n"
                "Repository      : multilib\nName            : steam\nDownload Size   : 19.43 MiB\n")
        info = P.parse_si(text)
        self.assertEqual(info["grim"]["repo"], "extra")
        self.assertEqual(info["grim"]["download"], int(18.93 * 1024))
        self.assertEqual(info["steam"]["repo"], "multilib")
        self.assertEqual(P.human(info["steam"]["download"]), "20 MB")


class ScreenTest(unittest.TestCase):
    def test_clip_counts_only_what_shows(self):
        coloured = "\x1b[1mbold\x1b[22m and plain text that runs on"
        self.assertEqual(tui.vlen(coloured), 32)
        cut = tui.clip(coloured, 10)
        self.assertEqual(tui.vlen(cut), 10)
        self.assertTrue(cut.startswith("\x1b[1m"))
        self.assertEqual(tui.clip("short", 10), "short")

    def test_numbered_checklist_keeps_locked_items(self):
        ui = tui.UI(stdin=io.StringIO("none\n"), stdout=io.StringIO())
        options = [tui.Opt("a", "A", locked=True), tui.Opt("b", "B"), tui.Opt("c", "C")]
        self.assertEqual(ui.choose("x", options, ["b"], multi=True), ["a"])
        ui = tui.UI(stdin=io.StringIO("3\n"), stdout=io.StringIO())
        self.assertEqual(ui.choose("x", options, ["b"], multi=True), ["a", "c"])
        ui = tui.UI(stdin=io.StringIO(""), stdout=io.StringIO())
        self.assertEqual(ui.choose("x", options, ["b"], multi=True, eof_default=[]), ["a"])


class InstallTest(Sandbox):
    def test_layout_names(self):
        self.assertEqual(self.wizard.layout_name("tr", ""), "Turkish Q (tr)")
        self.assertEqual(self.wizard.layout_name("tr", "f"), "Turkish F (tr f)")
        self.assertEqual(self.wizard.layout_name("de", "neo"), "German, Neo 2 (de neo)")
        self.assertEqual(self.wizard.layout_name("xx", "yy"), "xx, yy (xx yy)")

    def test_default_dry_run_lists_everything_and_touches_nothing(self):
        code, text = self.run_wizard("install", "--default", "--dry-run", "--layout", "tr")
        self.assertEqual(code, 0)
        self.assertEqual(list(self.home.iterdir()), [], "a dry run writes nothing")
        self.assertFalse(self.sudo_log.exists(), "a dry run runs nothing as root")
        from hub import apps
        for app_id in P.DEFAULT_APPS:
            self.assertIn(apps.BY_ID[app_id]["name"], text)
        for wall_id, info in P.wallpaper_manifest().items():
            self.assertIn(wall_id, text)
            self.assertIn(info["page"], text)
        for package in P.DEP_NAMES:
            self.assertIn(package, text)
        self.assertIn('theme = "mint"', text)
        self.assertIn('setup.mode = "default"', text)
        self.assertIn("Dry run: nothing was written or changed.", text)

    def test_quit_on_the_first_screen_changes_nothing(self):
        code, text = self.run_wizard("install", stdin="3\n")
        self.assertEqual(code, 1)
        self.assertIn("Nothing was changed", text)
        self.assertEqual(list(self.home.iterdir()), [])
        code, text = self.run_wizard("install", stdin="")   # no answers at all: careful, do nothing
        self.assertEqual(code, 1)
        self.assertEqual(list(self.home.iterdir()), [])

    def test_flags_alone_install_no_packages_and_download_nothing(self):
        code, text = self.run_wizard("install", "--layout", "us", "--theme", "night")
        self.assertEqual(code, 0)
        self.assertNotIn("Packages from the Arch repos", text)
        self.assertNotIn("Wallpapers from wallhaven", text)
        self.assertFalse(self.sudo_log.exists())
        self.assertTrue((self.home / ".local/state/hotcoffee/install.log").exists())

    def test_missing_packages_go_through_one_sudo_pacman(self):
        real = self.wizard.P.missing_of
        self.addCleanup(setattr, self.wizard.P, "missing_of", real)
        self.wizard.P.missing_of = lambda names: [n for n in names if n in ("greetd", "cage")]
        code, text = self.run_wizard("install", "--layout", "us", "--packages", "--greeter")
        self.assertIn("Packages from the Arch repos: 2 to install", text)
        lines = self.sudo_log.read_text().splitlines()
        self.assertEqual(lines[0], "pacman -S --needed greetd cage")
        self.assertTrue(lines[1].startswith("install -d -o "), lines)

    def test_wallpapers_come_straight_from_the_manifest(self):
        asked = []
        self.rice.http_get = lambda url: asked.append(url) or b"picture"
        self.rice.time.sleep = lambda s: None
        self.rice.fetch_wallpapers("peach", quiet=True)
        manifest = P.wallpaper_manifest()
        ids = json.loads((REPO / "themes/peach.json").read_text())["wallpapers"]
        self.assertEqual(sorted(asked), sorted(manifest[i]["file"] for i in ids), "no API calls for pictures the manifest knows")
        folder = self.home / ".local/share/hotcoffee/wallpapers/peach"
        self.assertEqual(sorted(p.stem for p in folder.iterdir() if p.suffix != ".txt"), sorted(ids))
        self.assertFalse(list(folder.glob("*.part")))
        self.assertIn(f"uploaded by {manifest[ids[0]]['uploader']}", (folder / "SOURCES.txt").read_text())
        asked.clear()
        self.rice.fetch_wallpapers("peach", quiet=True)
        self.assertEqual(asked, [], "pictures that are here are not fetched again")


if __name__ == "__main__":
    unittest.main()
