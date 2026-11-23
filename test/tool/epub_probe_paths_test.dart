import 'package:flutter_test/flutter_test.dart';

import '../../tool/epub_probe_paths.dart';

void main() {
  test('iOS UUID container requires a native acceptance bundle identity', () {
    const support =
        '/var/mobile/Containers/Data/Application/UUID/Library/Application Support';
    expect(() => isolatedEpubProbePath(support, 'probe'), throwsStateError);
    expect(
      isolatedEpubProbePath(
        support,
        'probe',
        bundleIdentifier:
            'com.github.vonhezhou.fbooks.flowConversionAcceptance',
      ),
      '$support/probe',
    );
    for (final bundle in ['com.github.vonhezhou.fbooks', 'unknown']) {
      expect(
        () => isolatedEpubProbePath(support, 'probe', bundleIdentifier: bundle),
        throwsStateError,
      );
    }
    expect(
      () => isolatedEpubProbePath(
        support,
        '../outside',
        bundleIdentifier:
            'com.github.vonhezhou.fbooks.flowConversionAcceptance',
      ),
      throwsArgumentError,
    );
  });
  test('native probes reject the product application before using playback preferences', () {
    for (final support in [
      '/Users/test/Library/Application Support/com.github.vonhezhou.fbooks',
      '/data/user/0/com.github.vonhezhou.fbooks/files',
    ]) {
      expect(() => isolatedEpubProbePath(support, 'probe'), throwsStateError);
    }
  });
  test('dedicated desktop and Android acceptance applications retain their owned root', () {
    for (final support in [
      '/Users/test/Library/Application Support/com.github.vonhezhou.fbooks.flowConversionAcceptance',
      '/data/user/0/com.github.vonhezhou.fbooks.flow_conversion_acceptance/files',
    ]) {
      expect(isolatedEpubProbePath(support, 'probe'), '$support/probe');
    }
  });
  test('probe name cannot escape the isolated root', () {
    const support =
        '/data/user/0/com.github.vonhezhou.fbooks.flow_conversion_acceptance/files';
    for (final name in ['..', '../outside', '/outside']) {
      expect(() => isolatedEpubProbePath(support, name), throwsArgumentError);
    }
  });
}
