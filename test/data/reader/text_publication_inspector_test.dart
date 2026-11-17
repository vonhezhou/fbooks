import 'dart:io';

import 'package:fbooks/data/reader/text_publication_inspector.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('leaves text covers to the shared fallback', () async {
    final directory = await Directory.systemTemp.createTemp('fbooks-text-');
    addTearDown(() => directory.delete(recursive: true));
    final file = File('${directory.path}/notes.txt');
    await file.writeAsString('Plain text');
    final inspector = TextPublicationInspector();

    final first = await inspector.inspect(
      format: PublicationFormat.text,
      location: file.uri,
    );
    expect(first, isNotNull);
    expect(first?.cover, isNull);
  });

  test('ignores unsupported formats and missing or remote files', () async {
    final inspector = TextPublicationInspector();
    for (final input in [
      (PublicationFormat.epub, Uri.file('/missing/book.epub')),
      (PublicationFormat.text, Uri.file('/missing/book.txt')),
      (PublicationFormat.text, Uri.parse('https://example.test/book.txt')),
    ]) {
      expect(
        await inspector.inspect(format: input.$1, location: input.$2),
        isNull,
      );
    }
  });
}
