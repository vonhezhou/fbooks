"""原生回执必须证明真实层级，不能仅凭旧 runner 的 OK 判定成功。"""

import base64
import unittest
import xml.etree.ElementTree as ET

from tool.android_system_open_native_ui import parse_live_hierarchy_output


WINDOW = '<hierarchy rotation="0"><node content-desc="尾声&#10;0:00:08" /></hierarchy>'


def reply(xml=WINDOW):
    payload = base64.b64encode(xml.encode("utf-8")).decode("ascii")
    return (
        "INSTRUMENTATION_STATUS: hierarchyBase64=" + payload
        + "\nINSTRUMENTATION_STATUS_CODE: 0\nOK (1 test)\n"
    )


class NativeHierarchyReplyTest(unittest.TestCase):
    def test_preserves_real_window_text_and_unicode(self):
        root = ET.fromstring(parse_live_hierarchy_output(reply()))
        self.assertEqual(root.find("node").get("content-desc"), "尾声\n0:00:08")

    def test_rejects_aborted_run_even_when_it_prints_ok(self):
        output = (
            "Test run aborted due to unexpected exception: "
            "Failed resolution of: Landroid/test/RepetitiveTest;\n"
            "OK (1 test)\nINSTRUMENTATION_STATUS_CODE: -1\n"
        )
        with self.assertRaisesRegex(RuntimeError, "runner failed"):
            parse_live_hierarchy_output(output)

    def test_rejects_failure_after_payload_was_emitted(self):
        with self.assertRaisesRegex(RuntimeError, "runner failed"):
            parse_live_hierarchy_output(reply() + "FAILURES!!!\n")

    def test_rejects_ok_without_a_fresh_payload(self):
        with self.assertRaisesRegex(RuntimeError, "fresh hierarchy"):
            parse_live_hierarchy_output("OK (1 test)\n")

    def test_rejects_corrupted_transport(self):
        with self.assertRaisesRegex(RuntimeError, "Invalid native hierarchy"):
            parse_live_hierarchy_output(
                "INSTRUMENTATION_STATUS: hierarchyBase64=not_base64!\nOK (1 test)\n"
            )

    def test_rejects_non_window_or_empty_payload(self):
        for xml in ("<other />", "<hierarchy rotation='0' />"):
            with self.subTest(xml=xml), self.assertRaisesRegex(RuntimeError, "window nodes"):
                parse_live_hierarchy_output(reply(xml))


class NativeClickGeometryTest(unittest.TestCase):
    def tree(self, top):
        return ET.fromstring(
            '<hierarchy><node content-desc="Target" enabled="true" '
            f'bounds="[0,{top}][1080,{top + 100}]" /></hierarchy>'
        )

    def test_waits_for_panel_geometry_before_one_touch(self):
        from unittest.mock import patch
        from tool import android_system_open_native_ui as ui
        with patch.object(ui, '_live_dump', True), \
                patch.object(ui, 'dump', side_effect=[self.tree(y) for y in [800, 1200, 1200, 1200]]), \
                patch.object(ui.time, 'sleep'), patch.object(ui, 'adb') as adb:
            ui.click('Target')
        adb.assert_called_once_with('shell', 'input', 'tap', '540', '1250')

    def test_waits_for_semantics_after_accessibility_connection(self):
        from unittest.mock import patch
        from tool import android_system_open_native_ui as ui
        trees = [ET.fromstring('<hierarchy><node /></hierarchy>')]
        trees.extend(self.tree(1200) for _ in range(3))
        with patch.object(ui, '_live_dump', True), \
                patch.object(ui, 'dump', side_effect=trees), \
                patch.object(ui.time, 'sleep'), patch.object(ui, 'adb') as adb:
            ui.click('Target')
        adb.assert_called_once_with('shell', 'input', 'tap', '540', '1250')

    def test_missing_target_does_not_send_input(self):
        from unittest.mock import patch
        from tool import android_system_open_native_ui as ui
        with patch.object(ui, '_live_dump', True), \
                patch.object(ui, 'dump', return_value=ET.fromstring('<hierarchy><node /></hierarchy>')), \
                patch.object(ui.time, 'monotonic', side_effect=[0, 3]), \
                patch.object(ui, 'adb') as adb:
            with self.assertRaisesRegex(RuntimeError, 'Missing native control'):
                ui.click('Target')
        adb.assert_not_called()

    def test_does_not_touch_when_panel_keeps_moving(self):
        from unittest.mock import patch
        from tool import android_system_open_native_ui as ui
        with patch.object(ui, '_live_dump', True), \
                patch.object(ui, 'dump', side_effect=[self.tree(800), self.tree(1200)]), \
                patch.object(ui.time, 'monotonic', side_effect=[0, 1, 3]), \
                patch.object(ui.time, 'sleep'), patch.object(ui, 'adb') as adb:
            with self.assertRaisesRegex(RuntimeError, 'still moving'):
                ui.click('Target')
        adb.assert_not_called()


