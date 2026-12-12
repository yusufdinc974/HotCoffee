"""Tests for hub/spaces.py: Godot facts, layouts, the reading shelf and quick notes.
Everything happens in a temporary home; nothing is started."""
import os
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from hub import spaces  # noqa: E402


class Sandbox(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.home = Path(self.tmp.name)
        os.environ["HOTCOFFEE_HOME"] = str(self.home)

    def tearDown(self):
        os.environ.pop("HOTCOFFEE_HOME", None)
        self.tmp.cleanup()


class GodotTest(Sandbox):
    def test_reads_project_godot(self):
        game = self.home / "game"
        game.mkdir()
        (game / "project.godot").write_text(
            '; comment\n[application]\n\nconfig/name="Star Hopper"\nrun/main_scene="res://scenes/main.tscn"\n'
            'config/features=PackedStringArray("4.3", "Forward Plus")\nconfig/icon="res://icon.png"\n')
        (game / "icon.png").write_bytes(b"\x89PNG")
        info = spaces.godot_info(game)
        self.assertEqual(info["name"], "Star Hopper")
        self.assertEqual(info["version"], "4.3")
        self.assertEqual(info["main_scene"], "scenes/main.tscn")
        self.assertEqual(info["icon"], str(game / "icon.png"))
        self.assertFalse(info["csharp"])

    def test_no_project(self):
        self.assertIsNone(spaces.godot_info(self.home))


class LayoutTest(Sandbox):
    def test_plans(self):
        term = lambda line: ["term", "-e", line]
        settings = {"apps": {"editor": "myedit --new", "browser": "browse"}}
        code = spaces.plan("code", self.home, settings, term)
        self.assertEqual(code[0], ("editor", ["myedit", "--new", str(self.home)]))
        self.assertEqual([w for w, _ in code], ["editor", "terminal", "terminal"])
        web = spaces.plan("web", self.home, settings, term)
        self.assertEqual(web[0], ("browser", ["browse"]))
        with self.assertRaises(SystemExit):
            spaces.plan("nope", self.home, settings, term)


class ShelfTest(Sandbox):
    def test_newest_first_and_kinds(self):
        books = self.home / "Books" / "manga"
        books.mkdir(parents=True)
        (self.home / "Documents").mkdir()
        old = self.home / "Documents" / "paper_one.pdf"
        old.write_bytes(b"%PDF")
        os.utime(old, (1000, 1000))
        new = books / "volume.cbz"
        new.write_bytes(b"PK")
        (self.home / "Documents" / "notes.txt").write_text("no")
        found = spaces.shelf({})
        self.assertEqual([f["kind"] for f in found], ["Comic", "PDF"])
        self.assertEqual(found[1]["name"], "paper one")
        self.assertEqual(spaces.reader_for(str(old), {"read": {"app": "myreader"}}), ["myreader"])


class NotesTest(Sandbox):
    def test_add_and_recent(self):
        settings = {"notes": {"folder": "~/Vault/School"}}
        inbox = spaces.add_note("first idea", settings, now=0)
        spaces.add_note("second\nwith two lines", settings, now=60)
        self.assertEqual(inbox, self.home / "Vault" / "School" / "Inbox.md")
        self.assertTrue(inbox.read_text().startswith("# Inbox\n"))
        notes = spaces.recent_notes(settings)
        self.assertEqual([n["text"] for n in notes], ["second\nwith two lines", "first idea"])
        with self.assertRaises(SystemExit):
            spaces.add_note("   ", settings)


if __name__ == "__main__":
    unittest.main()
