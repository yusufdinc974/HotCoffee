import json
import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

REPO = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(REPO))
from hub import paths  # noqa: E402


class ReadTest(unittest.TestCase):
    H = "/home/barista"

    def test_forms(self):
        r = lambda t: paths.read(t, self.H)  # noqa: E731
        self.assertEqual(r("/etc/hosts"), "/etc/hosts")
        self.assertEqual(r("~"), self.H)
        self.assertEqual(r("~/Videos/a.mp4"), self.H + "/Videos/a.mp4")
        self.assertEqual(r("$HOME/x"), self.H + "/x")
        self.assertEqual(r("${HOME}/x"), self.H + "/x")
        self.assertEqual(r("'/tmp/My File.mp4'"), "/tmp/My File.mp4")
        self.assertEqual(r('"~/My File.mp4"'), self.H + "/My File.mp4")
        self.assertEqual(r("'/tmp/still typ"), "/tmp/still typ")
        self.assertEqual(r("/tmp/My\\ File.mp4"), "/tmp/My File.mp4")
        self.assertEqual(r("file:///tmp/My%20File.mp4"), "/tmp/My File.mp4")
        self.assertEqual(r("file://localhost/tmp/a"), "/tmp/a")
        self.assertEqual(r("  /tmp//a/  "), "/tmp/a/")
        self.assertIsNone(r("firefox"))
        self.assertIsNone(r("chess.com"))

    def test_looks_like_path(self):
        for yes in ("/", "~", "~/x", "file:///x", "'/x y'", '"~/x', "$HOME/x"):
            self.assertTrue(paths.looks_like_path(yes), yes)
        for no in ("firefox", "~x", "w chess.com", "> ls /", "#fff"):
            self.assertFalse(paths.looks_like_path(no), no)


class CompleteTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.home = self.tmp.name
        root = Path(self.home)
        (root / "Videos" / "rec").mkdir(parents=True)
        (root / "Videos" / "trailer.mp4").write_text("x")
        (root / "Videos" / "Trailer old.mp4").write_text("x")
        (root / "Videos" / ".hidden").write_text("x")
        run = root / "Videos" / "make.sh"
        run.write_text("#!/bin/sh\n")
        run.chmod(0o755)

    def tearDown(self):
        self.tmp.cleanup()

    def names(self, text):
        return [e["name"] for e in paths.complete(text, self.home)["entries"]]

    def test_listing(self):
        self.assertEqual(self.names("~/Videos/"), ["rec", "make.sh", "Trailer old.mp4", "trailer.mp4"])
        self.assertEqual(self.names("~/Videos/tr"), ["Trailer old.mp4", "trailer.mp4"])
        self.assertEqual(self.names("~/Videos/old"), ["Trailer old.mp4"])     # contains, after starts
        self.assertEqual(self.names("~/Videos/."), [".hidden"])
        self.assertEqual(self.names("~/Videos/make.sh"), [])                 # already typed in full

    def test_kinds(self):
        out = paths.complete("~/Videos", self.home)
        self.assertEqual(out["kind"], "dir")
        self.assertEqual(out["shown"], "~/Videos")
        out = paths.complete("'~/Videos/make.sh'", self.home)
        self.assertEqual((out["kind"], out["exec"]), ("file", True))
        out = paths.complete("~/Videos/nope", self.home)
        self.assertEqual(out["kind"], "missing")
        rec = [e for e in paths.complete("~/Videos/", self.home)["entries"] if e["name"] == "rec"][0]
        self.assertTrue(rec["dir"])
        self.assertEqual(rec["shown"], "~/Videos/rec")

    def test_common_start(self):
        self.assertEqual(paths.common_start(["trailer.mp4", "trailer-2.mp4"]), "trailer")
        self.assertEqual(paths.common_start([]), "")

    def test_cli(self):
        env = dict(os.environ, HOME=self.home, HOTCOFFEE_HOME=self.home, HOTCOFFEE_DRY_RUN="1",
                   XDG_CONFIG_HOME=self.home + "/.config", XDG_STATE_HOME=self.home + "/.state")
        rice = [sys.executable, str(REPO / "bin" / "rice"), "path"]
        out = subprocess.run(rice + ["complete", "~/Videos/tr"], env=env, capture_output=True, text=True)
        self.assertEqual([e["name"] for e in json.loads(out.stdout)["entries"]], ["Trailer old.mp4", "trailer.mp4"])
        out = subprocess.run(rice + ["run", "~/Videos/make.sh"], env=env, capture_output=True, text=True)
        self.assertEqual(json.loads(out.stdout)[-1], self.home + "/Videos/make.sh")
        out = subprocess.run(rice + ["open", "file://" + self.home + "/Videos/trailer.mp4"], env=env, capture_output=True, text=True)
        self.assertEqual(json.loads(out.stdout), ["xdg-open", self.home + "/Videos/trailer.mp4"])
        out = subprocess.run(rice + ["run", "~/Videos/trailer.mp4"], env=env, capture_output=True, text=True)
        self.assertNotEqual(out.returncode, 0)


if __name__ == "__main__":
    unittest.main()
