"""连续阅读报告的纯契约验证，不把功能测量成功等同于帧预算通过。"""
import math
import json


def reading_gesture_coordinates(state):
    mode = state['mode']
    assert mode in ['paged', 'scroll'], 'Unsupported reading scene mode'
    x1, x2 = state['startX'], state['endX']
    y1 = state.get('startY', state.get('y'))
    y2 = state.get('endY', state.get('y'))
    assert all(type(v) in [int, float] and math.isfinite(v) for v in [x1, y1, x2, y2])
    if mode == 'scroll':
        assert x1 == x2 and y2 < y1, 'Scroll scene must move upward vertically'
    else:
        assert y1 == y2 and x1 != x2, 'Paged scene must move horizontally'
        assert (x2 > x1) is state['rightToLeft'], 'Paged gesture direction mismatch'
    return x1, y1, x2, y2


def _position(state):
    point = state['canonicalPosition']
    proof = state['positionProof']
    assert all(proof[name] is True for name in [
        'positionResolved', 'sourceGlyphHit', 'selectionRegistered', 'navigationReady'])
    length = proof['sourceChapterLength']
    assert isinstance(length, int) and length > 0
    assert point['chapterIndex'] >= 0 and point['chapterKey'] and point['revision']
    assert 0 <= point['start'] == point['end'] <= length
    if 'windowStart' in proof or 'windowEnd' in proof:
        assert 0 <= proof['windowStart'] <= min(point['start'], length - 1) < proof['windowEnd'] <= length
    locator = json.loads(state['locator'])
    assert locator['version'] == 1
    assert [locator[k] for k in ['index', 'key', 'revision', 'start', 'end']] == [
        point[k] for k in ['chapterIndex', 'chapterKey', 'revision', 'start', 'end']]
    visible = proof['visibleSourceRange']
    target = min(point['start'], length - 1)
    assert visible == {'chapterKey': point['chapterKey'], 'revision': point['revision'],
                       'start': target, 'end': target + 1}
    return point


def validate_window_traversal(report, ready):
    states = [ready['state']] + [turn['after'] for turn in report['gestures']]
    first = _position(states[0])
    identity = tuple(first[k] for k in ['chapterIndex', 'chapterKey', 'revision'])
    starts, ends = [], []
    for state in states:
        point = _position(state)
        assert tuple(point[k] for k in ['chapterIndex', 'chapterKey', 'revision']) == identity
        proof = state['positionProof']
        assert proof['sourceChapterLength'] == states[0]['positionProof']['sourceChapterLength']
        start, end = proof['windowStart'], proof['windowEnd']
        assert end - start <= 3 * 32768, 'Rendered band exceeds three stored-window budgets'
        starts.append(start)
        ends.append(end)
    assert max(starts) > starts[0], 'No prior source window retired'
    assert max(ends) > ends[0], 'No previously unloaded tail window materialized'
    return {'initialStart': starts[0], 'initialEnd': ends[0],
            'lastStart': starts[-1], 'lastEnd': ends[-1],
            'maxBandCharacters': max(e - s for s, e in zip(starts, ends))}


def validate_complex_scene(report, ready):
    states = [ready['state']] + [turn['after'] for turn in report['gestures']]
    for state in states:
        counts = state['visibleComplex']
        assert set(counts) == {'tables', 'decodedImages', 'visibleDecodedPixels',
                              'decodedImageInstances', 'decodedPixelInstances'}
        assert all(type(v) is int and v >= 0 for v in counts.values())
        assert counts['decodedImages'] <= counts['decodedImageInstances']
        assert counts['visibleDecodedPixels'] <= counts['decodedPixelInstances']
        assert (counts['decodedImages'] == 0) == (counts['visibleDecodedPixels'] == 0)
        assert (counts['decodedImageInstances'] == 0) == (counts['decodedPixelInstances'] == 0)
    assert all(states[0]['visibleComplex'][key] > 0 for key in ['tables', 'decodedImages']), 'Initial complex scene lacks visible decoded content'
    return {'statesWithTables': sum(s['visibleComplex']['tables'] > 0 for s in states),
            'statesWithDecodedImages': sum(s['visibleComplex']['decodedImages'] > 0 for s in states),
            'maxDecodedImageInstances': max(s['visibleComplex']['decodedImageInstances'] for s in states),
            'maxDecodedPixelInstances': max(s['visibleComplex']['decodedPixelInstances'] for s in states)}


