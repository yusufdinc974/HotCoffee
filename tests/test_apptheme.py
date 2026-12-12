import json
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from hub import apptheme  # noqa: E402


def theme(name):
    return dict(json.loads((ROOT / "themes" / (name + ".json")).read_text()), id=name)


class AppThemeTest(unittest.TestCase):
    def test_gtk_css_names_the_accent(self):
        css = apptheme.gtk_css(theme("lavender"))
        self.assertIn("@define-color accent_bg_color #6a4fd8;", css)
        self.assertIn(apptheme.MARK, css)

    def test_qt_scheme_has_every_role(self):
        text = apptheme.qt_colors(theme("night"))
        active = text.split("active_colors=")[1].splitlines()[0].split(", ")
        self.assertEqual(len(active), len(apptheme.QT_ROLES))
        self.assertTrue(all(c.startswith("#ff") and len(c) == 9 for c in active))

    def test_set_ini_keeps_other_lines(self):
        text = "[Appearance]\nstyle=kvantum\nicon_theme=Papirus\n\n[Fonts]\nfixed=x\n"
        out = apptheme.set_ini(text, "Appearance", {"style": "Fusion", "custom_palette": "true"})
        self.assertIn("style=Fusion", out)
        self.assertIn("icon_theme=Papirus", out)
        self.assertIn("custom_palette=true", out.split("[Fonts]")[0])
        self.assertIn("fixed=x", out)
        self.assertIn("[Appearance]\ncustom_palette=true", apptheme.set_ini("", "Appearance", {"custom_palette": "true"}))

    def test_own_files_are_backed_up_once(self):
        cfg = Path(tempfile.mkdtemp())
        mine = cfg / "gtk-4.0" / "gtk.css"
        mine.parent.mkdir(parents=True)
        mine.write_text("/* mine */\n")
        apptheme.apply(theme("lavender"), cfg, desktop=False)
        apptheme.apply(theme("night"), cfg, desktop=False)
        self.assertEqual((cfg / "gtk-4.0" / "gtk.css.hotcoffee-backup").read_text(), "/* mine */\n")
        self.assertIn("night", mine.read_text())
        conf = (cfg / "qt6ct" / "qt6ct.conf").read_text()
        self.assertIn("color_scheme_path=" + str(cfg / "qt6ct" / "colors" / "hotcoffee.conf"), conf)
        self.assertFalse((cfg / "qt6ct" / "qt6ct.conf.hotcoffee-backup").exists())

    def test_every_theme_makes_colours(self):
        for path in (ROOT / "themes").glob("*.json"):
            data = json.loads(path.read_text())
            if "accent" in data and "surface" in data:
                apptheme.gtk_css(dict(data, id=path.stem))
                apptheme.qt_colors(dict(data, id=path.stem))


if __name__ == "__main__":
    unittest.main()
