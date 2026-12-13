import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from hub import focus  # noqa: E402

T0 = 1_800_000_000      # a fixed moment


class FocusTest(unittest.TestCase):
    def setUp(self):
        self.cfg = focus.config({"focus": {"work": 25, "short": 5, "long": 15, "rounds": 2}})

    def test_config_limits(self):
        cfg = focus.config({"focus": {"work": 0, "short": "x", "rounds": 99}})
        self.assertEqual((cfg["work"], cfg["short"], cfg["long"], cfg["rounds"]), (1, 5, 15, 12))

    def test_a_round_then_breaks(self):
        s = focus.start(focus.blank(T0), self.cfg, T0, quest=3)
        self.assertEqual((s["phase"], s["until"], s["quest"]), ("work", T0 + 1500, 3))
        s, earned = focus.tick(s, self.cfg, T0 + 1499)
        self.assertFalse(earned)
        s, earned = focus.tick(s, self.cfg, T0 + 1500)
        self.assertTrue(earned)
        self.assertEqual((s["phase"], s["today_rounds"], s["today_minutes"], s["round"]), ("short", 1, 25, 1))
        # break over: the next round waits for you (auto_work off)
        s, _ = focus.tick(s, self.cfg, T0 + 1800)
        self.assertEqual((s["phase"], s["ready"]), ("idle", "work"))
        s = focus.start(s, self.cfg, T0 + 1900)
        s, _ = focus.tick(s, self.cfg, T0 + 3400)
        self.assertEqual(s["phase"], "long")          # second round of two: the long break
        s, _ = focus.tick(s, self.cfg, T0 + 3400 + 900)
        self.assertEqual((s["phase"], s["round"], s["today_rounds"]), ("idle", 0, 2))

    def test_a_round_long_ago_earns_nothing(self):
        s = focus.start(focus.blank(T0), self.cfg, T0)
        s, earned = focus.tick(s, self.cfg, T0 + 1500 + 3600)
        self.assertFalse(earned)
        self.assertEqual((s["phase"], s["today_rounds"]), ("idle", 0))

    def test_pause_and_more(self):
        s = focus.start(focus.blank(T0), self.cfg, T0)
        s = focus.pause(s, T0 + 600)
        self.assertEqual(focus.remaining(s, T0 + 5000), 900)
        s, _ = focus.tick(s, self.cfg, T0 + 99999)    # paused: time does not run out
        self.assertEqual(s["phase"], "work")
        s = focus.resume(s, T0 + 5000)
        self.assertEqual(s["until"], T0 + 5900)
        s = focus.add_minutes(s, T0 + 5000, 5)
        self.assertEqual(focus.remaining(s, T0 + 5000), 1200)

    def test_skip_gives_no_tomato(self):
        s = focus.start(focus.blank(T0), self.cfg, T0)
        s, earned = focus.finish(s, self.cfg, T0 + 60, credit=False)
        self.assertFalse(earned)
        self.assertEqual((s["phase"], s["today_rounds"]), ("short", 0))

    def test_new_day_counts_again(self):
        s = dict(focus.blank(T0), today_rounds=6, round=1)
        s = focus.fresh_day(s, T0 + 86400 * 2)
        self.assertEqual((s["today_rounds"], s["round"]), (0, 0))

    def test_view(self):
        s = focus.start(focus.blank(T0), self.cfg, T0)
        v = focus.view(s, self.cfg, T0 + 100)
        self.assertEqual((v["left"], v["name"], v["running"], v["rounds"]), (1400, "Focus", True, 2))
