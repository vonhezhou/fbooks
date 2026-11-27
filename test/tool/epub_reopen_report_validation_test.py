"""重启、错轮、预热、定位或排版变化不能混为同进程重复开书。"""
import json
import unittest

from tool.epub_reopen_report_validation import validate_reopen_series
from epub_open_report_validation_test import valid_report


def series():
    rows = []
    for cycle in range(3):
        row = valid_report()
        row.update(pid=123, runDirectory='isolated', sampleSha256='source',
                   sameProcessRepeat=True, cycleNumber=cycle, buildMode='release',
                   libraryIdleRssBytes=100 + cycle, reportObservedRssBytes=120 + cycle,
                   cacheStateObserved='publishedArtifactPresent' if cycle else 'noPublishedArtifactWithSavedLocator',
                   savedLocator=json.dumps({'index': 1, 'version': 1, 'key': 'chapter',
                                            'revision': 'rev', 'start': 20, 'end': 20}),
                   renderSettingsByFrame={'1': {'mode': 'paged', 'fontSize': 18}},
                   expectedConversionFingerprint='fingerprint', openToReadableUs=2000 - 100 * cycle)
        rows.append(row)
    return rows


class ReopenReportContractTest(unittest.TestCase):
    def test_keeps_initial_open_separate_from_repeat_statistics(self):
        rows = series()
        rows[0]['openToReadableUs'] = 9000000
        result = validate_reopen_series(rows)
        self.assertEqual(result['repeatCount'], 2)
        self.assertEqual(result['reopenP95Us'], 1900)
        self.assertEqual(result['libraryRssLastMinusFirstBytes'], 2)

    def test_rejects_cross_cycle_contract_violations(self):
        for key, value in [
            ('pid', 999), ('runDirectory', 'other'), ('sampleSha256', 'other'),
            ('cycleNumber', 1), ('sameProcessRepeat', False), ('buildMode', 'profile'),
            ('readerWorkStarts', 2), ('cacheStateObserved', 'noPublishedArtifactWithSavedLocator'),
            ('expectedConversionFingerprint', 'other'), ('libraryIdleRssBytes', 0),
            ('renderSettingsByFrame', {'1': {'mode': 'scroll'}}),
            ('tap', {'readerWorkStartsSinceArm': 1}),
        ]:
            with self.subTest(condition=key):
                rows = series()
                rows[-1][key] = value
                with self.assertRaises(AssertionError):
                    validate_reopen_series(rows)
        rows = series()
        locator = json.loads(rows[-1]['savedLocator'])
        locator['start'] = 21
        rows[-1]['savedLocator'] = json.dumps(locator)
        with self.assertRaises(AssertionError):
            validate_reopen_series(rows)

    def test_allows_optional_resolved_chapter_hint_without_moving_position(self):
        rows = series()
        for row in rows[1:]:
            locator = json.loads(row['savedLocator'])
            locator['chapter'] = 'chapter'
            row['savedLocator'] = json.dumps(locator)
        validate_reopen_series(rows)


if __name__ == '__main__':
    unittest.main()
