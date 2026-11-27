"""跨平台报告不得把预热、回退或丢失真实输入的观测当作有效样本。"""
import copy
import unittest

from tool.epub_open_report_validation import validate_real_open_report, validate_sample_identity


def valid_report():
    return {
        'instrumentationOnly': False, 'eligibleForHardwareBaseline': False,
        'frameworkErrors': [], 'providerFailures': [],
        'events': [{'event': 'down', 'pointer': 1, 'kind': 'touch'},
                   {'event': 'up', 'pointer': 1, 'kind': 'touch'}],
        'measurementAccepted': True, 'sourceUnchanged': True,
        'compatibilityExposed': True, 'compatibilityReason': None,
        'stageLogs': [], 'readerWorkStarts': 1,
        'tap': {'readerWorkStartsSinceArm': 0},
    }


class OpenReportContractTest(unittest.TestCase):
    def test_requested_fixture_is_checked_independently_of_report_self_consistency(self):
        report = {'sampleSha256': 'ebad50880d61d5b5ffef694044ecc9256c0bcf439844ba9c5ba6cf33a42564f9'}
        validate_sample_identity(report, 'windows')
        with self.assertRaises(AssertionError):
            validate_sample_identity(report, 'local')

    def test_accepts_a_real_source_measurement(self):
        validate_real_open_report(valid_report())

    def test_rejects_invalid_measurement_conditions(self):
        controls = [
            ('instrumentationOnly', True),
            ('eligibleForHardwareBaseline', True),
            ('probeError', 'TimeoutException'),
            ('frameworkErrors', ['layout failed']),
            ('providerFailures', ['reader failed']),
            ('measurementAccepted', False),
            ('sourceUnchanged', False),
            ('compatibilityExposed', False),
            ('compatibilityReason', 'changedDocument'),
            ('readerWorkStarts', 2),
            ('tap', {'readerWorkStartsSinceArm': 1}),
            ('stageLogs', [{'message': 'EPUB font unavailable'}]),
            ('events', [{'event': 'down', 'pointer': 1, 'kind': 'touch'},
                        {'event': 'up', 'pointer': 2, 'kind': 'touch'}]),
            ('events', [{'event': 'down', 'pointer': 1, 'kind': 'mouse'},
                        {'event': 'up', 'pointer': 1, 'kind': 'mouse'}]),
        ]
        for key, value in controls:
            with self.subTest(condition=key, value=value):
                report = copy.deepcopy(valid_report())
                report[key] = value
                with self.assertRaises(AssertionError):
                    validate_real_open_report(report)


if __name__ == '__main__':
    unittest.main()
