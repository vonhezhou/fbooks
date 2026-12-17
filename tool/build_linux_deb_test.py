"""Linux 安装包的版本、文件交接和打包边界。"""

from configparser import ConfigParser
import json
from pathlib import Path
import tempfile
import unittest

import build_linux_deb as deb


class LinuxPackageTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.bundle = Path(tmp.name) / "bundle"
        self.package = Path(tmp.name) / "package"
        for name in ("fbooks", "lib/libapp.so", "lib/libflutter_linux_gtk.so", "data/icudtl.dat"):
            path = self.bundle / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(b"fixture")
        self.version = self.bundle / "data/flutter_assets/version.json"
        self.version.parent.mkdir()

    def test_artifact_version_and_revision(self):
        info = {"package_name": "fbooks", "version": "2.1.0", "build_number": "17"}
        self.version.write_text(json.dumps(info))
        self.assertEqual(deb.package_version(self.bundle, 2), "2.1.0+17-2")
        with self.assertRaises(ValueError):
            deb.package_version(self.bundle, 0)
        for change in ({"package_name": "other"}, {"build_number": "17\nDepends: other"}):
            self.version.write_text(json.dumps(info | change))
            with self.assertRaises(ValueError):
                deb.package_version(self.bundle, 1)

    def test_desktop_hands_local_files_to_the_installed_binary(self):
        (self.bundle / "debug.log").write_text("not for distribution")
        app = deb.stage(self.bundle, self.package)
        config = ConfigParser(interpolation=None)
        config.read(self.package / "usr/share/applications" / deb.DESKTOP.name)
        entry = config["Desktop Entry"]
        executable, *arguments = entry["Exec"].split()
        self.assertEqual(arguments, ["--", "%F"])
        command = self.package / executable.lstrip("/")
        self.assertTrue(command.samefile(app / "fbooks"))
        icon = self.package / "usr/share/pixmaps" / (entry["Icon"] + ".png")
        self.assertTrue(icon.is_file())
        self.assertFalse((app / "debug.log").exists())
        types = set(entry["MimeType"].split(";"))
        self.assertIn("application/vnd.comicbook+zip", types)
        unrelated = {"application/zip", "application/octet-stream", "text/html", "inode/directory"}
        self.assertTrue(types.isdisjoint(unrelated))

    def test_missing_engine_or_link_outside_bundle_is_rejected(self):
        secret = self.bundle.parent / "private"
        secret.write_text("fixture")
        link = self.bundle / "data/extra"
        link.symlink_to(secret)
        with self.assertRaises(ValueError):
            deb.stage(self.bundle, self.package)
        link.unlink()
        (self.bundle / "lib/libflutter_linux_gtk.so").unlink()
        with self.assertRaises(ValueError):
            deb.stage(self.bundle, self.package)
        self.assertFalse(self.package.exists())


if __name__ == "__main__":
    unittest.main()
