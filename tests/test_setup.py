"""Tests for the setup wizard's settings handling. Run: python3 -m unittest discover tests

Everything happens in a temporary HOME; the real one is never read or written.
"""
import argparse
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


def load(name, path):
    loader = importlib.machinery.SourceFileLoader(name, str(path))
    module = importlib.util.module_from_spec(importlib.util.spec_from_loader(name, loader))
    loader.exec_module(module)
    return module


class Sandbox(unittest.TestCase):
    """A throwaway HOME, with the CLI and the wizard loaded against it."""

    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.home = Path(self.tmp.name)
        self.old_env = dict(os.environ)
        os.environ.update(HOME=str(self.home), XDG_CONFIG_HOME=str(self.home / ".config"),
                          XDG_STATE_HOME=str(self.home / ".local/state"), XDG_DATA_HOME=str(self.home / ".local/share"),
                          HOTCOFFEE_NO_LINK="1", HOTCOFFEE_SUDO="false")
        os.environ.pop("HYPRLAND_INSTANCE_SIGNATURE", None)
        self.rice = load("rice_under_test", REPO / "bin" / "rice")
        self.rice.apply = lambda *a, **k: None  # no reloads, no signals: only settings.json matters here
        self.wizard = load("wizard_under_test", REPO / "setup" / "wizard.py")
        self.settings = self.home / ".config" / "hotcoffee" / "settings.json"

    def tearDown(self):
        os.environ.clear()
        os.environ.update(self.old_env)
        self.tmp.cleanup()

    def write(self, data):
        self.settings.parent.mkdir(parents=True, exist_ok=True)
        self.settings.write_text(json.dumps(data))

    def read(self):
        return json.loads(self.settings.read_text())


class MergeTest(Sandbox):
    def test_answers_are_written_twice(self):
        out = self.wizard.merge_answers({}, {"bar.position": "left", "theme": "sakura", "agents.sound": False})
        self.assertEqual(out["bar"]["position"], "left")
        self.assertEqual(out["setup"]["bar"]["position"], "left")
        self.assertEqual(out["theme"], "sakura")
        self.assertEqual(out["setup"]["theme"], "sakura")
        self.assertIs(out["setup"]["agents"]["sound"], False)

    def test_everything_else_is_kept(self):
        user = {"look": {"gaps_out": 20}, "bar": {"height": 40, "position": "top"}, "wallpaper": {"night": "a.jpg"},
                "setup": {"keyboard": {"layout": "de", "variant": ""}}}
        before = json.dumps(user)
        out = self.wizard.merge_answers(user, {"bar.position": "bottom"})
        self.assertEqual(json.dumps(user), before, "the input must not be changed in place")
        self.assertEqual(out["look"], {"gaps_out": 20})
        self.assertEqual(out["bar"], {"height": 40, "position": "bottom"})
        self.assertEqual(out["wallpaper"], {"night": "a.jpg"})
        self.assertEqual(out["setup"]["keyboard"], {"layout": "de", "variant": ""})
        self.assertEqual(out["setup"]["bar"], {"position": "bottom"})

    def test_records_only_live_under_setup(self):
        out = self.wizard.merge_answers({}, {}, {"games": ["steam", "prism"]})
        self.assertEqual(out, {"setup": {"games": ["steam", "prism"]}})

    def test_a_broken_group_is_replaced_not_crashed_on(self):
        out = self.wizard.merge_answers({"bar": "oops", "setup": 3}, {"bar.shape": "pill"})
        self.assertEqual(out["bar"], {"shape": "pill"})
        self.assertEqual(out["setup"], {"bar": {"shape": "pill"}})

    def test_diff_lists_only_what_changes(self):
        before = {"theme": "night", "bar": {"height": 40}}
        after = self.wizard.merge_answers(before, {"theme": "night", "bar.shape": "line"})
        keys = sorted(key for key, _, _ in self.wizard.diff_settings(before, after))
        self.assertEqual(keys, ["bar.shape", "setup.bar.shape", "setup.theme"])

    def test_rerun_with_same_answers_changes_nothing(self):
        answers = {"theme": "sakura", "keyboard.layout": "tr", "keyboard.variant": "f"}
        once = self.wizard.merge_answers({"look": {"blur": False}}, answers, {"games": []})
        twice = self.wizard.merge_answers(once, answers, {"games": []})
        self.assertEqual(once, twice)
        self.assertEqual(self.wizard.diff_settings(once, twice), [])


