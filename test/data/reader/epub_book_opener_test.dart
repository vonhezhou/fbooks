import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:fbooks/application/reader/flow_reading_migration.dart';
import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/data/reader/converting_flow_reading_session.dart';
import 'package:fbooks/data/reader/epub_book_opener.dart';
import 'package:fbooks/data/reader/epub_flow_converter.dart';
import 'package:fbooks/data/reader/epub_publication_inspector.dart';
import 'package:fbooks/data/reader/local_epub_flow_conversion.dart';
import 'package:fbooks/data/reader/local_flow_conversion_artifacts.dart';
import 'package:fbooks/data/reader/local_flow_reading_session.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/epub_nav_properties_fixture.dart';
import '../../support/epub_obfuscated_font_fixture.dart';
import '../../support/minimal_font_fixture.dart';

void main() {
  for (final properties in [
    'nav scripted',
    'scripted nav',
    ' nav\t scripted ',
  ]) {
    test(
      'valid navigation tokens preserve original metadata and package bytes: $properties',
      () async {
        final bytes = epubNavPropertiesFixture(properties: properties);
        final original = Uint8List.fromList(bytes);
        final opf = ZipDecoder()
            .decodeBytes(bytes)
            .findFile('OPS/book.opf')!
            .content;
        final book = await openEpubBook(bytes);
        addTearDown(book.epubArchive.clear);
        final archive = ZipDecoder().decodeBytes(bytes);
        final originalEntry = archive.findFile('OPS/book.opf');
        final fromArchive = await openEpubArchive(archive);
        addTearDown(archive.clear);
        expect(identical(fromArchive.epubArchive, archive), isTrue);
        expect(
          identical(archive.findFile('OPS/book.opf'), originalEntry),
          isTrue,
        );
        expect(
          fromArchive.schema!.package!.manifest!.items
              .singleWhere((item) => item.id == 'nav')
              .properties,
          properties,
        );
        expect(archive.findFile('OPS/book.opf')!.content, opf);
        expect(
          book.schema!.package!.manifest!.items
              .singleWhere((item) => item.id == 'nav')
              .properties,
          properties,
        );
        expect(book.epubArchive.findFile('OPS/book.opf')!.content, opf);
        expect(book.getChapters(), isNotEmpty);
        final converted = await EpubFlowConverter().convert(bytes);
        expect(
          converted.book
              .document('book')
              .tableOfContents
              .map((entry) => entry.title),
          ['First', 'Second'],
        );
        expect(bytes, original);
      },
    );
  }
  test(
    'import inspection and formal reading share navigation token handling',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'fbooks-nav-properties-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final file = File('${directory.path}/source.epub');
      final bytes = epubNavPropertiesFixture();
      await file.writeAsBytes(bytes);
      final inspected = await EpubPublicationInspector().inspect(
        format: PublicationFormat.epub,
        location: file.uri,
      );
      expect(inspected!.metadata!.title, 'Conversion');
      final publication = Publication(
        id: 'book',
        title: 'Book',
        format: PublicationFormat.epub,
        source: const LibrarySource(
          id: 'local',
          kind: LibrarySourceKind.local,
          name: 'Local',
        ),
        assets: [
          PublicationAsset(
            id: 'asset',
            publicationId: 'book',
            kind: PublicationAssetKind.localFile,
            location: file.uri,
          ),
        ],
      );
      final session = await ConvertingFlowReadingSessionFactory(
        legacy: LocalFlowReadingSessionFactory(),
        converter: () async => LocalEpubFlowConversion(
          LocalFlowConversionArtifacts(Directory('${directory.path}/cache')),
        ),
        loadRecords: (_) async => const FlowReadingCompatibilityRecords(),
      ).open(publication);
      addTearDown(session.close);
      expect(
        (session as FlowCompatibilityReadingSession).compatibilityReason,
        isNull,
      );
      expect((await session.loadChapter(0)).hasTransitionalHtml, isFalse);
      expect(await file.readAsBytes(), bytes);
    },
  );
  test(
    'navigation parser view does not change an obfuscated font identifier',
    () async {
      final font = Uint8List(1500)..setAll(0, containerFont());
      final bytes = epubNavPropertiesFixture(
        base: obfuscatedFontFixture(font: font),
      );
      final conversion = await EpubFlowConverter().convert(bytes);
      expect(
        (await conversion.book.chapter(0)).embeddedFonts.single.faces.single,
        font,
      );
    },
  );
  test(
    'unknown and ambiguous navigation declarations are not guessed',
    () async {
      await expectLater(
        openEpubBook(epubNavPropertiesFixture(properties: 'navx scripted')),
        throwsException,
      );
      final archive = ZipDecoder().decodeBytes(epubNavPropertiesFixture());
      archive.addFile(
        ArchiveFile.string(
          'OPS/book.opf',
          utf8
              .decode(archive.findFile('OPS/book.opf')!.content)
              .replaceFirst(
                '</manifest>',
                '<item id="other-nav" href="nav.xhtml" media-type="application/xhtml+xml" properties="nav remote-resources"/></manifest>',
              ),
        ),
      );
      await expectLater(
        openEpubBook(Uint8List.fromList(ZipEncoder().encode(archive))),
        throwsFormatException,
      );
    },
  );
}
