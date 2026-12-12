import json
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from hub import helpers  # noqa: E402


class IdleConfTest(unittest.TestCase):
    def test_default_has_three_steps_and_no_lock(self):
        conf = helpers.hypridle_conf({}, "hotcoffee")
        self.assertEqual(conf.count("listener {"), 3)
        self.assertIn("timeout = 240", conf)
        self.assertIn("on-timeout = hotcoffee idle off", conf)
        self.assertIn("on-resume = hotcoffee idle on", conf)
        self.assertIn("on-timeout = hotcoffee idle suspend", conf)
        self.assertNotIn("lock", conf.split("general {")[1].split("}")[0])

    def test_lock_only_when_switched_on(self):
        conf = helpers.hypridle_conf({"lock": {"enabled": True}}, "hotcoffee")
        self.assertIn("lock_cmd = hotcoffee lock", conf)
        self.assertNotIn("before_sleep_cmd", conf)
        conf = helpers.hypridle_conf({"lock": {"enabled": True}, "power": {"lockOnSuspend": True}}, "hotcoffee")
        self.assertIn("before_sleep_cmd = hotcoffee lock", conf)
        conf = helpers.hypridle_conf({"power": {"lockOnSuspend": True}}, "hotcoffee")
        self.assertNotIn("lock", conf.split("general {")[1].split("}")[0])

    def test_zero_means_never(self):
        conf = helpers.hypridle_conf({"idle": {"dim": 0, "suspend": 0}}, "hotcoffee")
        self.assertEqual(conf.count("listener {"), 1)
        self.assertIn("timeout = 480", conf)


class SuspendTest(unittest.TestCase):
    def setUp(self):
        self.dir = Path(tempfile.mkdtemp())

    def test_battery_sleeps_ac_does_not(self):
        with mock.patch.object(helpers, "on_ac", return_value=False):
            self.assertTrue(helpers.should_suspend({}, self.dir))
        with mock.patch.object(helpers, "on_ac", return_value=True):
            self.assertFalse(helpers.should_suspend({}, self.dir))
            self.assertTrue(helpers.should_suspend({"idle": {"suspendOnAC": True}}, self.dir))

    def test_keep_awake_wins(self):
        with mock.patch.object(helpers, "on_ac", return_value=False), \
             mock.patch.object(helpers, "awake_state", return_value={"on": True, "pid": 1}):
            self.assertFalse(helpers.should_suspend({}, self.dir))

    def test_stale_awake_file_reads_as_off(self):
        (self.dir / "awake.json").write_text(json.dumps({"on": True, "pid": 999999999}))
        self.assertFalse(helpers.awake_state(self.dir)["on"])
        self.assertFalse(helpers.awake_state(Path(tempfile.mkdtemp()))["on"])

    def test_undim_brings_back_only_what_dim_took(self):
        calls = []
        run = lambda cmd, **kw: calls.append(cmd)
        with mock.patch.object(helpers.subprocess, "run", side_effect=run), \
             mock.patch.object(helpers.shutil, "which", return_value="/usr/bin/brightnessctl"):
            helpers.undim(self.dir)                     # nothing dimmed: nothing to do
            self.assertEqual(calls, [])
            with mock.patch.object(helpers, "brightness", return_value=(10, 100)):
                helpers.dim(self.dir)                   # already dark: left alone
            self.assertEqual(calls, [])
            with mock.patch.object(helpers, "brightness", return_value=(80, 100)):
                helpers.dim(self.dir)
            self.assertEqual(calls[-1][-1], "15%")
            helpers.undim(self.dir)
            self.assertEqual(calls[-1][-1], "80")
            self.assertFalse((self.dir / "dim.json").exists())


class NightTest(unittest.TestCase):
    def test_temperature_is_kept_in_range(self):
        self.assertEqual(helpers.night_temperature({}), 4000)
        self.assertEqual(helpers.night_temperature({"night": {"temperature": 200}}), 1000)
        self.assertEqual(helpers.night_temperature({"night": {"temperature": "warm"}}), 4000)

    def test_off_with_nothing_running(self):
        d = Path(tempfile.mkdtemp())
        self.assertFalse(helpers.set_night(d, False, 4000)["on"])
        self.assertFalse(helpers.night_state(d)["on"])


if __name__ == "__main__":
    unittest.main()
