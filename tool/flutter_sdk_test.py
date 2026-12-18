"""隔离 SDK 的版本、完整性和写入边界回归。"""

import hashlib
import json
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import flutter_sdk


class SDKValidationTest(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)
        self.sdk = self.root / "sdk"
        self.target = self.sdk / flutter_sdk.TARGET
        self.target.parent.mkdir(parents=True)
        self.target.write_text("original")
        version = self.sdk / "bin/cache/flutter.version.json"
        version.parent.mkdir(parents=True)
        self.version = version
        self.metadata = {"frameworkRevision": "framework", "engineRevision": "engine"}
        self.version.write_text(json.dumps(self.metadata))
        self.manifest = {
            **self.metadata,
            "originalSHA256": hashlib.sha256(b"original").hexdigest(),
            "patchedSHA256": hashlib.sha256(b"patched").hexdigest(),
        }

    def test_original_and_patched_sdk_require_their_own_source_hash(self):
        flutter_sdk.validate_sdk(self.sdk, self.manifest, patched=False)
        with self.assertRaisesRegex(RuntimeError, "摘要不匹配"):
            flutter_sdk.validate_sdk(self.sdk, self.manifest, patched=True)
        self.target.write_text("patched")
        flutter_sdk.validate_sdk(self.sdk, self.manifest, patched=True)

    def test_same_framework_with_different_engine_is_rejected(self):
        self.metadata["engineRevision"] = "different-engine"
        self.version.write_text(json.dumps(self.metadata))
        with self.assertRaisesRegex(RuntimeError, "engineRevision"):
            flutter_sdk.validate_sdk(self.sdk, self.manifest, patched=False)

    def test_windows_archive_line_endings_only_apply_to_unpatched_sources(self):
        self.target.write_bytes(b"one\r\ntwo\r\n")
        expected = hashlib.sha256(b"one\ntwo\n").hexdigest()
        self.manifest.update(originalSHA256=expected, patchedSHA256=expected)
        if os.name == "nt":
            flutter_sdk.validate_sdk(self.sdk, self.manifest, patched=False)
            self.assertEqual(self.target.read_bytes(), b"one\r\ntwo\r\n")
        else:
            with self.assertRaisesRegex(RuntimeError, "摘要不匹配"):
                flutter_sdk.validate_sdk(self.sdk, self.manifest, patched=False)
        with self.assertRaisesRegex(RuntimeError, "摘要不匹配"):
            flutter_sdk.validate_sdk(self.sdk, self.manifest, patched=True)
        self.target.write_bytes(b"one\r\ntampered\r\n")
        with self.assertRaisesRegex(RuntimeError, "摘要不匹配"):
            flutter_sdk.validate_sdk(self.sdk, self.manifest, patched=False)

    def test_source_tampering_is_rejected_even_with_matching_version(self):
        self.target.write_text("unreviewed change")
        with self.assertRaisesRegex(RuntimeError, "摘要不匹配"):
            flutter_sdk.validate_sdk(self.sdk, self.manifest, patched=False)

    def test_source_symlink_outside_sdk_is_rejected_before_patch(self):
        shared_source = self.root / "shared-source.dart"
        shared_source.write_text("original")
        self.target.unlink()
        self.target.symlink_to(shared_source)
        with self.assertRaises(ValueError):
            flutter_sdk.validate_sdk(self.sdk, self.manifest, patched=False)
        self.assertEqual(shared_source.read_text(), "original")

    def test_shared_cache_symlink_is_rejected(self):
        shared_cache = self.root / "shared-cache"
        (self.sdk / "bin/cache").rename(shared_cache)
        (self.sdk / "bin/cache").symlink_to(shared_cache, target_is_directory=True)
        with self.assertRaises(ValueError):
            flutter_sdk.validate_sdk(self.sdk, self.manifest, patched=False)

    def test_git_worktree_reference_is_rejected_without_creating_destination(self):
        (self.sdk / ".git").write_text("gitdir: /some/shared/index")
        destination = self.root / "prepared"
        with self.assertRaisesRegex(RuntimeError, "独立 .git"):
            flutter_sdk.prepare(self.sdk, destination, self.manifest, self.root / "patch")
        self.assertFalse(destination.exists())

    def test_nested_shared_cache_link_is_rejected_before_copy(self):
        (self.sdk / ".git").mkdir()
        external = self.root / "shared-dart-sdk"
        external.mkdir()
        (self.sdk / "bin/cache/dart-sdk").symlink_to(external, target_is_directory=True)
        destination = self.root / "prepared"
        with self.assertRaises(ValueError):
            flutter_sdk.prepare(self.sdk, destination, self.manifest, self.root / "patch")
        self.assertFalse(destination.exists())

    def add_rendering_patch(self):
        target = self.sdk / "packages/flutter/lib/src/rendering/object.dart"
        target.parent.mkdir(parents=True)
        target.write_text("original")
        self.manifest["additionalPatches"] = [{
            "target": str(target.relative_to(self.sdk)),
            "originalSHA256": self.manifest["originalSHA256"],
            "patchedSHA256": self.manifest["patchedSHA256"],
        }]
        return target

    def test_additional_target_requires_correct_hash_before_and_after_patch(self):
        target = self.add_rendering_patch()
        flutter_sdk.validate_sdk(self.sdk, self.manifest, patched=False)
        self.target.write_text("patched")
        with self.assertRaisesRegex(RuntimeError, "object.dart"):
            flutter_sdk.validate_sdk(self.sdk, self.manifest, patched=True)
        target.write_text("patched")
        flutter_sdk.validate_sdk(self.sdk, self.manifest, patched=True)
        target.write_text("tampered")
        with self.assertRaisesRegex(RuntimeError, "object.dart"):
            flutter_sdk.validate_sdk(self.sdk, self.manifest, patched=True)

    def test_additional_target_cannot_link_to_shared_sdk(self):
        target = self.add_rendering_patch()
        outside = self.root / "shared-object.dart"
        outside.write_text("original")
        target.unlink()
        target.symlink_to(outside)
        with self.assertRaises(ValueError):
            flutter_sdk.validate_sdk(self.sdk, self.manifest, patched=False)
        self.assertEqual(outside.read_text(), "original")

    def test_patch_configuration_rejects_duplicate_unknown_and_escaping_targets(self):
        patches = self.root / "patches"
        patches.mkdir()
        (patches / "first.patch").write_text("first")
        entry = {
            "target": flutter_sdk.TARGET,
            "patchFile": "first.patch",
            "patchSHA256": hashlib.sha256(b"first").hexdigest(),
        }
        manifest = {"schemaVersion": 1, **entry}
        for target in (flutter_sdk.TARGET, "bin/flutter", "../shared.dart"):
            with self.subTest(target=target), patch.object(flutter_sdk, "PATCHES", patches):
                manifest["additionalPatches"] = [{**entry, "target": target}]
                (patches / "manifest.json").write_text(json.dumps(manifest))
                with self.assertRaisesRegex(RuntimeError, "补丁目标"):
                    flutter_sdk.configuration()

    def test_additional_patch_bytes_and_external_symlink_are_checked(self):
        patches = self.root / "patches"
        patches.mkdir()
        original = json.loads((flutter_sdk.PATCHES / "manifest.json").read_text())
        for entry in flutter_sdk.patch_entries(original):
            (patches / entry["patchFile"]).write_bytes(
                (flutter_sdk.PATCHES / entry["patchFile"]).read_bytes()
            )
        (patches / "manifest.json").write_text(json.dumps(original))
        target = patches / original["additionalPatches"][0]["patchFile"]
        with patch.object(flutter_sdk, "PATCHES", patches):
            flutter_sdk.configuration()
            contents = target.read_bytes()
            target.write_bytes(contents + b"tampered")
            with self.assertRaisesRegex(RuntimeError, "补丁摘要"):
                flutter_sdk.configuration()
            outside = self.root / "external.patch"
            outside.write_bytes(contents)
            target.unlink()
            target.symlink_to(outside)
            with self.assertRaisesRegex(RuntimeError, "补丁摘要"):
                flutter_sdk.configuration()

    def test_running_with_old_sdk_package_config_is_rejected(self):
        config = self.root / ".dart_tool/package_config.json"
        config.parent.mkdir()
        packages = [{"name": "flutter", "rootUri": (self.root / "old-sdk/packages/flutter").as_uri()}]
        config.write_text(json.dumps({"packages": packages}))
        with patch.object(flutter_sdk, "ROOT", self.root):
            with self.assertRaisesRegex(RuntimeError, "pub get --enforce-lockfile"):
                flutter_sdk.validate_package_sdk(self.sdk)
            sdk = self.root / "独立 SDK"
            packages[0]["rootUri"] = (sdk / "packages/flutter").as_uri()
            config.write_text(json.dumps({"packages": packages}))
            flutter_sdk.validate_package_sdk(sdk)

    def test_remote_package_uri_cannot_pass_as_local_sdk_with_same_path(self):
        config = self.root / ".dart_tool/package_config.json"
        config.parent.mkdir()
        local = (self.sdk / "packages/flutter").as_uri()
        for uri in (local.replace("file://", "https://remote.example"),
                    local.replace("file://", "file://remote.example")):
            with self.subTest(uri=uri), patch.object(flutter_sdk, "ROOT", self.root):
                config.write_text(json.dumps({"packages": [{"name": "flutter", "rootUri": uri}]}))
                with self.assertRaisesRegex(RuntimeError, "pub get --enforce-lockfile"):
                    flutter_sdk.validate_package_sdk(self.sdk)

    def test_local_patch_identifier_cannot_escape_sdk_directory(self):
        patches = self.root / "patches"
        patches.mkdir()
        manifest = json.loads((flutter_sdk.PATCHES / "manifest.json").read_text())
        for entry in flutter_sdk.patch_entries(manifest):
            (patches / entry["patchFile"]).write_bytes(
                (flutter_sdk.PATCHES / entry["patchFile"]).read_bytes()
            )
        with patch.object(flutter_sdk, "PATCHES", patches):
            for identifier in ("../other-sdk", "/absolute", "", "x" * 65):
                with self.subTest(identifier=identifier):
                    manifest["additionalPatches"][0]["patchId"] = identifier
                    (patches / "manifest.json").write_text(json.dumps(manifest))
                    with self.assertRaisesRegex(RuntimeError, "补丁标识"):
                        flutter_sdk.configuration()


if __name__ == "__main__":
    unittest.main()
