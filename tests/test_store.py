"""Tests for the agent session states: python3 -m unittest discover tests   (standard library only)."""
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from hub.store import Store                # noqa: E402


class States(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.store = Store(Path(self.tmp.name) / "state")

    def tearDown(self):
        self.tmp.cleanup()

    def send(self, kind, **extra):
        event = {"agent": "claude-code", "session": "s1", "cwd": self.tmp.name, "kind": kind}
        event.update(extra)
        return self.store.apply(event)[0]["state"]

    def test_late_after_hook_keeps_a_finished_agent_done(self):
        # Stop and the last tool's PostToolUse run side by side; the resume can land last
        self.send("start")
        self.send("prompt", detail="do it")
        self.send("tool", tool="Bash", detail="ls")
        self.assertEqual(self.send("done", detail="Finished"), "done")
        self.assertEqual(self.send("resume"), "done")

    def test_resume_ends_a_wait_for_you(self):
        self.send("start")
        self.send("prompt", detail="do it")
        self.assertEqual(self.send("needs", tool="Bash", detail="rm x"), "needs")
        self.assertEqual(self.send("resume"), "working")


if __name__ == "__main__":
    unittest.main()
