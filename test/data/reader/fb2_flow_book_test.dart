import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:charset/charset.dart';
import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/fb2_flow_book.dart';
import 'package:fbooks/data/reader/fb2_publication_inspector.dart';
import 'package:fbooks/data/reader/local_flow_reading_session.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/reading/flow_link.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fb2_fixture.dart';

void main() {
  test(
    'FB2 resolves encoded Unicode section and binary image identifiers',
    () async {
      final source = utf8
          .decode(fb2Fixture())
          .replaceAll('id="first"', 'id="章节"')
          .replaceAll(
            'l:href="#first"',
            'l:href="#${Uri.encodeComponent('章节')}"',
          )
          .replaceAll('id="pixel"', 'id="封面图"')
          .replaceAll(
            'l:href="#pixel"',
            'l:href="#${Uri.encodeComponent('封面图')}"',
          );
      final book = parseFb2ForFlow(Uint8List.fromList(utf8.encode(source)));
      expect(book.inspection.cover?.bytes, isNotEmpty);
      final first = await book.chapter(1);
      expect(
        first.blocks.any((block) => block.imageBytes?.isNotEmpty == true),
        true,
      );
      expect(book.document('fb2').tableOfContents.first.anchor, '章节');
      expect(
        await book.linkContent(
          const FlowLinkTarget(chapterIndex: 1, anchor: '章节'),
        ),
        isNotNull,
      );
      final second = await book.chapter(2);
      final back = second.blocks
          .expand((block) => block.inlines)
          .firstWhere((run) => run.text == 'Return')
          .linkTarget!;
      expect(back.anchor, '章节');
      expect(await book.linkContent(back), isNotNull);
    },
  );

  test(
    'FB2 metadata, sections, binary images, footnotes and stable coordinates',
    () async {
      final book = parseFb2ForFlow(fb2Fixture());
      expect(book.inspection.metadata?.title, 'FB2 Fixture 中文');
      expect(book.inspection.metadata?.authors, ['Ada Reader']);
      expect(book.inspection.metadata?.publishedAt, DateTime(2026, 11, 13));
      expect(book.inspection.cover?.bytes, isNotEmpty);
      final document = book.document('fb2');
      expect(document.chapters, hasLength(4));
      expect(document.tableOfContents.map((entry) => entry.title), [
        'First section',
        'Nested section',
        'Second section',
        'Note one',
      ]);
      for (final descriptor in document.chapters) {
        final chapter = await book.chapter(descriptor.index);
        expect(chapter.transitionalHtml, isNull);
        expect(
          (await book.chapter(descriptor.index, textOnly: true)).text,
          chapter.text,
        );
      }
      final first = await book.chapter(1);
      expect(first.blocks.first.kind, FlowBlockKind.heading);
      expect(first.text, contains('中文 😀 Привет bold italic Note'));
      expect(
        first.blocks.any((block) => block.imageBytes?.isNotEmpty == true),
        true,
      );
      final noteLink = first.blocks
          .expand((block) => block.inlines)
          .firstWhere((run) => run.linkTarget != null)
          .linkTarget!;
      expect(noteLink.isFootnote, true);
      final note = await book.linkContent(noteLink);
      expect(note?.footnote?.text, contains('Footnote text. Back'));
      expect(note?.footnote?.links.single.target.chapterIndex, 1);
      expect(
        await book.linkContent(
          const FlowLinkTarget(chapterIndex: 3, isFootnote: true),
        ),
        isNull,
      );
      final nested = await book.linkContent(
        const FlowLinkTarget(chapterIndex: 1, anchor: 'nested'),
      );
      final index = FlowTextIndex(first);
      expect(
        index.validate(nested!.locator.textRange!),
        TextRangeStatus.resolved,
      );
      expect(
        index.text.substring(nested.locator.textRange!.start),
        startsWith('Nestedsection'),
      );
      final second = await book.chapter(2);
      expect(
        second.blocks
            .expand((block) => block.inlines)
            .firstWhere((run) => run.text == 'Ambiguous')
            .linkTarget,
        isNull,
      );
      expect(
        await book.linkContent(
          const FlowLinkTarget(chapterIndex: 2, anchor: 'duplicate'),
        ),
        isNull,
      );
      expect(book.link('first.html', 'https://example.org'), isNull);
    },
  );

  test('FB2 id chapters keep their identity after reordering', () async {
    final source = utf8.decode(fb2Fixture());
    final start = source.indexOf('<section id="second">');
    final end =
        source.indexOf('</section></body>', start) + '</section>'.length;
    final section = source.substring(start, end);
    final reordered = source
        .replaceRange(start, end, '')
        .replaceFirst('<section id="first">', '$section<section id="first">');
    final before = await parseFb2ForFlow(fb2Fixture()).chapter(1);
    final book = parseFb2ForFlow(Uint8List.fromList(utf8.encode(reordered)));
    final descriptor = book
        .document('fb2')
        .chapters
        .firstWhere((c) => c.sourceKey == before.sourceKey);
    final after = await book.chapter(descriptor.index);
    expect(
      FlowTextIndex(after).validate(FlowTextIndex(before).range(5, 5)),
      TextRangeStatus.resolved,
    );
  });

  test(
    'FB2 ZIP is unambiguous and rejects malformed XML and encoding',
    () async {
      Uint8List zipped(int count) {
        final archive = Archive();
        for (var index = 0; index < count; index++) {
          archive.addFile(
            ArchiveFile('book-$index.fb2', fb2Fixture().length, fb2Fixture()),
          );
        }
        return Uint8List.fromList(ZipEncoder().encode(archive));
      }

      final book = parseFb2ForFlow(zipped(1));
      expect(book.document('zip').chapters, hasLength(4));
      expect(() => parseFb2ForFlow(zipped(2)), throwsFormatException);
      expect(
        () => parseFb2ForFlow(Uint8List.fromList(utf8.encode('<html/>'))),
        throwsFormatException,
      );
      expect(
        () => parseFb2ForFlow(
          Uint8List.fromList(utf8.encode('<FictionBook><body>')),
        ),
        throwsA(anything),
      );
      expect(
        () => parseFb2ForFlow(Uint8List.fromList([0xef, 0xbb, 0xbf, 0xff])),
        throwsFormatException,
      );
    },
  );

  test('FB2 honors declared Windows-1251 and Unicode byte order', () async {
    const body =
        '<FictionBook><body><section><p>Привет мир</p></section></body></FictionBook>';
    final cp = parseFb2ForFlow(
      Uint8List.fromList(
        windows1251.encode(
          '<?xml version="1.0" encoding="windows-1251"?>$body',
        ),
      ),
    );
    expect((await cp.chapter(0)).text, 'Привет мир');
    final unicode = '<?xml version="1.0" encoding="utf-16"?>$body';
    final bytes = Uint8List(2 + unicode.length * 2);
    bytes[0] = 0xfe;
    bytes[1] = 0xff;
    final view = ByteData.sublistView(bytes);
    for (final (index, unit) in unicode.codeUnits.indexed) {
      view.setUint16(2 + index * 2, unit);
    }
    expect((await parseFb2ForFlow(bytes).chapter(0)).text, 'Привет мир');
  });

  test('FB2 opens through the shared worker and closes pending work', () async {
    final directory = await Directory.systemTemp.createTemp('fbooks-fb2-');
    addTearDown(() => directory.delete(recursive: true));
    final file = await File('${directory.path}/book.fb2')
        .writeAsBytes(fb2Fixture());
    expect(
      (await Fb2PublicationInspector().inspect(
        format: PublicationFormat.fb2,
        location: file.uri,
      ))?.metadata?.title,
      'FB2 Fixture 中文',
    );
    final session =
        await LocalFlowReadingSessionFactory(registerFont: (_) async {}).open(
          Publication(
            id: 'fb2',
            title: 'FB2',
            format: PublicationFormat.fb2,
            source: const LibrarySource(
              id: 'local',
              name: 'Local',
              kind: LibrarySourceKind.local,
            ),
            assets: [
              PublicationAsset(
                id: 'asset',
                publicationId: 'fb2',
                kind: PublicationAssetKind.localFile,
                location: file.uri,
              ),
            ],
          ),
        );
    final chapter = await session.loadChapter(1);
    expect(chapter.sourceKey, startsWith('fb2:'));
    final pending = (session as FlowSearchReadingSession).loadSearchChapter(1);
    final closed = expectLater(pending, throwsStateError);
    await session.close();
    await closed;
    expect(() => session.loadChapter(1), throwsStateError);
  });
}
