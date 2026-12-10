import 'package:crypto/crypto.dart';
import 'package:fbooks/data/reader/reader_sha256.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../tool/reader_sha256_contract.dart';

void main() {
  test('small input retains the existing pure Dart hash', () {
    expect(readerSha256(nativeEligible: false), same(sha256));
  });
  test(
    'digest boundaries, independent sinks, stream errors and source protection',
    () async {
      expect(await verifyReaderSha256(), greaterThanOrEqualTo(17));
    },
  );
}
