"""The Auto theme must stay readable whatever the wallpaper is.

Run: python3 -m unittest tests/test_auto_theme.py
Needs GraphicsMagick (`gm`) to draw the test pictures; skipped without it.
"""
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "bin"))
import auto_theme as auto  # noqa: E402

# name: what gm should draw
PICTURES = {
    "black": "xc:#000000", "white": "xc:#ffffff", "grey": "xc:#808080",
    "navy": "xc:#10204a", "pink": "xc:#ffd0e0", "hot-pink": "xc:#ff2d8a", "green": "xc:#2f9e44",
    "orange": "xc:#ff8a1f", "yellow": "xc:#ffe600", "red": "xc:#e01010", "teal": "xc:#0fb5a6",
    "sunset": "gradient:#ff8a1f-#2a0845", "sky": "gradient:#bfe6ff-#fff2c4", "forest": "gradient:#0b3d1c-#9be36a",
    "rainbow": "plasma:fractal", "dusk": "gradient:#141e55-#ff6fae",
}
KEYS = ("mode", "bg", "surface", "text", "muted", "accent", "working", "needs", "done", "terminal")


@unittest.skipUnless(shutil.which("gm"), "GraphicsMagick is not installed")
class AutoTheme(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.folder = tempfile.TemporaryDirectory()
        cls.made = {}
        for name, drawing in PICTURES.items():
            path = Path(cls.folder.name) / f"{name}.png"
            subprocess.run(["gm", "convert", "-size", "320x180", drawing, str(path)], check=True, capture_output=True)
            cls.made[name] = auto.generate(path)

    @classmethod
    def tearDownClass(cls):
        cls.folder.cleanup()

    def each(self):
        for name, palette in self.made.items():
            with self.subTest(picture=name):
                self.assertIsNotNone(palette, "the picture could not be read")
                yield name, palette

    def test_has_every_token_a_theme_file_has(self):
        for _, p in self.each():
            for key in KEYS:
                self.assertIn(key, p)
            self.assertIn(p["mode"], ("dark", "light"))
            for key in ("bg", "surface", "text", "muted", "accent", "working", "needs", "done"):
                self.assertRegex(p[key], r"^#[0-9a-f]{6}$")
            for key in ("yellow", "cyan", "magenta", "red", "blue"):
                self.assertRegex(p["terminal"][key], r"^#[0-9a-f]{6}$")

    def test_text_is_easy_to_read(self):
        # 7:1 is reachable on every background this recipe makes, so it is required
        for _, p in self.each():
            self.assertGreaterEqual(auto.contrast(p["text"], p["bg"]), 7.0)
            self.assertGreaterEqual(auto.contrast(p["text"], p["surface"]), 7.0)

    def test_muted_text_can_still_be_read(self):
        for _, p in self.each():
            self.assertGreaterEqual(auto.contrast(p["muted"], p["bg"]), 3.0)
            self.assertGreaterEqual(auto.contrast(p["muted"], p["surface"]), 3.0)

    def test_states_and_accent_stand_out_from_the_panels(self):
        for _, p in self.each():
            for key in ("accent", "working", "needs", "done"):
                self.assertGreaterEqual(auto.contrast(p[key], p["surface"]), 3.0, key)
                self.assertGreaterEqual(auto.contrast(p[key], p["bg"]), 3.0, key)

    def test_states_are_three_different_hues(self):
        for _, p in self.each():
            hues = [auto.hue_of(p[k]) for k in ("working", "needs", "done")]
            for a in range(3):
                for b in range(a + 1, 3):
                    self.assertGreaterEqual(auto.hue_gap(hues[a], hues[b]), 60)

    def test_states_are_vivid_not_washed_out(self):
        for _, p in self.each():
            for key in ("accent", "working", "needs", "done"):
                self.assertGreaterEqual(auto.to_oklch(*auto.rgb(p[key]))[1], 0.09, key)

    def test_mode_follows_brightness(self):
        for name in ("black", "navy", "sunset", "forest"):
            self.assertEqual(self.made[name]["mode"], "dark", name)
        for name in ("white", "pink", "sky", "yellow"):
            self.assertEqual(self.made[name]["mode"], "light", name)

    def test_accent_comes_from_the_picture(self):
        for name, hue in (("orange", 55), ("teal", 185), ("green", 145), ("navy", 265)):
            got = auto.hue_of(self.made[name]["accent"])
            self.assertLessEqual(auto.hue_gap(got, hue), 30, f"{name}: accent hue {got:.0f}")

    def test_pink_accent_does_not_hide_needs(self):
        # "needs" turns red when the accent is already pink, and stays away from the other states
        p = self.made["hot-pink"]
        self.assertGreaterEqual(auto.hue_gap(auto.hue_of(p["accent"]), auto.hue_of(p["needs"])), 15)

    def test_unreadable_file_gives_nothing(self):
        broken = Path(self.folder.name) / "broken.png"
        broken.write_text("not a picture")
        self.assertIsNone(auto.generate(broken))

    def test_contrast_formula(self):
        self.assertAlmostEqual(auto.contrast("#000000", "#ffffff"), 21.0, places=1)
        self.assertAlmostEqual(auto.contrast("#777777", "#777777"), 1.0, places=3)


if __name__ == "__main__":
    unittest.main()