class NativeInputPackageTest(unittest.TestCase):
    def run_input(self, activity):
        from unittest.mock import patch
        from tool import android_system_open_native_ui as ui
        with patch.object(ui, '_verified', True), \
                patch.object(ui, '_input_package', 'owned.app'), \
                patch.object(ui.subprocess, 'check_output', side_effect=[activity, '']) as command:
            try:
                ui.adb('shell', 'input', 'tap', '540', '1000')
            finally:
                self.commands = [call.args[0] for call in command.call_args_list]

    def test_allows_input_only_for_owned_foreground(self):
        self.run_input('topResumedActivity=ActivityRecord{abc u0 owned.app/.Main t1}')
        self.assertEqual(self.commands[-1][-5:], ['shell', 'input', 'tap', '540', '1000'])

    def test_refuses_other_app_before_sending_touch(self):
        with self.assertRaisesRegex(RuntimeError, 'other.app'):
            self.run_input('topResumedActivity=ActivityRecord{abc u0 other.app/.Main t1}')
        self.assertEqual(len(self.commands), 1)
        self.assertNotIn('input', self.commands[0])

    def test_refuses_input_when_foreground_is_unavailable(self):
        with self.assertRaisesRegex(RuntimeError, 'None'):
            self.run_input('Activities temporarily unavailable')
        self.assertEqual(len(self.commands), 1)
        self.assertNotIn('input', self.commands[0])


class NativeReaderFailureSnapshotTest(unittest.TestCase):
    def test_action_failure_retains_snapshot_and_original_error(self):
        self.run_reader(['--click', 'Target'], RuntimeError('missing target'), 'missing target')

    def test_background_reader_state_cannot_pass_foreground_check(self):
        self.run_reader(['--expect-reader', 'owned-book'], None, 'not in the foreground')

    def run_reader(self, arguments, action_error, expected_error):
        import contextlib
        import importlib
        import io
        import json
        from pathlib import Path
        import sys
        import tempfile
        from unittest.mock import patch
        from tool import android_system_open_native_ui as ui
        with patch.dict(sys.modules, {'android_system_open_native_ui': ui}):
            reader = importlib.import_module('tool.run_android_reader_native')
        state = {'pid': 1, 'readers': [{'id': 'owned-book'}]}
        with tempfile.TemporaryDirectory() as directory:
            output = Path(directory) / 'snapshot.json'
            with patch.object(sys, 'argv', ['reader', '--output', str(output), *arguments]), \
                    patch.object(ui, 'require_input_package'), \
                    patch.object(ui, 'click', side_effect=action_error), \
                    patch.object(ui, 'dump', return_value=ET.fromstring('<hierarchy><node /></hierarchy>')), \
                    patch.object(ui, 'adb', return_value=json.dumps(state)), \
                    patch.object(ui, 'foreground_package', return_value='other.app'), \
                    contextlib.redirect_stdout(io.StringIO()):
                with self.assertRaisesRegex(RuntimeError, expected_error):
                    reader.main()
            saved = json.loads(output.read_text())
            self.assertEqual(saved['foregroundPackage'], 'other.app')
            self.assertEqual(saved['state']['readers'], [{'id': 'owned-book'}])
            if action_error is not None:
                self.assertEqual(saved['actionError']['message'], 'missing target')
            else:
                self.assertIsNone(saved['actionError'])


if __name__ == "__main__":
    unittest.main()
