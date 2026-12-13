"""Claude's desktop app from Anthropic's apt repository, unpacked into a sandbox home."""
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from hub import apps, claudeapp, updates  # noqa: E402

RELEASE = b"""Origin: Anthropic
SHA256:
 aaaa 86012 main/binary-amd64/Packages
 bbbb 9565 main/binary-amd64/Packages.gz
SHA512:
 cccc 86012 main/binary-amd64/Packages
"""

PACKAGES = b"""Package: claude-desktop
Version: 19.10000.2
Filename: pool/main/c/claude-desktop/claude-desktop_19.10000.2_amd64.deb
SHA256: new

Package: claude-desktop
Version: 19.9903.1
Filename: pool/main/c/claude-desktop/claude-desktop_19.9903.1_amd64.deb
SHA256: old

Package: something-else
Version: 99
Filename: pool/x.deb
"""


class ClaudeAppTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.home = Path(self.temp.name)
        self.places = apps.Places(home=self.home)

    def tearDown(self):
        self.temp.cleanup()

    def test_release_and_packages(self):
        self.assertEqual(claudeapp.release_sha256(RELEASE, "main/binary-amd64/Packages"), "aaaa")
        self.assertEqual(claudeapp.release_sha256(RELEASE, "main/binary-arm64/Packages"), "")
        self.assertEqual(claudeapp.newest(PACKAGES), ("19.10000.2", "pool/main/c/claude-desktop/claude-desktop_19.10000.2_amd64.deb", "new"))
        self.assertGreater(claudeapp.version_key("19.10000.2"), claudeapp.version_key("19.9903.1"))

    def test_wrong_key_is_refused(self):
        with tempfile.TemporaryDirectory() as work:
            self.assertFalse(claudeapp.verify_release(b"not a key", b"Release", b"sig", work))

    def fake_deb(self):
        build = self.home / "build"
        lib = build / "payload/usr/lib/claude-desktop"
        lib.mkdir(parents=True)
        (lib / "claude-desktop").write_text("#!/bin/sh\n")
        (lib / "chrome-sandbox").write_text("")
        icon = build / "payload/usr/share/icons/hicolor/256x256/apps/claude-desktop.png"
        icon.parent.mkdir(parents=True)
        icon.write_bytes(b"png")
        subprocess.run(["bsdtar", "-cJf", str(build / "data.tar.xz"), "-C", str(build / "payload"), "usr"], check=True)
        (build / "debian-binary").write_text("2.0\n")
        deb = self.home / "claude.deb"
        subprocess.run(["bsdtar", "--format", "ar", "-cf", str(deb), "-C", str(build), "debian-binary", "data.tar.xz"], check=True)
        return deb

    def test_unpack_into_home(self):
        claudeapp.unpack(self.fake_deb(), self.places, "19.9903.1")
        app = self.places.apps / "claude-desktop"
        self.assertTrue((app / "claude-desktop").exists())
        self.assertFalse((app / "chrome-sandbox").exists())
        self.assertEqual(claudeapp.installed_version(self.places), "19.9903.1")
        launcher = self.places.bin / "claude-desktop"
        self.assertIn("--ozone-platform=wayland", launcher.read_text())
        entry = (self.places.data / "applications" / "com.anthropic.Claude.desktop").read_text()
        self.assertIn(f"Exec={launcher} %U", entry)
        self.assertIn("StartupWMClass=com.anthropic.Claude", entry)
        self.assertTrue((self.places.data / "icons/hicolor/256x256/apps/claude-desktop.png").exists())
        self.assertTrue(apps.installed(apps.BY_ID["claude"], self.places))
        claudeapp.unpack(self.fake_deb_again(), self.places, "19.10000.2")
        self.assertEqual(claudeapp.installed_version(self.places), "19.10000.2")

    def fake_deb_again(self):
        import shutil
        shutil.rmtree(self.home / "build")
        return self.fake_deb()

    def test_update_entry_and_line(self):
        self.assertEqual(claudeapp.update_entry(self.places), [])   # not installed: no network asked
        line = updates.update_line({"checked": 1, "apps": [{"name": "Claude", "old": "1", "new": "2", "app": "claude"}]}, "/x")
        self.assertIn("hotcoffee apps install claude", line)


if __name__ == "__main__":
    unittest.main()