class DefaultsTest(Sandbox):
    def test_existing_choices_win_over_detection(self):
        user = {"keyboard": {"layout": "de", "variant": "neo"}, "bar": {"position": "right"}, "apps": {"browser": "zen-browser"}}
        answers = self.wizard.default_answers(user, self.rice.deep_merge(self.rice.DEFAULT_SETTINGS, user),
                                              detected=("tr", "f"), which=lambda name: None)
        self.assertEqual((answers["keyboard.layout"], answers["keyboard.variant"]), ("de", "neo"))
        self.assertEqual(answers["bar.position"], "right")
        self.assertEqual(answers["bar.shape"], "strip")
        self.assertEqual(answers["apps.browser"], "zen-browser")
        self.assertEqual(answers["theme"], "mint")

    def test_detection_fills_a_fresh_install(self):
        answers = self.wizard.default_answers({}, dict(self.rice.DEFAULT_SETTINGS), detected=("tr", "f"),
                                              which=lambda name: "/usr/bin/" + name if name in ("foot", "thunar") else None)
        self.assertEqual((answers["keyboard.layout"], answers["keyboard.variant"]), ("tr", "f"))
        self.assertEqual(answers["apps.terminal"], "foot")
        self.assertEqual(answers["apps.files"], "thunar")
        self.assertEqual(answers["apps.browser"], "firefox")
        self.assertIs(answers["bar.clock24h"], True)
        self.assertEqual(answers["look.scale"], "fit")

    def test_scale_values(self):
        clean = self.wizard.clean_scale
        self.assertEqual([clean(v) for v in ("fit", "auto", "1.25", 2.0, "9", "big", None)],
                         ["fit", "auto", 1.25, 2, 3, "fit", "fit"])
        self.assertIsInstance(clean("1"), int)

    def test_localectl(self):
        text = "System Locale: LANG=en_US.UTF-8\n    VC Keymap: trq\n   X11 Layout: tr,us\n  X11 Variant: f,\n"
        self.assertEqual(self.wizard.parse_localectl(text), ("tr", "f"))
        self.assertEqual(self.wizard.parse_localectl("X11 Layout: (unset)\n"), ("", ""))
        self.assertEqual(self.wizard.parse_localectl(""), ("", ""))

    def test_dependency_check_and_the_one_command(self):
        have = {"Hyprland", "python3", "kitty", "qs"}
        rows = self.wizard.check_deps(which=lambda name: name if name in have else None,
                                      fonts="Inter Variable,Inter\nJetBrainsMono Nerd Font Mono\n")
        missing = [row["package"] for row in rows if not row["found"]]
        self.assertNotIn("hyprland", missing)
        self.assertNotIn("inter-font", missing)
        self.assertNotIn("ttf-jetbrains-mono-nerd", missing)
        self.assertIn("awww", missing)
        command = self.wizard.pacman_command(rows)
        self.assertTrue(command.startswith("sudo pacman -S --needed "))
        self.assertEqual(command.split()[4:], missing)
        rows = self.wizard.check_deps(which=lambda name: name, fonts="Noto Sans\nInterstate\n")
        self.assertEqual([row["package"] for row in rows if not row["found"]],
                         ["ttf-jetbrains-mono-nerd", "inter-font", "noto-fonts-cjk", "noto-fonts-emoji"])


class RestoreTest(Sandbox):
    """`hotcoffee unset` (the settings window's "Reset this page") goes back to what setup chose."""

    def unset(self, *keys):
        self.rice.cmd_unset(argparse.Namespace(keys=list(keys)))

    def set(self, *pairs):
        self.rice.cmd_set(argparse.Namespace(key=pairs[0], value=pairs[1], more=list(pairs[2:])))

    def test_unset_returns_to_the_setup_choice(self):
        answers = {"bar.position": "left", "bar.shape": "capsule", "theme": "sakura", "agents.approve": False,
                   "keyboard.layout": "tr", "keyboard.variant": "f", "bar.clock24h": False}
        self.write(self.wizard.merge_answers({}, answers, {"games": ["steam"]}))
        self.set("bar.position", "bottom", "theme", "night", "agents.approve", "true", "keyboard.variant", "",
                 "bar.clock24h", "true", "bar.height", "44")
        changed = self.read()
        self.assertEqual(changed["bar"]["position"], "bottom")
        self.assertEqual(changed["setup"]["bar"]["position"], "left", "changing a setting must not move the setup choice")
        self.unset("bar.position", "theme", "agents.approve", "keyboard.variant", "bar.clock24h", "bar.height")
        back = self.read()
        self.assertEqual(back["bar"], {"position": "left", "shape": "capsule", "clock24h": False})
        self.assertEqual(back["theme"], "sakura")
        self.assertIs(back["agents"]["approve"], False)
        self.assertEqual(back["keyboard"], {"layout": "tr", "variant": "f"})
        self.assertEqual(back["setup"]["games"], ["steam"])

    def test_unset_without_a_setup_choice_removes_the_key(self):
        self.write({"bar": {"height": 44}, "setup": {"theme": "sakura"}})
        self.unset("bar.height")
        self.assertEqual(self.read(), {"setup": {"theme": "sakura"}})


