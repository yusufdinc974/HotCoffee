import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from hub import capture  # noqa: E402


class CaptureTest(unittest.TestCase):
    def test_region_for_the_recorder(self):
        self.assertEqual(capture.slurp_to_region("10,20 300x200"), "300x200+10+20")

    def test_record_command(self):
        cmd = capture.record_command("/v/a.mp4", monitor="eDP-1")
        self.assertEqual(cmd[:3], ["gpu-screen-recorder", "-w", "eDP-1"])
        self.assertIn("default_output", cmd)
        self.assertEqual(cmd[-2:], ["-o", "/v/a.mp4"])
        cmd = capture.record_command("/v/a.mp4", region="300x200+10+20", audio=False)
        self.assertEqual(cmd[1:5], ["-w", "region", "-region", "300x200+10+20"])
        self.assertNotIn("-a", cmd)

    def test_ocr_languages(self):
        self.assertEqual(capture.ocr_langs(["osd", "tur", "eng"]), "eng+tur")
        self.assertEqual(capture.ocr_langs(["osd"]), "eng")

    def test_clean_text(self):
        self.assertEqual(capture.clean_text("Hello\n\n\n\nworld  \n\f"), "Hello\n\nworld")
        self.assertEqual(capture.clean_text("\f\n"), "")

    def test_satty_saves_and_copies_on_enter(self):
        cmd = capture.satty_command("-", "/p/x.png")
        self.assertEqual(cmd[cmd.index("--output-filename") + 1], "/p/x.png")
        self.assertIn("save-to-file,save-to-clipboard,exit", cmd)

    def test_emoji_names(self):
        names = {e["n"]: e["c"] for e in capture.emoji_list()}
        self.assertEqual(names["grinning face"], "\U0001F600")
        self.assertTrue(all(len(c) == 1 for c in names.values()))
        self.assertFalse(any("skin tone" in n for n in names))
        coffee = [n for n in names if "coffee" in n]   # everyday words find what Unicode names miss
        self.assertEqual(names[coffee[0]], "\u2615")

    def test_not_recording_without_a_file(self):
        self.assertFalse(capture.record_state(Path(tempfile.mkdtemp()))["on"])
        self.assertIsNone(capture.stop_recording(Path(tempfile.mkdtemp())))


if __name__ == "__main__":
    unittest.main()
