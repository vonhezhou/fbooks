"""同进程循环的跨轮契约：不得把重启、旧报告或位置漂移计作重开。"""
import math
import json

if __package__:
    from .epub_open_report_validation import validate_real_open_report
else:
    from epub_open_report_validation import validate_real_open_report


def validate_reopen_series(reports):
    assert len(reports) >= 3, 'Need an initial open and repeated cycles'
    first = reports[0]
    identity = (first['pid'], first['runDirectory'], first['sampleSha256'])
    canonical = None
    settings = next(iter(first['renderSettingsByFrame'].values()))
    for cycle, report in enumerate(reports):
        validate_real_open_report(report)
        assert report['sameProcessRepeat'] and report['cycleNumber'] == cycle
        assert (report['pid'], report['runDirectory'], report['sampleSha256']) == identity
        assert report['buildMode'] == 'release' and report['readerWorkStarts'] == 1
        assert report['libraryIdleRssBytes'] > 0 and report['reportObservedRssBytes'] > 0
        assert report['expectedConversionFingerprint'] == first['expectedConversionFingerprint']
        assert all(value == settings for value in report['renderSettingsByFrame'].values())
        assert report['renderSettingsByFrame'], 'No rendered settings'
        if cycle:
            assert report['cacheStateObserved'] == 'publishedArtifactPresent'
        locator = json.loads(report['savedLocator'])
        position = tuple(locator.get(k) for k in ['index', 'version', 'key', 'revision', 'start', 'end'])
        if canonical is None:
            canonical = position
        assert position == canonical, 'Canonical saved position changed'
    repeated = reports[1:]
    values = sorted(r['openToReadableUs'] for r in repeated)
    return {
        'pid': first['pid'], 'repeatCount': len(repeated),
        'reopenP95Us': values[math.ceil(len(values) * .95) - 1],
        'reopenMinUs': values[0], 'reopenMaxUs': values[-1],
        'libraryIdleRssBytes': [r['libraryIdleRssBytes'] for r in reports],
        'reportObservedRssBytes': [r['reportObservedRssBytes'] for r in reports],
        'libraryRssLastMinusFirstBytes': reports[-1]['libraryIdleRssBytes'] - first['libraryIdleRssBytes'],
    }
