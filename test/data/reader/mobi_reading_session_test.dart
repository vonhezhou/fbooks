import 'dart:io';
import 'dart:typed_data';

import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/local_flow_reading_session.dart';
import 'package:fbooks/data/reader/mobi_flow_book.dart';
import 'package:fbooks/data/reader/mobi_publication_inspector.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/reading/flow_link.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/mobi_fixture.dart';

void main() {
  test(
    'KF8 retains every TOC target and backward chapter link before aid removal',
    () async {
      final book = await MobiFlowBook.open(
        'test/fixtures/mobi/kf8-navigation.azw3',
      );
      final document = book.document('kf8');
      expect(document.chapters, hasLength(14));
      expect(document.tableOfContents, hasLength(12));
      for (final entry in document.tableOfContents) {
        final target = await book.linkContent(
          FlowLinkTarget(
            chapterIndex: entry.chapterIndex,
            anchor: entry.anchor,
          ),
        );
        expect(target, isNotNull, reason: entry.title);
        final chapter = await book.chapter(entry.chapterIndex, textOnly: true);
        expect(
          FlowTextIndex(chapter).validate(target!.locator.textRange!),
          TextRangeStatus.resolved,
        );
      }
      for (final descriptor in document.chapters) {
        final chapter = await book.chapter(descriptor.index);
        final search = await book.chapter(descriptor.index, textOnly: true);
        expect(chapter.text, search.text);
        for (final block in chapter.blocks) {
          for (final run in block.inlines) {
            if (run.linkTarget case final target?) {
              expect(await book.linkContent(target), isNotNull);
            }
          }
        }
      }
    },
  );

  test(
    'MOBI worker keeps search, links, Unicode and rendered text consistent',
    () async {
      final directory = await Directory.systemTemp.createTemp('fbooks-mobi-');
      addTearDown(() => directory.delete(recursive: true));
      final file = await File('${directory.path}/sample.mobi')
          .writeAsBytes(mobiFixture());
      final inspection = await MobiPublicationInspector().inspect(
        format: PublicationFormat.mobi,
        location: file.uri,
      );
      expect(inspection?.metadata?.title, 'MOBI Fixture');
      final factory = LocalFlowReadingSessionFactory(
        registerFont: (_) async {},
      );
      final publication = Publication(
        id: 'mobi',
        title: 'MOBI',
        format: PublicationFormat.mobi,
        source: const LibrarySource(
          id: 'local',
          name: 'Local',
          kind: LibrarySourceKind.local,
        ),
        assets: [
          PublicationAsset(
            id: 'asset',
            publicationId: 'mobi',
            kind: PublicationAssetKind.localFile,
            location: file.uri,
          ),
        ],
      );
      final session = await factory.open(publication);
      addTearDown(session.close);
      expect(session.document.chapters, hasLength(1));
      expect(session.document.tableOfContents.single.anchor, 'filepos42');
      final chapter = await session.loadChapter(0);
      final search = await (session as FlowSearchReadingSession)
          .loadSearchChapter(0);
      expect(search.text, chapter.text);
      expect(search.blocks, isEmpty);
      expect(chapter.transitionalHtml, isNull);
      expect(chapter.text, contains('第二段 😀 stable text.'));
      expect(chapter.text, contains('a  b\n  c'));
      expect(
        chapter.blocks.any((b) => b.imageBytes?.isNotEmpty == true),
        isTrue,
      );
      final links = session as FlowLinkReadingSession;
      final target = await links.loadLinkContent(
        const FlowLinkTarget(chapterIndex: 0, anchor: 'filepos42'),
      );
      expect(target, isNotNull);
      final index = FlowTextIndex(chapter);
      final range = target!.locator.textRange!;
      expect(index.validate(range), TextRangeStatus.resolved);
      expect(index.text.substring(range.start), startsWith('第二段😀stabletext.'));
      expect(
        await links.loadLinkContent(
          const FlowLinkTarget(chapterIndex: 0, anchor: 'duplicate'),
        ),
        isNull,
      );
      expect(
        await links.loadLinkContent(
          const FlowLinkTarget(chapterIndex: 0, anchor: 'missing'),
        ),
        isNull,
      );
      expect(
        await links.loadLinkContent(const FlowLinkTarget(chapterIndex: 8)),
        isNull,
      );
      await session.close();
      expect(() => session.loadChapter(0), throwsStateError);
      final reopened = await factory.open(publication);
      addTearDown(reopened.close);
      final restored = FlowTextIndex(await reopened.loadChapter(0));
      expect(restored.validate(range), TextRangeStatus.resolved);
    },
  );

  test('inspector rejects DRM and truncated containers', () async {
    final directory = await Directory.systemTemp.createTemp(
      'fbooks-mobi-invalid-',
    );
    addTearDown(() => directory.delete(recursive: true));
    final missingTextRecords = mobiFixture();
    final header = ByteData.sublistView(missingTextRecords);
    header.setUint16(header.getUint32(78) + 8, 200);
    for (final bytes in [
      mobiFixture(encrypted: true),
      mobiFixture(fixedLayout: true),
      missingTextRecords,
      Uint8List(80),
      mobiFixture().sublist(0, 90),
    ]) {
      final file = await File('${directory.path}/invalid.mobi')
          .writeAsBytes(bytes);
      await expectLater(
        MobiPublicationInspector().inspect(
          format: PublicationFormat.mobi,
          location: file.uri,
        ),
        throwsA(anything),
      );
    }
  });

  test('adapter only resolves local package links', () {
    final book = MobiFlowBook(mobiFixture());
    expect(book.link('index.html', 'https://example.org/index.html'), isNull);
    expect(book.link('index.html', '//example.org/index.html'), isNull);
    expect(book.link('index.html', 'file:///index.html'), isNull);
    expect(book.link('index.html', '../index.html'), isNull);
  });
}
