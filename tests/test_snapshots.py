import os
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from hub import snapshots as snap  # noqa: E402


def client(addr, cls, ws, title="", pid=0, floating=False, at=(0, 0), size=(800, 600)):
    return {"address": addr, "class": cls, "title": title, "workspace": {"id": ws}, "pid": pid,
            "floating": floating, "at": list(at), "size": list(size), "mapped": True}


def term(inner):
    return ["kitty", "-e", "sh", "-c", inner]


class SnapshotTest(unittest.TestCase):
    def fake_proc(self, d):
        """A /proc with firefox (pid 10) and a kitty (pid 20) whose shell (pid 21) is in /work."""
        proc = Path(d)
        (proc / "10" / "task" / "10").mkdir(parents=True)
        (proc / "10" / "cmdline").write_bytes(b"/usr/lib/firefox/firefox\0--name\0x\0")
        (proc / "20" / "task" / "20").mkdir(parents=True)
        (proc / "20" / "task" / "20" / "children").write_text("21")
        (proc / "21").mkdir()
        os.symlink("/work", proc / "21" / "cwd")
        return str(proc)

    def test_take(self):
        with tempfile.TemporaryDirectory() as d:
            proc = self.fake_proc(d)
            clients = [client("0x1", "firefox", 2, "Docs", pid=10),
                       client("0x2", "kitty", 1, "bash", pid=20, floating=True, at=(100, 50)),
                       client("0x3", "Hidden", -98), client("0x4", "x", 1, "HotCoffee Focus")]
            s = snap.take("school", clients, 2, proc=proc, now=5)
            self.assertEqual([w["class"] for w in s["windows"]], ["kitty", "firefox"])
            self.assertEqual(s["windows"][0]["cwd"], "/work")
            self.assertEqual(s["windows"][1]["command"], ["/usr/lib/firefox/firefox", "--name", "x"])
            self.assertEqual((s["focus"], s["saved"]), (2, 5))
            self.assertEqual(snap.summary(s), "2 windows: kitty, firefox")

    def test_plan_moves_open_windows_and_starts_missing(self):
        saved = {"windows": [
            {"class": "firefox", "title": "Docs", "workspace": 3, "floating": False, "at": [0, 0], "size": [1, 1], "command": ["firefox"]},
            {"class": "firefox", "title": "Mail", "workspace": 3, "floating": False, "at": [0, 0], "size": [1, 1], "command": ["firefox"]},
            {"class": "kitty", "title": "", "workspace": 4, "floating": True, "at": [10, 20], "size": [300, 200], "cwd": "/work"}]}
        now = [client("0xa", "firefox", 1, "Mail"), dict(client("0xb", "kitty", 1), _cwd="/elsewhere")]
        steps = snap.plan(saved, now, term)
        self.assertEqual(steps[0][0], "launch")                       # Docs is not open
        self.assertEqual(steps[1][:3], ("move", "0xa", 3))           # the open Mail window goes where Mail was
        self.assertEqual(steps[2][0], "launch")                       # a terminal in another folder is not reused
        self.assertIn("cd /work", steps[2][1][-1])
        lines = snap.dispatches(steps[2])
        self.assertEqual(lines, ['hl.dsp.exec_cmd("kitty -e sh -c \'cd /work && exec \\"${SHELL:-sh}\\"\'", '
                                 '{ workspace = "4 silent", float = true })'])
        no_reuse = snap.plan(saved, now, term, reuse=False)
        self.assertTrue(all(s[0] == "launch" for s in no_reuse))

    def test_floating_move(self):
        win = {"floating": True, "at": [10, 20], "size": [300, 200]}
        lines = snap.dispatches(("move", "0xa", 2, win))
        self.assertEqual(lines[0], 'hl.dsp.window.move({ workspace = 2, follow = false, window = "address:0xa" })')
        self.assertIn("exact = true", lines[2])

    def test_store(self):
        with tempfile.TemporaryDirectory() as d:
            snaps = snap.put([], {"name": "School", "windows": []}, slot=1)
            snaps = snap.put(snaps, {"name": "Code", "windows": []}, slot=1)       # the key moves over
            self.assertIsNone(snap.find(snaps, "school").get("slot"))
            self.assertEqual(snap.find(snaps, slot=1)["name"], "Code")
            snaps = snap.put(snaps, {"name": "code", "windows": [{"class": "a"}]})   # same name: replaced, key kept
            self.assertEqual(len(snaps), 2)
            self.assertEqual(snap.find(snaps, slot=1)["windows"], [{"class": "a"}])
            snap.save_all(d, snaps)
            self.assertEqual([s["name"] for s in snap.load(d)], ["School", "code"])
