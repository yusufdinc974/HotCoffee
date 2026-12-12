import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from hub import vpn, helpers  # noqa: E402

NMCLI = "\n".join([
    "kahve:aaaa:802-11-wireless:yes:wlan0",
    "work\\: office:bbbb:vpn:no:",
    "home-wg:cccc:wireguard:yes:home-wg",
    "lo:dddd:loopback:yes:lo",
])


class VpnTest(unittest.TestCase):
    def test_parse_keeps_vpns_only(self):
        items = vpn.parse_connections(NMCLI)
        self.assertEqual([c["name"] for c in items], ["work: office", "home-wg"])
        self.assertEqual(items[1]["kind"], "wireguard")
        self.assertTrue(items[1]["active"])
        self.assertFalse(items[0]["active"])

    def test_find(self):
        items = vpn.parse_connections(NMCLI)
        self.assertEqual(vpn.find(items, "cccc")["name"], "home-wg")
        self.assertEqual(vpn.find(items, "WORK")["name"], "work: office")
        self.assertIsNone(vpn.find(items, "nope"))

    def test_last_used_is_remembered(self):
        d = Path(tempfile.mkdtemp())
        self.assertEqual(vpn.last(d), "")
        vpn.remember(d, "home-wg")
        self.assertEqual(vpn.last(d), "home-wg")

    def test_import_checks_the_file(self):
        with self.assertRaises(RuntimeError):
            vpn.import_file("/nowhere/x.conf")
        f = Path(tempfile.mkdtemp()) / "x.txt"
        f.write_text("x")
        with self.assertRaises(RuntimeError):
            vpn.import_file(str(f))

    def test_no_idle_sleep_while_agents_work(self):
        d = Path(tempfile.mkdtemp())
        (d / "agents.json").write_text('{"sessions": [{"state": "working"}]}')
        with mock.patch.object(helpers, "on_ac", return_value=False):
            self.assertFalse(helpers.should_suspend({}, d))
            self.assertTrue(helpers.should_suspend({"power": {"agentsKeepAwake": False}}, d))
            (d / "agents.json").write_text('{"sessions": [{"state": "done"}]}')
            self.assertTrue(helpers.should_suspend({}, d))


if __name__ == "__main__":
    unittest.main()
