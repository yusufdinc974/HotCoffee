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


class CaptureSettingsTest(unittest.TestCase):
    def test_sound_and_quality(self):
        cmd = capture.record_command("/v/a.mp4", sound="both", fps=30, quality="best", cursor=False)
        self.assertEqual(cmd[cmd.index("-a") + 1], "default_output|default_input")
        self.assertEqual(cmd[cmd.index("-f") + 1], "30")
        self.assertEqual(cmd[cmd.index("-q") + 1], "very_high")
        self.assertEqual(cmd[cmd.index("-cursor") + 1], "no")
        self.assertNotIn("-a", capture.record_command("/v/a.mp4", sound="none"))

    def test_window_region(self):
        self.assertEqual(capture.window_region({"at": [10, 40], "size": [800, 600]}), "10,40 800x600")
        self.assertIsNone(capture.window_region({}))
        self.assertIsNone(capture.window_region({"at": [0, 0], "size": [0, 0]}))
        self.assertEqual(capture.slurp_to_region(capture.window_region({"at": [10, 40], "size": [800, 600]})), "800x600+10+40")

    def test_folders_from_settings(self):
        home = Path("/h")
        self.assertEqual(capture.shots_folder(home), home / "Pictures" / "Screenshots")
        self.assertEqual(capture.shots_folder(home, {"capture": {"shots": "~/Shots"}}), home / "Shots")
        self.assertEqual(capture.videos_folder(home, {"capture": {"videos": "/data/rec"}}), Path("/data/rec"))
        self.assertEqual(capture.videos_folder(home, {"capture": {"videos": " "}}), home / "Videos" / "Recordings")

    def test_recent_newest_first_with_stills(self):
        with tempfile.TemporaryDirectory() as d:
            d = Path(d)
            shots, videos, thumbs = d / "s", d / "v", d / "t"
            for f in (shots, videos, thumbs):
                f.mkdir()
            import os
            (shots / "a.png").write_bytes(b"x"); os.utime(shots / "a.png", (100, 100))
            (videos / "b.mp4").write_bytes(b"x"); os.utime(videos / "b.mp4", (200, 200))
            (shots / "notes.txt").write_text("no")
            made = []
            out = capture.recent(shots, videos, thumbs, make_thumb=lambda v, t: (made.append(v), t.write_bytes(b"j")))
            self.assertEqual([r["name"] for r in out], ["b.mp4", "a.png"])
            self.assertEqual(out[0]["thumb"], str(thumbs / "b.jpg"))
            self.assertEqual(out[1]["thumb"], str(shots / "a.png"))
            capture.recent(shots, videos, thumbs, make_thumb=lambda v, t: made.append(v))
            self.assertEqual(len(made), 1)      # the still is made once
