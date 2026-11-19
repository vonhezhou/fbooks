import 'package:fbooks/data/reader/epub_resource_path.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('package relative paths allow parent traversal within the root', () {
    expect(
      resolveEpubPath('OPS/styles/book.css', '../images/a.png'),
      'OPS/images/a.png',
    );
    expect(resolveEpubPath('OPS/styles/book.css', '../../a.png'), 'a.png');
    expect(resolveEpubPath('OPS/body.xhtml', '#part'), 'OPS/body.xhtml');
  });
  test('decoded paths cannot request absolute or outside package keys', () {
    for (final reference in [
      '../../escape.png',
      '%2e%2e/%2e%2e/escape.png',
      '/absolute.png',
      '%2fabsolute.png',
      'https://remote.test/a.png',
      '//remote.test/a.png',
    ]) {
      expect(
        resolveEpubPath('OPS/body.xhtml', reference),
        isNull,
        reason: reference,
      );
    }
  });
  test(
    'percent decoding stays single and literal filename characters remain',
    () {
      expect(resolveEpubPath('OPS/body.xhtml', 'a%2520b.png'), 'OPS/a%20b.png');
      expect(
        resolveEpubPath('OPS/body.xhtml', r'images/a%5cfile.png'),
        r'OPS/images/a\file.png',
      );
      expect(
        resolveEpubPath('OPS/body.xhtml', 'images/a%22quote.png'),
        'OPS/images/a"quote.png',
      );
    },
  );
}
