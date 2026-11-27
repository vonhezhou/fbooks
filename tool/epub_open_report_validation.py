"""两端真文件开书采集共用的仪器契约，不自行判定硬件或性能达标。"""

SAMPLE_DIGESTS = {
    'images-paged': '0b3175b9a5790f4d51ba455f235745b4a13946b95f6d56fabf091c975ad04ddd',
    'images': '7b98dff356241bf307e46fdaf3f5167accba5ed015fe560dcfdd57b464a3b540',
    'complex': '5bbec4dde4851d4a3993c0b54e275e917bd16ca825cfed5486304a62c3a52334',
    'moby': '81bc079841a38e91a02a7776d04786a2fc311cfd300064e9fc533ce7c54cf7b4',
    'children': '191d14d07bcaefde647e494256f73d789f265c8edc46c404320641b23c86b76a',
    'local': 'a31973b35b706fc1cbcf752e2d5e4f4afb46f385b313628d33be8f584cc4b8f0',
    'windows': 'ebad50880d61d5b5ffef694044ecc9256c0bcf439844ba9c5ba6cf33a42564f9',
}


def validate_sample_identity(report, sample):
    assert report['sampleSha256'] == SAMPLE_DIGESTS[sample], 'Requested sample differs from installed fixture'


def validate_real_open_report(report):
    assert report['instrumentationOnly'] is False
    assert report['eligibleForHardwareBaseline'] is False
    assert not report.get('probeError'), report.get('probeError')
    assert not report['frameworkErrors'], report['frameworkErrors']
    assert not report.get('providerFailures'), report.get('providerFailures')
    events = report['events']
    assert len(events) == 2
    assert [event['event'] for event in events] == ['down', 'up']
    assert events[0]['pointer'] == events[1]['pointer']
    assert all(event['kind'] == 'touch' for event in events)
    assert report['measurementAccepted'] and report['sourceUnchanged']
    assert report['compatibilityExposed'] and report['compatibilityReason'] is None
    assert not any('font unavailable' in item['message'].lower()
                   for item in report.get('stageLogs', []))
    assert report['readerWorkStarts'] == 1
    assert report['tap']['readerWorkStartsSinceArm'] == 0
