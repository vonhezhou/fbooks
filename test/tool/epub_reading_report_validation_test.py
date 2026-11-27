"""原始帧、真实输入和规范位置必须共同支持连续阅读结论。"""
import copy
import json
import unittest

from tool.epub_reading_report_validation import validate_reading_report, reading_gesture_coordinates, validate_window_traversal, validate_complex_scene


def valid_reports(count=30):
    def state(number):
        point = {'chapterIndex': 59, 'chapterKey': 'epub:long.xhtml#',
                 'revision': '9999-a-b', 'start': number, 'end': number}
        return {'canonicalPosition': point, 'frameNumber': number * 4,
                'locator': json.dumps({'version': 1, 'index': 59, 'key': point['chapterKey'],
                                      'revision': point['revision'], 'start': number, 'end': number}),
                'positionProof': {'positionResolved': True, 'sourceGlyphHit': True,
                    'selectionRegistered': True, 'navigationReady': True, 'sourceChapterLength': 9999,
                    'visibleSourceRange': {k: point[k] for k in ['chapterKey', 'revision', 'start']} | {'end': number + 1}}}

    opened = {'pid': 77, 'runDirectory': 'reading', 'sampleSha256': 'a' * 64}
    common = opened | {'buildMode': 'release', 'instrumentationOnly': False, 'longChapter': True,
                       'readingProtocolVersion': 2, 'publicationId': 'epub-open-moby'}
    ready = common | {'expectedGestures': count, 'state': state(0)}
    turns = [{'before': state(i - 1), 'after': state(i)} for i in range(1, count + 1)]
    registrations = [{'frameNumber': i, 'refreshRateHz': 60 if i <= count * 2 else 120}
                     for i in range(1, count * 4 + 1)]
    frames = [{'frameNumber': i, 'buildUs': 10000 if i <= count * 2 else 5000,
               'rasterUs': 10000 if i <= count * 2 else 5000} for i in range(1, count * 4 + 1)]
    groups = [{'refreshRateHz': hz, 'frameBudgetUs': 1000000 / hz, 'frameCount': count * 2,
               'buildP95Us': value, 'rasterP95Us': value, 'buildMaxUs': value, 'rasterMaxUs': value,
               'buildOverBudgetCount': 0, 'rasterOverBudgetCount': 0,
               'buildOverBudgetFraction': 0, 'rasterOverBudgetFraction': 0,
               'buildP95Passed': True, 'rasterP95Passed': True}
              for hz, value in [(60, 10000), (120, 5000)]]
    events = [{'type': event, 'pointer': i + 1, 'atUs': 10 + i * 1000 + offset}
              for i in range(count) for event, offset in [
                  ('PointerDownEvent', 0), ('PointerMoveEvent', 30), ('PointerUpEvent', 100)]]
    report = common | {'measurementAccepted': True, 'failure': None, 'sourceUnchanged': True,
        'frameworkErrors': [], 'expectedGestures': count, 'completedGestures': count,
        'readingStartUs': 10, 'readingEndUs': count * 1000 + 1000, 'durationUs': count * 1000 + 990,
        'registrations': registrations, 'frames': frames, 'gestures': turns, 'pointerEvents': events,
        'controlFrameRequests': 1, 'controlFrameNumbers': [count * 4 + 1],
        'controlFrameTimings': [{'frameNumber': count * 4 + 1, 'buildUs': 999999, 'rasterUs': 999999}],
        'receivedTimingCount': count * 4 + 2,
        'otherFrameTimings': [{'frameNumber': 0, 'buildUs': 999999, 'rasterUs': 999999}],
        'metrics': {'frameCount': count * 4, 'refreshRateGroups': groups, 'allRefreshRateGroupsPassed': True}}
    return report, ready, opened


