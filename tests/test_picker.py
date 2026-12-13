import os
import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

REPO = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(REPO))
from hub import picker  # noqa: E402


class PickerTest(unittest.TestCase):
    def test_symbols(self):
        found = picker.symbol_list()
        chars = {s["c"]: s["n"] for s in found}
        self.assertIn("rightwards arrow (arrow)", chars["→"])
        self.assertIn("euro sign", chars["€"])
        self.assertIn("greek", chars["λ"])
        self.assertIn("shrug", chars["¯\\_(ツ)_/¯"])
        self.assertEqual(len(chars), len(found))          # no character twice

    def test_recent(self):
        data = {}
        for c in "abcab":
            picker.used(data, "symbol", c)
        self.assertEqual(data["symbol"], ["b", "a", "c"])
        for i in range(30):
            picker.used(data, "emoji", str(i))
        self.assertEqual(len(data["emoji"]), 24)
        self.assertEqual(picker.forget(data, "symbol", "a")["symbol"], ["b", "c"])

    def test_hex(self):
        self.assertEqual(picker.norm_hex("F80"), "#ff8800")
        self.assertEqual(picker.norm_hex("#11223344"), "#112233")
        self.assertIsNone(picker.norm_hex("#12"))
        self.assertIsNone(picker.norm_hex("red"))

    def test_palette(self):
        data = {}
        picker.keep_colour(data, "#000001", pin=True)
        for i in range(2, 30):
            picker.keep_colour(data, "#%06x" % i)
        hexes = [c["hex"] for c in data["colours"]]
        self.assertIn("#000001", hexes)                     # pinned stays past the limit
        self.assertEqual(len(hexes), 25)
        picker.keep_colour(data, "000001")                  # used again: still pinned, now first
        self.assertEqual(data["colours"][0], {"hex": "#000001", "pinned": True})
        picker.unpin(data, "#000001")
        self.assertFalse(data["colours"][0]["pinned"])
        picker.forget(data, "colours", "#000001")
        self.assertNotIn("#000001", [c["hex"] for c in data["colours"]])

    def test_cli(self):
        with tempfile.TemporaryDirectory() as tmp:
            env = {**os.environ, "HOTCOFFEE_HOME": tmp, "XDG_CONFIG_HOME": f"{tmp}/cfg", "XDG_STATE_HOME": f"{tmp}/state",
                   "HOTCOFFEE_DRY_RUN": "1"}

            def run(*words):
                return subprocess.run([sys.executable, str(REPO / "bin/rice"), "pick", *words], capture_output=True, text=True, env=env)
            self.assertIn("would copy λ", run("use", "symbol", "λ").stdout)
            run("use", "colour", "hsl(32, 100%, 50%)", "--hex", "#ff8800")
            run("keep", "#123", "--pin")
            self.assertNotEqual(run("keep", "nope").returncode, 0)
            recent = json.loads(run("recent").stdout)
            self.assertEqual(recent["symbol"], ["λ"])
            self.assertEqual(recent["colours"], [{"hex": "#112233", "pinned": True}, {"hex": "#ff8800", "pinned": False}])
            run("forget", "colour", "#ff8800")
            self.assertEqual(len(json.loads(run("recent").stdout)["colours"]), 1)


if __name__ == "__main__":
    unittest.main()