class InstallTest(Sandbox):
    """The whole installer against the throwaway HOME."""

    def run_wizard(self, *argv, stdin=""):
        old = sys.stdin, sys.stdout
        sys.stdin, sys.stdout = io.StringIO(stdin), io.StringIO()
        try:
            code = self.wizard.main(list(argv))
            return code, sys.stdout.getvalue()
        finally:
            sys.stdin, sys.stdout = old

    def test_dry_run_touches_nothing(self):
        code, text = self.run_wizard("install", "--layout", "tr", "--theme", "sakura", "--bar-position", "left", "--dry-run")
        self.assertEqual(code, 0)
        self.assertIn('bar.position = "left"', text)
        self.assertIn("nothing was written", text)
        self.assertEqual(list(self.home.iterdir()), [])

    def test_install_backs_up_and_uninstall_restores(self):
        hypr, kitty = self.home / ".config/hypr/hyprland.lua", self.home / ".config/kitty/kitty.conf"
        hypr.parent.mkdir(parents=True)
        kitty.parent.mkdir(parents=True)
        hypr.write_text("-- mine\n")
        kitty.write_text("font_size 12\n")
        self.write({"look": {"gaps_out": 20}})
        code, _ = self.run_wizard("install", "--layout", "tr", "--variant", "f", "--bar-shape", "pill")
        self.assertEqual(code, 0)
        self.assertIn("rice-entry:hotcoffee", hypr.read_text())
        self.assertIn("include ", kitty.read_text())
        saved = self.read()
        self.assertEqual(saved["look"], {"gaps_out": 20})
        self.assertEqual(saved["keyboard"], {"layout": "tr", "variant": "f"})
        self.assertEqual(saved["setup"]["bar"], {"shape": "pill"})
        self.assertFalse((self.home / ".local/bin/hotcoffee").exists(), "HOTCOFFEE_NO_LINK must be respected")
        self.run_wizard("install", "--theme", "night")  # a second run must not back up its own files
        self.assertEqual(self.read()["keyboard"], {"layout": "tr", "variant": "f"})
        self.assertEqual(len(list((self.home / ".local/share/hotcoffee/backups").iterdir())), 1)
        code, text = self.run_wizard("uninstall", "--dry-run")
        self.assertIn("rice-entry:hotcoffee", hypr.read_text())
        code, _ = self.run_wizard("uninstall")
        self.assertEqual(hypr.read_text(), "-- mine\n")
        self.assertEqual(kitty.read_text(), "font_size 12\n")
        self.assertEqual(self.read()["theme"], "night", "settings stay unless --purge")

    def test_piped_wizard_takes_defaults_when_answers_run_out(self):
        self.write({"bar": {"height": 40}})
        # welcome: 2 (Custom), layout: de, variant: 2 (nodeadkeys), scale: 3 (125%); then the answers end
        code, _ = self.run_wizard("install", stdin="2\nde\n2\n3\n")
        self.assertEqual(code, 0)
        saved = self.read()
        self.assertEqual(saved["keyboard"], {"layout": "de", "variant": "nodeadkeys"})
        self.assertEqual(saved["bar"], {"height": 40, "clock24h": True, "position": "top", "shape": "strip"})
        self.assertEqual(saved["look"], {"scale": 1.25})
        self.assertEqual(saved["setup"]["look"], {"scale": 1.25})
        self.assertEqual(saved["setup"]["adapters"], [], "running out of answers must never wire up agents")
        self.assertFalse((self.home / ".claude").exists())