class ReadingReportValidationTest(unittest.TestCase):
    def test_v4_requires_ninety_pressure_inputs_and_original_per_step_limits(self):
        report, ready, opened = valid_reports(90)
        for value in [report, ready]:
            value['readingProtocolVersion'] = 4
            value['publicationId'] = 'epub-open-images-paged'
            value['timingBudgets'] = {
                'nativeGestureMs': 350, 'settleMs': 450, 'positionProofMs': 4000,
                'initialStateMs': 4000, 'sceneDeadlineMs': 436000, 'timingDrainMs': 2000}
        for state in [ready['state']] + [s for t in report['gestures'] for s in [t['before'], t['after']]]:
            state.update(mode='paged', rightToLeft=False, startX=85, endX=15, startY=50, endY=50)
            state['visibleComplex'] = {'tables': 1, 'decodedImages': 1,
                'visibleDecodedPixels': 2097152, 'decodedImageInstances': 10,
                'decodedPixelInstances': 20971520}
        for event in report['pointerEvents']:
            event.update(x=85 if event['type'] == 'PointerDownEvent' else 15, y=50)
        self.assertTrue(validate_reading_report(report, ready, opened))
        for change in ['legacy_protocol', 'wrong_publication', 'short_count', 'missing_input',
                       'long_step_budget', 'long_scene_budget', 'no_initial_image']:
            bad = copy.deepcopy(report)
            bad_ready = copy.deepcopy(ready)
            if change == 'legacy_protocol':
                bad['readingProtocolVersion'] = bad_ready['readingProtocolVersion'] = 3
            elif change == 'wrong_publication':
                bad['publicationId'] = bad_ready['publicationId'] = 'epub-open-moby'
            elif change == 'short_count':
                bad['expectedGestures'] = bad_ready['expectedGestures'] = 30
            elif change == 'missing_input':
                bad['pointerEvents'] = bad['pointerEvents'][:-3]
            elif change in ['long_step_budget', 'long_scene_budget']:
                field = 'positionProofMs' if change == 'long_step_budget' else 'sceneDeadlineMs'
                bad['timingBudgets'][field] += 1
                bad_ready['timingBudgets'][field] += 1
            elif change == 'no_initial_image':
                bad_ready['state']['visibleComplex'].update(decodedImages=0, visibleDecodedPixels=0)
            with self.subTest(change=change), self.assertRaises(AssertionError):
                validate_reading_report(bad, bad_ready, opened)

    def test_complex_scene_requires_visible_decoded_initial_content(self):
        report, ready, _ = valid_reports()
        for state in [ready['state']] + [t['after'] for t in report['gestures']]:
            state['visibleComplex'] = {'tables': 1, 'decodedImages': 1, 'visibleDecodedPixels': 64, 'decodedImageInstances': 1, 'decodedPixelInstances': 64}
        self.assertEqual(validate_complex_scene(report, ready)['statesWithDecodedImages'], 31)
        for changed in [{'tables': 0, 'decodedImages': 1}, {'tables': 1, 'decodedImages': 0},
                        {'tables': True, 'decodedImages': 1}, {'tables': 1, 'decodedImages': -1}, {'visibleDecodedPixels': 65},
                        {'decodedImageInstances': 0}, {'decodedPixelInstances': 0}]:
            bad_ready = copy.deepcopy(ready)
            bad_ready['state']['visibleComplex'].update(changed)
            with self.assertRaises(AssertionError):
                validate_complex_scene(report, bad_ready)

    def test_window_scene_requires_real_prefix_retirement_and_new_tail(self):
        report, ready, _ = valid_reports()
        for state in [ready['state']] + [s for t in report['gestures'] for s in [t['before'], t['after']]]:
            moved = state['canonicalPosition']['start'] >= 15
            state['positionProof'].update(windowStart=10 if moved else 0, windowEnd=40 if moved else 30)
        self.assertEqual(validate_window_traversal(report, ready)['lastStart'], 10)
        for mutation in ['no_retirement', 'no_new_tail', 'outside', 'unbounded']:
            bad = copy.deepcopy(report)
            bad_ready = copy.deepcopy(ready)
            states = [bad_ready['state']] + [t['after'] for t in bad['gestures']]
            for state in states:
                proof = state['positionProof']
                if mutation == 'no_retirement': proof['windowStart'] = 0
                if mutation == 'no_new_tail': proof['windowEnd'] = 40
                if mutation == 'outside': proof['windowStart'] = 50
                if mutation == 'unbounded':
                    proof['sourceChapterLength'] = 200000
                    proof['windowEnd'] = 200000
            with self.assertRaises(AssertionError):
                validate_window_traversal(bad, bad_ready)

    def test_v3_requires_native_endpoints_for_scroll_and_both_paged_directions(self):
        for mode, rtl in [('scroll', False), ('paged', False), ('paged', True)]:
            report, ready, opened = valid_reports()
            report['readingProtocolVersion'] = ready['readingProtocolVersion'] = 3
            budgets = {'nativeGestureMs': 350, 'settleMs': 450, 'positionProofMs': 4000,
                       'initialStateMs': 4000, 'sceneDeadlineMs': 148000, 'timingDrainMs': 2000}
            report['timingBudgets'] = budgets.copy()
            ready['timingBudgets'] = budgets.copy()
            state = {'mode': mode, 'rightToLeft': rtl,
                     'startX': 50 if mode == 'scroll' else (15 if rtl else 85),
                     'endX': 50 if mode == 'scroll' else (85 if rtl else 15),
                     'startY': 85 if mode == 'scroll' else 50,
                     'endY': 15 if mode == 'scroll' else 50}
            for value in [ready['state']] + [s for t in report['gestures'] for s in [t['before'], t['after']]]:
                value.update(state)
            x1, y1, x2, y2 = reading_gesture_coordinates(state)
            for event in report['pointerEvents']:
                end = event['type'] != 'PointerDownEvent'
                event.update(x=x2 if end else x1, y=y2 if end else y1)
            self.assertTrue(validate_reading_report(report, ready, opened))
            for axis in ['x', 'y']:
                for index in [0, 2]:
                    corrupted = copy.deepcopy(report)
                    corrupted['pointerEvents'][index][axis] += 2
                    with self.assertRaises(AssertionError):
                        validate_reading_report(corrupted, ready, opened)
            corrupted = copy.deepcopy(report)
            corrupted['gestures'][-1]['after']['mode'] = 'other'
            with self.assertRaises(AssertionError):
                validate_reading_report(corrupted, ready, opened)
            for field in budgets:
                corrupted = copy.deepcopy(report)
                corrupt_ready = copy.deepcopy(ready)
                corrupted['timingBudgets'][field] += 1
                corrupt_ready['timingBudgets'][field] += 1
                with self.assertRaises(AssertionError):
                    validate_reading_report(corrupted, corrupt_ready, opened)

    def test_driver_rejects_wrong_axes_direction_and_nonfinite_coordinates(self):
        paged = {'mode': 'paged', 'rightToLeft': False, 'startX': 85, 'endX': 15, 'y': 50}
        self.assertEqual(reading_gesture_coordinates(paged), (85, 50, 15, 50))
        for change in [dict(mode='other'), dict(rightToLeft=True), dict(endX=85),
                       dict(startY=60), dict(startX=float('nan')),
                       dict(startX=True), dict(mode='scroll')]:
            with self.assertRaises(AssertionError):
                reading_gesture_coordinates(paged | change)
        for state in [dict(mode='scroll', startX=50, endX=50, startY=15, endY=85),
                      dict(mode='scroll', startX=50, endX=51, startY=85, endY=15)]:
            with self.assertRaises(AssertionError):
                reading_gesture_coordinates(state)

    def test_raw_frames_prove_separate_budgets_and_source_positions(self):
        self.assertTrue(validate_reading_report(*valid_reports()))

    def test_valid_measurement_can_fail_performance_without_being_discarded(self):
        report, ready, opened = valid_reports()
        for frame in report['frames'][:60]:
            frame['buildUs'] = 20000
        group = report['metrics']['refreshRateGroups'][0]
        group.update(buildP95Us=20000, buildMaxUs=20000, buildOverBudgetCount=60,
                     buildOverBudgetFraction=1, buildP95Passed=False)
        report['metrics']['allRefreshRateGroupsPassed'] = False
        self.assertFalse(validate_reading_report(report, ready, opened))

    def test_rejects_stale_source_missing_frames_false_motion_and_forged_percentiles(self):
        controls = [
            lambda r: r.update(pid=78),
            lambda r: r.update(runDirectory='other'),
            lambda r: r.update(sampleSha256='b' * 64),
            lambda r: r.update(publicationId='other-book'),
            lambda r: r.update(readingProtocolVersion=999),
            lambda r: r.update(measurementAccepted=False),
            lambda r: r.update(sourceUnchanged=False),
            lambda r: r['frames'].pop(),
            lambda r: r['registrations'].pop(),
            lambda r: r['frames'][0].update(buildUs=-1),
            lambda r: r['frames'][1].update(frameNumber=1),
            lambda r: r['gestures'][0]['after']['positionProof'].update(sourceGlyphHit=False),
            lambda r: r['gestures'][0]['after'].update(locator='{}'),
            lambda r: r['gestures'][0].update(after=copy.deepcopy(r['gestures'][0]['before'])),
            lambda r: r['gestures'][0]['after'].update(frameNumber=99999),
            lambda r: r['pointerEvents'][2].update(pointer=99),
            lambda r: r['pointerEvents'].pop(1),
            lambda r: r['metrics']['refreshRateGroups'][0].update(buildP95Us=1),
            lambda r: r['metrics']['refreshRateGroups'][0].update(frameBudgetUs=999999),
            lambda r: r.update(controlFrameNumbers=[120]),
            lambda r: r.update(controlFrameNumbers=[]),
            lambda r: r['otherFrameTimings'][0].update(frameNumber=60),
        ]
        for number, change in enumerate(controls):
            with self.subTest(control=number):
                report, ready, opened = valid_reports()
                change(report)
                with self.assertRaises((AssertionError, KeyError, TypeError)):
                    validate_reading_report(report, ready, opened)


if __name__ == '__main__':
    unittest.main()
