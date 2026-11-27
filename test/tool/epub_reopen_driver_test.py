"""只桩进程／HTTP外部边界，执行真实循环及跨轮校验规则。"""
import contextlib
import copy
import io
import itertools
import json
import pathlib
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[2] / 'tool'))
import run_epub_reopen_performance as driver
from epub_reopen_report_validation_test import series


class ReopenDriverTest(unittest.TestCase):
    def run_ios(self, output, *, missing_close=False, reject_preparation=False,
                stale_once=False, wrong_cycle=False, reject_measurement=False):
        rows = series()
        hardware = {'thermalState': 0, 'lowPowerMode': False, 'appSha256': {'Runner': 'binary'}}
        for row in rows:
            row.update(expectedRepeatCount=2, iosHardwareBefore=hardware)
        requests = []
        commands = []
        toolbar = {'visible': False}
        stale_sent = False

        def process(command, **kwargs):
            commands.append(command)
            if command[:2] == ['python3', 'tool/run_epub_open_ios_performance.py']:
                initial = output / 'initial'
                initial.mkdir()
                (initial / 'report.json').write_text(json.dumps(rows[0]))
                (initial / 'environment.json').write_text(json.dumps({'appSha256': hardware['appSha256']}))
            return subprocess.CompletedProcess(command, 0, stdout='', stderr='')

        def http(request, **kwargs):
            nonlocal stale_sent
            address = request if isinstance(request, str) else request.full_url
            method = 'GET' if isinstance(request, str) else request.get_method()
            body = None if isinstance(request, str) or request.data is None else json.loads(request.data)
            requests.append((address, method, body))
            if address.endswith('/session') and method == 'POST':
                payload = {'value': {}, 'sessionId': 'session'}
            elif address.endswith('/wda/activeAppInfo'):
                payload = {'value': {'bundleId': driver.BUNDLE, 'pid': 123}}
            elif address.endswith('/elements'):
                payload = {'value': [{'ELEMENT': 'close'}] if toolbar['visible'] and not missing_close else []}
            elif address.endswith('/window/size'):
                payload = {'value': {'width': 390, 'height': 844}}
            elif address.endswith(('/displayed', '/enabled')):
                payload = {'value': True}
            elif address.endswith('/rect'):
                payload = {'value': {'x': 10, 'y': 20, 'width': 40, 'height': 40}}
            elif address.endswith('/actions') or method == 'DELETE':
                if body is not None:
                    point = body['actions'][0]['actions'][0]
                    toolbar['visible'] = (point['x'], point['y']) == (195, 422)
                payload = {'value': None}
            elif '/repeat-' in address:
                name = address.rsplit('/', 1)[1]
                cycle = int(name.split('-')[1])
                if name.endswith('ready.json'):
                    if reject_preparation:
                        raise OSError('ready not written')
                    payload = {'pid': 123, 'cycleNumber': cycle,
                               'x': 100, 'y': 200, 'devicePixelRatio': 3}
                elif name.endswith('report.json'):
                    payload = copy.deepcopy(rows[cycle])
                    if stale_once and not stale_sent:
                        payload['pid'] = 99
                        stale_sent = True
                    if wrong_cycle:
                        payload['cycleNumber'] = cycle + 1
                    if reject_preparation:
                        payload.update(measurementAccepted=False, probeError='changed saved position')
                    if reject_measurement:
                        payload.update(measurementAccepted=False, probeError='readable frame timeout')
                else:
                    payload = {'pid': 123, 'cycleNumber': cycle, 'iosHardwareAfter': hardware}
            else:
                raise AssertionError('Unexpected external request: ' + address)
            return io.BytesIO(json.dumps(payload).encode())

        argv = ['run', '--platform', 'ios', '--app', '/tmp/isolated.app',
                '--device', 'device', '--cycles', '2', '--output', str(output)]
        clock = patch.object(driver.time, 'monotonic', side_effect=itertools.count(step=10)) if missing_close else contextlib.nullcontext()
        with clock, patch.object(sys, 'argv', argv), patch.object(driver.subprocess, 'run', side_effect=process), \
             patch.object(driver.urllib.request, 'urlopen', side_effect=http), contextlib.redirect_stdout(io.StringIO()):
            driver.main()
        return commands, requests

    def test_ios_uses_native_close_and_unscaled_cover_coordinates(self):
        with tempfile.TemporaryDirectory() as temp:
            output = pathlib.Path(temp) / 'run'
            commands, requests = self.run_ios(output)
            gestures = [body for address, method, body in requests if address.endswith('/actions')]
            self.assertEqual(len(gestures), 6)
            points = [g['actions'][0]['actions'][0] for g in gestures]
            self.assertEqual([(p['x'], p['y']) for p in points], [(195, 422), (30, 40), (100, 200)] * 2)
            self.assertEqual(json.loads((output / 'summary.json').read_text())['repeatCount'], 2)
            self.assertTrue(any(c[:5] == ['xcrun', 'devicectl', 'device', 'process', 'terminate'] for c in commands))
            self.assertTrue(any(method == 'DELETE' for _, method, _ in requests))

    def test_missing_native_close_stops_without_tapping_or_restarting(self):
        with tempfile.TemporaryDirectory() as temp:
            output = pathlib.Path(temp) / 'run'
            with self.assertRaisesRegex(AssertionError, 'one native reader close'):
                self.run_ios(output, missing_close=True)
            self.assertTrue((output / 'initial/report.json').exists())
            self.assertFalse((output / 'summary.json').exists())
            self.assertEqual(json.loads((output / 'environment.json').read_text())['cleanupErrors'], [])

    def test_preparation_rejection_is_saved_without_waiting_for_ready(self):
        with tempfile.TemporaryDirectory() as temp:
            output = pathlib.Path(temp) / 'run'
            with self.assertRaisesRegex(AssertionError, 'preparation rejected'):
                self.run_ios(output, reject_preparation=True)
            rejected = json.loads((output / '01/report.json').read_text())
            self.assertFalse(rejected['measurementAccepted'])
            self.assertIn('changed saved position', rejected['probeError'])
            self.assertFalse((output / 'summary.json').exists())

    def test_old_pid_report_is_observed_but_not_counted_or_replayed(self):
        with tempfile.TemporaryDirectory() as temp:
            output = pathlib.Path(temp) / 'run'
            _, requests = self.run_ios(output, stale_once=True)
            self.assertEqual(len([r for r in requests if r[0].endswith('/actions')]), 6)
            environment = json.loads((output / 'environment.json').read_text())
            self.assertEqual(environment['staleReportObservations'], [
                {'name': 'report.json', 'pid': 99, 'cycleNumber': 1}])
            self.assertEqual(json.loads((output / '01/report.json').read_text())['pid'], 123)

    def test_first_rejected_measurement_stops_before_next_return(self):
        with tempfile.TemporaryDirectory() as temp:
            output = pathlib.Path(temp) / 'run'
            with self.assertRaises(AssertionError):
                self.run_ios(output, reject_measurement=True)
            report = json.loads((output / '01/report.json').read_text())
            self.assertEqual(report['probeError'], 'readable frame timeout')
            self.assertEqual(len(json.loads((output / 'actions.json').read_text())), 1)
            self.assertFalse((output / '02').exists())
            self.assertFalse((output / 'summary.json').exists())

    def test_current_pid_wrong_cycle_is_rejected_with_identity_diagnostic(self):
        with tempfile.TemporaryDirectory() as temp:
            output = pathlib.Path(temp) / 'run'
            with self.assertRaisesRegex(AssertionError, 'wrong cycle'):
                self.run_ios(output, wrong_cycle=True)
            identity = json.loads((output / '01/unexpected-report-identity.json').read_text())
            self.assertEqual((identity['expectedCycle'], identity['actualCycle']), (1, 2))
            self.assertFalse((output / 'summary.json').exists())


if __name__ == '__main__':
    unittest.main()
