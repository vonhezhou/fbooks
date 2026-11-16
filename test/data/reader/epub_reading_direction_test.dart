import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:epub_pro/epub_pro.dart';
import 'package:fbooks/data/reader/epub_reading_direction.dart';
import 'package:fbooks/domain/reading/flow_reading_direction.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/mathml_fixture.dart';

void main() {
  for (final (declaration, expected) in [
    (null, FlowReadingDirection.automatic),
    ('default', FlowReadingDirection.automatic),
    ('unknown', FlowReadingDirection.automatic),
    ('ltr', FlowReadingDirection.leftToRight),
    ('rtl', FlowReadingDirection.rightToLeft),
  ]) {
    test(
      'EPUB direction preserves $declaration declaration separately from parser boolean',
      () async {
        final archive = ZipDecoder().decodeBytes(epubMathMlFixture());
        final opf = archive.findFile('book.opf')!;
        var source = utf8.decode(opf.content);
        if (declaration != null) {
          source = source.replaceFirst(
            '<spine ',
            '<spine page-progression-direction="$declaration" ',
          );
        }
        final bytes = utf8.encode(source);
        archive.addFile(ArchiveFile('book.opf', bytes.length, bytes));
        final book = await EpubReader.openBook(ZipEncoder().encode(archive));
        addTearDown(book.epubArchive.clear);
        expect(epubReadingDirection(book), expected);
      },
    );
  }
}
