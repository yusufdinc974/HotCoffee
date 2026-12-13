import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from hub import clip  # noqa: E402


class ClipTest(unittest.TestCase):
    def test_parse_list(self):
        rows = clip.parse_list("12\thello world\n11\t[[ binary data 149 KiB png 876x198 ]]\nbad line\n9\t\n")
        self.assertEqual(rows[0], {"id": "12", "kind": "text", "text": "hello world"})
        self.assertEqual(rows[1]["kind"], "image")
        self.assertEqual((rows[1]["fmt"], rows[1]["w"], rows[1]["h"], rows[1]["size"]), ("png", 876, 198, "149 KiB"))
        self.assertEqual(len(rows), 3)

    def test_config(self):
        self.assertEqual(clip.config_text(300), "max-items 300\n")
        self.assertEqual(clip.config_text(1), "max-items 10\n")
        with tempfile.TemporaryDirectory() as d:
            path = clip.write_config(d, 200)
            self.assertEqual(path.read_text(), "max-items 200\n")

    def test_pins(self):
        with tempfile.TemporaryDirectory() as d:
            clip.pin_text(d, "one")
            clip.pin_text(d, "two")
            clip.pin_text(d, "one")                      # again: to the top, not twice
            self.assertEqual([p["text"] for p in clip.load_pins(d)], ["one", "two"])
            clip.pin_image(d, b"\x89PNGdata", "png")
            pins = clip.load_pins(d)
            self.assertEqual(pins[0]["kind"], "image")
            self.assertTrue(Path(pins[0]["file"]).exists())
            self.assertTrue(clip.unpin(d, 0))
            self.assertFalse(Path(pins[0]["file"]).exists())
            self.assertFalse(clip.unpin(d, 9))
            self.assertEqual(len(clip.load_pins(d)), 2)

    def test_tidy_cache(self):
        with tempfile.TemporaryDirectory() as d:
            for n in ("1.png", "2.png"):
                (Path(d) / n).write_bytes(b"x")
            clip.tidy_cache(d, {"2"})
            self.assertEqual(sorted(p.name for p in Path(d).iterdir()), ["2.png"])
