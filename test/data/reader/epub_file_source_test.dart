import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:fbooks/data/reader/epub_flow_converter.dart';
import 'package:fbooks/data/reader/flow_document_codec.dart';
import 'package:fbooks/data/reader/html_flow_book.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/epub_conversion_fixture.dart';
import '../../support/epub_nav_properties_fixture.dart';

void main() {
  late Directory directory;
  late File source;
  setUp(() async {
    directory = await Directory.systemTemp.createTemp('fbooks-file-input-');
    addTearDown(() => directory.delete(recursive: true));
    source = File('${directory.path}/input.epub');
  });

  for (final tokens in [false, true]) {
    test(
      'file input preserves full artifact and navigation recovery: $tokens',
      () async {
        final bytes = tokens
            ? epubNavPropertiesFixture()
            : epubConversionFixture();
        await source.writeAsBytes(bytes);
        final expected = await (await EpubFlowConverter().convert(bytes)).book
            .snapshot('book');
        late HtmlFlowBook escaped;
        final actual = await EpubFlowConverter().useFile(source, (
          conversion,
        ) async {
          escaped = conversion.book;
          return conversion.book.snapshot('book');
        });
        expect(
          FlowDocumentCodec().encode(actual.document),
          FlowDocumentCodec().encode(expected.document),
        );
        expect(actual.anchors, expected.anchors);
        expect(actual.chapterKeyPrefixes, expected.chapterKeyPrefixes);
        expect(
          actual.document.tableOfContents.map(
            (entry) => (entry.title, entry.chapterIndex, entry.anchor),
          ),
          expected.document.tableOfContents.map(
            (entry) => (entry.title, entry.chapterIndex, entry.anchor),
          ),
        );
        expect(await source.readAsBytes(), bytes);
        await expectLater(escaped.chapter(0), throwsStateError);
      },
    );
  }

  test(
    'file input keeps path, XML and archive budgets ahead of the consumer',
    () async {
      final deep = ZipDecoder().decodeBytes(epubConversionFixture());
      deep.addFile(
        ArchiveFile.string('deep.xml', '${'<n>' * 140}text${'</n>' * 140}'),
      );
      for (final bytes in [
        epubConversionFixture(extraName: '../outside'),
        Uint8List.fromList(ZipEncoder().encode(deep)),
      ]) {
        await source.writeAsBytes(bytes);
        await expectLater(
          EpubFlowConverter().useFile(source, (_) async {
            fail('Invalid input reached consumer');
          }),
          throwsFormatException,
        );
      }
      final handle = await source.open(mode: FileMode.write);
      await handle.truncate(EpubFlowConverter.maxArchiveBytes + 1);
      await handle.close();
      await expectLater(
        EpubFlowConverter().useFile(source, (_) async {
          fail('Oversized archive reached consumer');
        }),
        throwsFormatException,
      );
    },
  );

  test(
    'file consumer failure closes scope and the same file can be opened again',
    () async {
      final bytes = epubConversionFixture();
      await source.writeAsBytes(bytes);
      late HtmlFlowBook escaped;
      final failure = StateError('Consumer failed');
      await expectLater(
        EpubFlowConverter().useFile<void>(source, (conversion) async {
          escaped = conversion.book;
          await escaped.chapter(0);
          throw failure;
        }),
        throwsA(same(failure)),
      );
      await expectLater(escaped.chapter(1), throwsStateError);
      final chapter = await EpubFlowConverter().useFile(
        source,
        (conversion) => conversion.book.chapter(1),
      );
      expect(chapter.text, contains('Second target'));
      expect(await source.readAsBytes(), bytes);
    },
  );
}
