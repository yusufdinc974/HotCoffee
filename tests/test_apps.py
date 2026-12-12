"""The app catalogue's theming, all inside a sandbox home."""
import json
import os
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from hub import apps  # noqa: E402

THEMES = Path(__file__).resolve().parent.parent / "themes"


def theme(name):
    data = json.loads((THEMES / f"{name}.json").read_text())
    return dict(data, id=name)


class AppsTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.home = Path(self.temp.name)
        self.places = apps.Places(home=self.home)
        self.cfg = self.places.config

    def tearDown(self):
        self.temp.cleanup()

    def test_jsonc(self):
        text = '{\n // a comment\n "a": "http://x//y", /* block */ "b": [1, 2,],\n}'
        self.assertEqual(apps.load_jsonc(text), {"a": "http://x//y", "b": [1, 2]})

    def test_sandbox_never_reaches_real_home(self):
        places = apps.Places(config=self.home / "cfg")
        self.assertEqual(places.home, self.home)

    def test_vscode_keeps_your_settings(self):
        settings = self.cfg / "Code - OSS" / "User" / "settings.json"
        settings.parent.mkdir(parents=True)
        settings.write_text('{\n  // mine\n  "editor.fontSize": 15,\n}\n')
        apps.theme_vscode(apps.colours(theme("night")), self.places)
        data = json.loads(settings.read_text())
        self.assertEqual(data["editor.fontSize"], 15)
        self.assertEqual(data["workbench.colorTheme"], "Dark Modern")
        self.assertIn("editor.background", data["workbench.colorCustomizations"])
        self.assertTrue(settings.with_name("settings.json" + apps.BACKUP).exists())
        apps.theme_vscode(apps.colours(theme("lavender")), self.places)
        self.assertEqual(json.loads(settings.read_text())["workbench.colorTheme"], "Light Modern")
        apps.undo(self.places, say=lambda _: None)
        self.assertIn("// mine", settings.read_text())

    def test_includes_go_in_once_and_come_out(self):
        rc = self.cfg / "zathura" / "zathurarc"
        rc.parent.mkdir(parents=True)
        rc.write_text("set font mono\n")
        for name in ("lavender", "night"):
            apps.theme_zathura(apps.colours(theme(name)), self.places)
            apps.theme_mpv(apps.colours(theme(name)), self.places)
        self.assertEqual(rc.read_text().count("include hotcoffee"), 1)
        self.assertIn('set default-bg', (self.cfg / "zathura" / "hotcoffee").read_text())
        apps.undo(self.places, say=lambda _: None)
        self.assertEqual(rc.read_text(), "set font mono\n")
        self.assertFalse((self.cfg / "mpv" / "mpv.conf").exists())

    def test_cava_keeps_other_sections(self):
        conf = self.cfg / "cava" / "config"
        conf.parent.mkdir(parents=True)
        conf.write_text("[general]\nframerate = 60\n\n[color]\nforeground = red\n")
        apps.theme_cava(apps.colours(theme("mint")), self.places)
        text = conf.read_text()
        self.assertIn("framerate = 60", text)
        self.assertIn("gradient_count=5", text)
        self.assertNotIn("foreground = red", text)

    def test_firefox_profiles(self):
        root = self.cfg / "mozilla" / "firefox"
        (root / "abc.default").mkdir(parents=True)
        (root / "profiles.ini").write_text("[Profile0]\nName=default\nIsRelative=1\nPath=abc.default\n")
        chrome = root / "abc.default" / "chrome"
        chrome.mkdir()
        (chrome / "userChrome.css").write_text("#mine { color: red; }\n")
        apps.theme_firefox(apps.colours(theme("sakura")), self.places)
        apps.theme_firefox(apps.colours(theme("sakura")), self.places)
        text = (chrome / "userChrome.css").read_text()
        self.assertTrue(text.startswith("/*"))
        self.assertEqual(text.count('@import url("hotcoffee.css");'), 1)
        self.assertIn("#mine", text)
        self.assertIn(apps.PREF, (root / "abc.default" / "user.js").read_text())

    def test_every_theme_makes_every_file(self):
        for path in THEMES.glob("*.json"):
            data = json.loads(path.read_text())
            if data.get("auto"):
                continue
            p = apps.colours(dict(data, id=path.stem))
            self.assertGreaterEqual(apps.contrast(p["accent_text"], p["view"]), 4.4, path.stem)
            for text in (apps.discord_css(p), apps.obsidian_css(p), apps.firefox_css(p), apps.btop_theme(p),
                         apps.zathura_conf(p), apps.spotify_colors_css(apps.spotify_colours(p))):
                self.assertNotIn("None", text)
            self.assertEqual(len(apps.vscode_colours(p)), len(set(apps.vscode_colours(p))))

    def test_webapp_add_and_remove(self):
        from hub import webapps
        old = webapps.fetch_icon
        webapps.fetch_icon = lambda url, dest: False   # no network in tests
        try:
            app_id = webapps.add("Chess.com", "www.chess.com", self.places, say=lambda _: None)
        finally:
            webapps.fetch_icon = old
        self.assertEqual(app_id, "chess-com")
        desktop = self.places.data / "applications" / "hotcoffee-webapp-chess-com.desktop"
        self.assertIn("--class hotcoffee-chess-com", desktop.read_text())
        self.assertIn("https://www.chess.com", desktop.read_text())
        self.assertEqual([a["id"] for a in webapps.listing(self.places)], ["chess-com"])
        webapps.remove(app_id, self.places, say=lambda _: None)
        self.assertFalse(desktop.exists())

    def test_catalogue_ids_are_unique_and_known(self):
        ids = [a["id"] for a in apps.CATALOGUE]
        self.assertEqual(len(ids), len(set(ids)))
        self.assertTrue(set(apps.THEMERS) <= set(ids))


if __name__ == "__main__":
    unittest.main()
