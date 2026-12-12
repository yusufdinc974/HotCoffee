import json
import sys
import tarfile
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from hub import backup  # noqa: E402


class BackupTest(unittest.TestCase):
    def setUp(self):
        t = Path(tempfile.mkdtemp())
        self.c, self.s, self.d = t / "c", t / "s", t / "d"
        for p in (self.c, self.s, self.d / "calendar" / "local"):
            p.mkdir(parents=True)
        (self.c / "settings.json").write_text('{"theme": "mint"}')
        (self.s / "game.json").write_text('{"xp": 5}')
        (self.d / "calendar" / "local" / "a.ics").write_text("event")
        self.settings = {"theme": "mint", "backup": {"folder": str(t / "bk"), "keep": 2}}

    def test_round_trip(self):
        path = backup.make(self.settings, self.c, self.s, self.d)
        (self.s / "game.json").write_text('{"xp": 999}')
        (self.d / "calendar" / "local" / "a.ics").unlink()
        safety, done = backup.restore(path, self.settings, self.c, self.s, self.d)
        self.assertEqual(json.loads((self.s / "game.json").read_text()), {"xp": 5})
        self.assertTrue((self.d / "calendar" / "local" / "a.ics").exists())
        self.assertIn("state/game.json", done)
        self.assertTrue(Path(safety).exists())

    def test_unknown_paths_are_never_written(self):
        bad = Path(self.settings["backup"]["folder"]) / "hotcoffee-evil.tar.gz"
        bad.parent.mkdir(parents=True)
        evil = self.d.parent / "evil.txt"
        evil.write_text("x")
        with tarfile.open(bad, "w:gz") as tar:
            tar.add(str(evil), arcname="../../evil.txt")
            tar.add(str(evil), arcname="config/../../escape.txt")
            m = self.d.parent / "manifest.json"
            m.write_text('{"version": 1}')
            tar.add(str(m), arcname="manifest.json")
        _, done = backup.restore(bad, self.settings, self.c, self.s, self.d)
        self.assertEqual(done, [])

    def test_prune_keeps_the_newest_daily_ones(self):
        for _ in range(4):
            backup.make(self.settings, self.c, self.s, self.d, label="auto")
            import time
            time.sleep(1.05)
        backup.make(self.settings, self.c, self.s, self.d, label="manual")
        backup.prune(self.settings)
        labels = [b["label"] for b in backup.listing(self.settings)]
        self.assertEqual(labels.count("auto"), 2)
        self.assertEqual(labels.count("manual"), 1)


if __name__ == "__main__":
    unittest.main()