def validate_reading_report(report, ready, opened):
    version = report.get('readingProtocolVersion', 1)
    assert version in [1, 2, 3, 4] and ready.get('readingProtocolVersion', 1) == version
    assert report['publicationId'] == ready['publicationId'] and ready['publicationId']
    for value in [ready, report]:
        assert value['pid'] == opened['pid']
        assert value['runDirectory'] == opened['runDirectory']
        assert value['sampleSha256'] == opened['sampleSha256']
        assert value['buildMode'] == 'release'
        assert value['instrumentationOnly'] is False
        assert value['longChapter'] is True
    assert report['measurementAccepted'] is True and report['failure'] is None
    assert report['sourceUnchanged'] is True and not report['frameworkErrors']
    expected_count = 90 if version == 4 else 30
    assert ready['expectedGestures'] == report['expectedGestures'] == expected_count
    if version == 4:
        assert report['publicationId'] == 'epub-open-images-paged'
        assert ready['state']['mode'] == 'paged'
        validate_complex_scene(report, ready)
    if version >= 3:
        budgets = {
            'nativeGestureMs': 350, 'settleMs': 450, 'positionProofMs': 4000,
            'initialStateMs': 4000, 'sceneDeadlineMs': expected_count * (350 + 450 + 4000) + 4000,
            'timingDrainMs': 2000,
        }
        assert report['timingBudgets'] == ready['timingBudgets'] == budgets
    assert report['completedGestures'] == len(report['gestures']) == expected_count
    assert report['readingStartUs'] < report['readingEndUs']
    assert report['durationUs'] == report['readingEndUs'] - report['readingStartUs']

    registrations = report['registrations']
    rates = {row['frameNumber']: row['refreshRateHz'] for row in registrations}
    assert len(rates) == len(registrations) >= 120
    assert all(isinstance(n, int) and n >= 0 for n in rates)
    assert all(math.isfinite(hz) and hz > 0 for hz in rates.values())
    frames = report['frames']
    assert len(set(f['frameNumber'] for f in frames)) == len(frames) == len(rates)
    assert set(f['frameNumber'] for f in frames) == set(rates)
    assert all(type(f[k]) is int and f[k] >= 0 for f in frames for k in ['buildUs', 'rasterUs'])
    if version >= 2:
        controls = report['controlFrameNumbers']
        assert report['controlFrameRequests'] == 1 and controls
        assert len(set(controls)) == len(controls)
        assert not set(controls) & set(rates)
        assert min(controls) > max(rates)
        assert all(f['frameNumber'] in controls for f in report['controlFrameTimings'])
        if 'receivedTimingCount' in report:
            other = report['otherFrameTimings']
            assert all(f['frameNumber'] < min(rates) or f['frameNumber'] > max(rates) for f in other)
            assert not {f['frameNumber'] for f in other} & (set(rates) | set(controls))
            assert report['receivedTimingCount'] == len(frames) + len(report['controlFrameTimings']) + len(other)

    previous = ready['state']
    _position(previous)
    for turn in report['gestures']:
        assert turn['before'] == previous
        after = turn['after']
        if version >= 3:
            assert previous['mode'] == after['mode'] == ready['state']['mode']
            reading_gesture_coordinates(previous)
            reading_gesture_coordinates(after)
        assert _position(after) != _position(previous), 'No canonical reading movement'
        assert after['frameNumber'] in rates
        assert after['frameNumber'] > previous['frameNumber']
        previous = after

    active = None
    active_moves = 0
    downs = ups = moves = 0
    previous_at = report['readingStartUs']
    for event in report['pointerEvents']:
        assert previous_at <= event['atUs'] <= report['readingEndUs']
        previous_at = event['atUs']
        if event['type'] == 'PointerDownEvent':
            assert active is None
            active = event['pointer']
            active_moves = 0
            downs += 1
            if version >= 3:
                expected = reading_gesture_coordinates(report['gestures'][downs - 1]['before'])
                assert abs(event['x'] - expected[0]) <= 1 and abs(event['y'] - expected[1]) <= 1
        elif event['type'] == 'PointerMoveEvent':
            assert active == event['pointer']
            moves += 1
            active_moves += 1
        elif event['type'] == 'PointerUpEvent':
            assert active == event['pointer']
            assert active_moves > 0
            if version >= 3:
                expected = reading_gesture_coordinates(report['gestures'][ups]['before'])
                assert abs(event['x'] - expected[2]) <= 1 and abs(event['y'] - expected[3]) <= 1
            active = None
            ups += 1
        else:
            raise AssertionError('Unexpected pointer event')
    assert active is None and downs == ups == expected_count and moves >= expected_count

    # 从原始帧独立重算分位数及预算，拒绝报告伪报通过或丢弃慢帧。
    groups = {}
    for frame in frames:
        groups.setdefault(rates[frame['frameNumber']], []).append(frame)
    metrics = report['metrics']
    assert metrics['frameCount'] == len(frames)
    declared = metrics['refreshRateGroups']
    assert len(declared) == len(groups)
    passed = True
    for summary, hz in zip(declared, sorted(groups)):
        rows = groups[hz]
        budget = 1000000 / hz
        assert summary['refreshRateHz'] == hz and summary['frameCount'] == len(rows)
        assert math.isclose(summary['frameBudgetUs'], budget, rel_tol=1e-12)
        index = math.ceil(len(rows) * .95) - 1
        for key, field in [('build', 'buildUs'), ('raster', 'rasterUs')]:
            values = sorted(row[field] for row in rows)
            over = sum(value > budget for value in values)
            assert summary[key + 'P95Us'] == values[index]
            assert summary[key + 'MaxUs'] == values[-1]
            assert summary[key + 'OverBudgetCount'] == over
            assert math.isclose(summary[key + 'OverBudgetFraction'], over / len(rows), abs_tol=1e-12)
            assert summary[key + 'P95Passed'] is (values[index] <= budget)
            passed = passed and values[index] <= budget
    assert metrics['allRefreshRateGroupsPassed'] is passed
    return passed