if __name__ == "__main__":
    unittest.main()


class LookTest(Sandbox):
    """Gaps, opacity and the terminal: what Settings > Windows writes reaches Hyprland and kitty."""

    def test_no_gaps_by_default(self):
        look = self.rice.load_settings()["look"]
        self.assertEqual((look["gaps_in"], look["gaps_out"]), (0, 0))

    def test_percent_is_clamped(self):
        self.assertEqual(self.rice.percent(85), 0.85)
        self.assertEqual(self.rice.percent(300), 1.0)
        self.assertEqual(self.rice.percent(0), 0.1)
        self.assertEqual(self.rice.percent("x"), 1.0)

    def test_modes_keep_opacity_and_shadow(self):
        look = dict(self.rice.load_settings()["look"], opacity=90, opacity_inactive=70, shadow=False)
        normal = self.rice.mode_look("normal", look)["decoration"]
        self.assertEqual((normal["active_opacity"], normal["inactive_opacity"]), (0.9, 0.7))
        self.assertFalse(normal["shadow"]["enabled"])

    def test_terminal_opacity_and_padding(self):
        theme = self.rice.load_theme("lavender")
        self.rice.STATE_DIR.mkdir(parents=True, exist_ok=True)
        self.rice.write_kitty(theme, {"terminal_opacity": 80, "terminal_padding": 4})
        text = (self.rice.STATE_DIR / "kitty.conf").read_text()
        self.assertIn("background_opacity 0.8", text)
        self.assertIn("window_padding_width 4", text)


class TintTest(Sandbox):
    """Settings > Theme: the colour strength sliders."""

    def test_full_strength_changes_nothing(self):
        theme = self.rice.load_theme("lavender")
        self.assertEqual(self.rice.soften(theme, 100), theme)

    def test_zero_is_grey_and_keeps_lightness(self):
        self.assertEqual(self.rice.soften("#ff0000", 0), "#808080")
        self.assertEqual(self.rice.soften("#ff000080", 0), "#80808080")
        self.assertEqual(self.rice.soften({"a": ["#00ff00", "name"], "n": 3}, 0), {"a": ["#808080", "name"], "n": 3})

    def test_half_is_between(self):
        out = self.rice.soften("#ff0000", 50)
        self.assertTrue(out.startswith("#") and out != "#ff0000" and out != "#808080")

    def test_tint_reads_settings(self):
        self.assertEqual(self.rice.tint({"look": {"tint_terminal": 40}}, "terminal"), 40)
        self.assertEqual(self.rice.tint({"look": {}}, "apps"), 100)
        self.assertEqual(self.rice.tint({"look": {"tint_shell": "x"}}, "shell"), 100)


class ReadableTerminalTest(Sandbox):
    """The terminal's colours always reach a readable contrast against its background."""

    def test_every_theme_reads_well(self):
        for theme_id, look in [(t, l) for t in self.rice.theme_ids() for l in ({}, {"terminal_opacity": 30})]:
            theme = self.rice.load_theme(theme_id)
            self.rice.STATE_DIR.mkdir(parents=True, exist_ok=True)
            self.rice.write_kitty(theme, look)
            conf = dict(line.split(" ", 1) for line in (self.rice.STATE_DIR / "kitty.conf").read_text().splitlines()
                        if line and not line.startswith("#"))
            for back, text, colour in ((conf["background"], 9.0, 6.0), (self.rice.behind_terminal(theme, look)[1], 7.0, 4.5)):
                best = self.rice.contrast("#ffffff" if self.rice.luminance(back) < 0.4 else "#000000", back)
                self.assertGreaterEqual(self.rice.contrast(conf["foreground"], back), min(text, best) - 0.01, theme_id)
                for i in range(1, 16):
                    need = min(4.5 if i == 8 else colour, best)
                    self.assertGreaterEqual(self.rice.contrast(conf[f"color{i}"], back), need - 0.01, f"{theme_id} color{i}")

    def test_blur_follows_see_through(self):
        self.assertFalse(self.rice.wants_blur({"blur": False}))
        self.assertTrue(self.rice.wants_blur({"blur": False, "terminal_opacity": 80}))
        self.assertTrue(self.rice.wants_blur({"blur": True}))
        self.assertFalse(self.rice.wants_blur({"terminal_opacity": 30, "blur_strength": 0}))
        self.assertEqual(self.rice.blur_size({"blur_strength": 100}), 12)
