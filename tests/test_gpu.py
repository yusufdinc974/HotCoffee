import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from hub import gpu  # noqa: E402

SMI = """+-----------------------------------------------------------------------------------------+
| Processes:                                                                              |
|  GPU   GI   CI              PID   Type   Process name                        GPU Memory |
|        ID   ID                                                               Usage      |
|=========================================================================================|
|    0   N/A  N/A            1234      G   /usr/bin/Xwayland                         4MiB |
|    0   N/A  N/A           36897    C+G   ...steamapps/common/Portal 2/portal2_linux  812MiB |
+-----------------------------------------------------------------------------------------+
"""


class GpuTest(unittest.TestCase):
    def test_present(self):
        with tempfile.TemporaryDirectory() as tmp:
            self.assertFalse(gpu.nvidia_present(tmp))
            drivers = Path(tmp, "bus/pci/drivers/nvidia")
            drivers.mkdir(parents=True)
            (drivers / "module").mkdir()
            self.assertFalse(gpu.nvidia_present(tmp))      # the driver alone, with no card bound
            (drivers / "0000:01:00.0").mkdir()
            self.assertTrue(gpu.nvidia_present(tmp))

    def test_choice_and_env(self):
        self.assertEqual(gpu.choice({}, True), "nvidia")
        self.assertEqual(gpu.choice({}, False), "intel")
        self.assertEqual(gpu.choice({"games": {"gpu": "intel"}}, True), "intel")
        self.assertEqual(gpu.choice({"games": {"gpu": "nvidia"}}, False), "intel")
        env = gpu.game_env({}, True, base={"PATH": "/bin"})
        self.assertEqual(env["__NV_PRIME_RENDER_OFFLOAD"], "1")
        self.assertEqual(env["PATH"], "/bin")
        self.assertNotIn("__NV_PRIME_RENDER_OFFLOAD", gpu.game_env({"games": {"gpu": "intel"}}, True, base={}))

    def test_parse(self):
        info = gpu.parse_smi("NVIDIA GeForce GTX 1650, 37, 61, 22.45, 812\n")
        self.assertEqual(info, {"name": "NVIDIA GeForce GTX 1650", "use": 37, "temp": 61, "watts": 22, "memory": 812})
        self.assertEqual(gpu.parse_smi(""), {})
        self.assertEqual(gpu.parse_smi("NVIDIA, [N/A], 40, [N/A], 2")["use"], None)
        apps = gpu.parse_apps(SMI)
        self.assertEqual([a["pid"] for a in apps], [1234, 36897])
        self.assertEqual(apps[1]["type"], "C+G")
        self.assertEqual(apps[1]["name"], "portal2_linux")

    def test_steam_running(self):
        with tempfile.TemporaryDirectory() as tmp:
            Path(tmp, "12").mkdir()
            Path(tmp, "12/comm").write_text("bash\n")
            self.assertFalse(gpu.steam_running(tmp))
            Path(tmp, "13").mkdir()
            Path(tmp, "13/comm").write_text("steam\n")
            self.assertTrue(gpu.steam_running(tmp))
        self.assertFalse(gpu.steam_running("/no/such/proc"))


if __name__ == "__main__":
    unittest.main()
