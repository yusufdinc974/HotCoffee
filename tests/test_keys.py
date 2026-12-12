"""The key sheet is read from hypr/modules/binds.lua; the README's tables must match it."""
import re
import sys
import unittest
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(REPO))
from hub import keys  # noqa: E402

BINDS = REPO / "hypr" / "modules" / "binds.lua"


class KeysTest(unittest.TestCase):
    def setUp(self):
        self.data = keys.sheet(BINDS)
        self.rows = {r["keys"]: r["what"] for g in self.data for r in g["rows"]}

    def test_every_described_bind_is_on_the_sheet(self):
        for line in BINDS.read_text().splitlines():
            line = line.strip()
            m = re.search(r'desc = "([^"]+)"', line)
            if line.startswith("hl.bind(") and m:
                self.assertIn(m.group(1), self.rows.values(), line)

    def test_known_keys(self):
        self.assertEqual(self.rows["Super + Enter"], "Terminal")
        self.assertEqual(self.rows["Super + /"], "This key sheet")
        self.assertEqual(self.rows["Super + F6"], "Gaming mode")
        self.assertEqual(self.rows["Super + Ctrl + arrows"], "Resize the window")
        self.assertEqual(self.rows["Print"], "Screenshot of a region")

    def test_readme_matches(self):
        readme = (REPO / "README.md").read_text()
        block = re.search(r"<!-- keys:start.*?<!-- keys:end -->", readme, re.S)
        self.assertIsNotNone(block)
        self.assertEqual(block.group(0), keys.markdown(self.data),
                         "README key tables are stale: replace them with `hotcoffee keys --markdown`")


if __name__ == "__main__":
    unittest.main()
