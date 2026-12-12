import sys
import unittest
from datetime import datetime
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from hub import quiet  # noqa: E402

NIGHT = {"plan": True, "from": "22:00", "to": "07:00", "days": "daily"}


def at(day, hhmm):
    # 2026-12-14 is a Monday
    h, m = map(int, hhmm.split(":"))
    return datetime(2026, 12, 14 + day, h, m)


class QuietTest(unittest.TestCase):
    def test_off_without_a_plan(self):
        self.assertFalse(quiet.in_plan({}, at(0, "23:00")))
        self.assertFalse(quiet.in_plan({**NIGHT, "plan": False}, at(0, "23:00")))

    def test_overnight(self):
        self.assertTrue(quiet.in_plan(NIGHT, at(0, "22:00")))
        self.assertTrue(quiet.in_plan(NIGHT, at(1, "03:10")))
        self.assertFalse(quiet.in_plan(NIGHT, at(1, "07:00")))
        self.assertFalse(quiet.in_plan(NIGHT, at(1, "21:59")))

    def test_same_day_window(self):
        lunch = {"plan": True, "from": "12:00", "to": "13:30"}
        self.assertTrue(quiet.in_plan(lunch, at(2, "13:29")))
        self.assertFalse(quiet.in_plan(lunch, at(2, "13:30")))

    def test_days_count_from_the_start(self):
        week = {**NIGHT, "days": "weekdays"}
        self.assertTrue(quiet.in_plan(week, at(4, "23:00")))     # Friday night
        self.assertTrue(quiet.in_plan(week, at(5, "02:00")))     # ... into Saturday
        self.assertFalse(quiet.in_plan(week, at(5, "23:00")))    # Saturday night
        self.assertFalse(quiet.in_plan(week, at(0, "02:00")))    # Sunday night into Monday
        end = {**NIGHT, "days": "weekends"}
        self.assertTrue(quiet.in_plan(end, at(0, "02:00")))

    def test_bad_times_mean_no_plan(self):
        self.assertFalse(quiet.in_plan({"plan": True, "from": "25:00", "to": "07:00"}, at(0, "23:00")))
        self.assertFalse(quiet.in_plan({"plan": True, "from": "07:00", "to": "07:00"}, at(0, "07:00")))

    def test_clock(self):
        self.assertEqual(quiet.clock("7"), "07:00")
        self.assertEqual(quiet.clock("22:30"), "22:30")
        self.assertIsNone(quiet.clock("24:00"))
        self.assertIsNone(quiet.clock("noon"))


if __name__ == "__main__":
    unittest.main()
