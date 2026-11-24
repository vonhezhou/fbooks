import 'dart:io';
import 'dart:convert';

import 'package:archive/archive.dart';

import 'package:crypto/crypto.dart';
import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/epub_source_snapshots.dart';
import 'package:fbooks/data/reader/flow_conversion_cache_guard.dart';
import 'package:fbooks/data/reader/local_flow_reading_session.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/reading/flow_link.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/epub_conversion_fixture.dart';
import '../../support/media_overlay_fixture.dart';

void main() {
  late Directory directory;
  late Directory inputs;
  late File source;
  late LocalFlowReadingSessionFactory factory;
  Publication publication() => Publication(
    id: 'book',
    title: 'Book',
    format: PublicationFormat.epub,
    source: const LibrarySource(
      id: 'local',
      name: 'Local',
      kind: LibrarySourceKind.local,
    ),
    assets: [
      PublicationAsset(
        id: 'asset',
        publicationId: 'book',
        kind: PublicationAssetKind.localFile,
        location: source.uri,
      ),
    ],
  );
  Future<List<File>> copies() async => !await inputs.exists()
      ? []
      : await inputs
            .list(recursive: true, followLinks: false)
            .where((e) => e is File && e.path.endsWith('/source.epub'))
            .cast<File>()
            .toList();
  setUp(() async {
    directory = await Directory.systemTemp.createTemp('fbooks-legacy-input-');
    addTearDown(() => directory.delete(recursive: true));
    inputs = Directory('${directory.path}/inputs');
    source = File('${directory.path}/book.epub');
    factory = LocalFlowReadingSessionFactory(
      sourceSnapshots: EpubSourceSnapshots(inputs),
      registerFont: (_) async {},
    );
  });

  test('unread body and overlay stay on fixed input after original replacement; revision still checks original', () async {
    final bytes = mediaOverlayFixture();
    await source.writeAsBytes(bytes);
    final reader = await factory.open(publication());
    addTearDown(reader.close);
    final overlay = reader as FlowMediaOverlayReadingSession;
    expect(await overlay.isMediaOverlayCurrent(), isTrue);
    final input = (await copies()).single;
    expect(
      sha256.convert(await input.readAsBytes()).toString(),
      sha256.convert(bytes).toString(),
    );
    await source.writeAsString('Changed original after worker opened');
    expect(await overlay.isMediaOverlayCurrent(), isFalse);
    final chapter = await reader.loadChapter(0);
    expect(chapter.text, contains('First narrated passage'));
    expect(
      (await (reader as FlowSearchReadingSession).loadSearchChapter(0)).text,
      chapter.text,
    );
    final plan = (await overlay.loadMediaOverlay())!;
    expect(plan.revision, sha256.convert(bytes).toString());
    expect(
      FlowTextIndex(chapter).validate(plan.cues.first.locator.textRange!),
      TextRangeStatus.resolved,
    );
    final audio = await overlay.prepareOverlayAudio(
      plan.cues.first.audioResource,
      Directory('${directory.path}/audio').uri,
    );
    expect(await File.fromUri(audio).readAsBytes(), [1, 2, 3, 4]);
    expect(
      await FlowConversionCacheGuard(inputs)
          .maintain(() async => fail('Live snapshot reclaimed')),
      isFalse,
    );
    final first = reader.close();
    final second = reader.close();
    expect(identical(first, second), isTrue);
    await Future.wait([first, second]);
    expect(await input.exists(), isFalse);
    expect(await copies(), isEmpty);
    expect(await source.readAsString(), 'Changed original after worker opened');
  });

  test(
    'queued requests drain before close and a second reader retains protection',
    () async {
      await source.writeAsBytes(epubConversionFixture());
      final first = await factory.open(publication());
      final second = await factory.open(publication());
      addTearDown(first.close);
      addTearDown(second.close);
      expect(await copies(), hasLength(2));
      final text = (first as FlowSearchReadingSession).loadSearchChapter(0);
      final link = (first as FlowLinkReadingSession).loadLinkContent(
        const FlowLinkTarget(chapterIndex: 1, anchor: 'target'),
      );
      final anchors = (first as FlowAnchorReadingSession).loadUniqueAnchors(0);
      final closing = first.close();
      expect((await text).text, contains('First'));
      expect(await link, isNotNull);
      expect(await anchors, contains('first'));
      await closing;
      expect(await copies(), hasLength(1));
      expect(
        await FlowConversionCacheGuard(inputs)
            .maintain(() async => fail('Second reader reclaimed')),
        isFalse,
      );
      await source.delete();
      expect((await second.loadChapter(1)).text, contains('Second target'));
      await second.close();
      expect(await copies(), isEmpty);
      expect(
        await FlowConversionCacheGuard(inputs).maintain(() async {}),
        isTrue,
      );
      expect(() => second.loadChapter(0), throwsStateError);
    },
  );

  Future<void> writeFourChapters({bool corruptLast = false}) async {
    final archive = ZipDecoder().decodeBytes(epubConversionFixture());
    final opf = utf8
        .decode(archive.findFile('OPS/book.opf')!.content)
        .replaceFirst(
          '</manifest>',
          '<item id="c" href="text/c.xhtml" media-type="application/xhtml+xml"/>'
              '<item id="d" href="text/d.xhtml" media-type="application/xhtml+xml"/>'
              '</manifest>',
        )
        .replaceFirst(
          '</spine>',
          '<itemref idref="c"/><itemref idref="d"/></spine>',
        );
    archive.addFile(ArchiveFile.string('OPS/book.opf', opf));
    archive.addFile(
      ArchiveFile.string(
        'OPS/text/c.xhtml',
        '<html><body><p>Third 中文 chapter</p></body></html>',
      ),
    );
    archive.addFile(
      corruptLast
          ? ArchiveFile('OPS/text/d.xhtml', 1, [255])
          : ArchiveFile.string(
              'OPS/text/d.xhtml',
              '<html><body><p>Fourth chapter</p></body></html>',
            ),
    );
    await source.writeAsBytes(ZipEncoder().encode(archive));
  }

  test('legacy chapter cache keeps two recently used bodies and rereads evicted source exactly', () async {
    await writeFourChapters();
    final reader = await factory.open(publication());
    addTearDown(reader.close);
    expect(reader.document.chapters, hasLength(4));
    final first = await reader.loadChapter(0);
    final second = await reader.loadChapter(1);
    expect(identical(await reader.loadChapter(0), first), isTrue);
    await reader.loadChapter(2);
    expect(identical(await reader.loadChapter(0), first), isTrue);
    final reloaded = await reader.loadChapter(1);
    expect(identical(reloaded, second), isFalse);
    expect(reloaded.text, second.text);
    expect(reloaded.transitionalHtml, second.transitionalHtml);
    expect(FlowTextIndex(reloaded).revision, FlowTextIndex(second).revision);
    expect(
      FlowTextIndex(reloaded).chapterKey,
      FlowTextIndex(second).chapterKey,
    );
    final link = await (reader as FlowLinkReadingSession).loadLinkContent(
      const FlowLinkTarget(chapterIndex: 1, anchor: 'target'),
    );
    expect(link!.locator.textRange!.revision, FlowTextIndex(second).revision);
    expect(
      (await (reader as FlowSearchReadingSession).loadSearchChapter(1)).text,
      second.text,
    );
  });

  test('chapter requests stay merged while more than two distinct reads are in flight and close drains them', () async {
    await writeFourChapters();
    final reader = await factory.open(publication());
    addTearDown(reader.close);
    final requests = List.generate(4, reader.loadChapter);
    expect(identical(reader.loadChapter(0), requests.first), isTrue);
    final closing = reader.close();
    final chapters = await Future.wait(requests);
    expect(chapters.map((c) => c.index), [0, 1, 2, 3]);
    expect(chapters.last.text, contains('Fourth chapter'));
    await closing;
    expect(await copies(), isEmpty);
    expect(() => reader.loadChapter(0), throwsStateError);
  });

  test('a failed chapter read can retry without discarding successful nearby bodies', () async {
    await writeFourChapters(corruptLast: true);
    final reader = await factory.open(publication());
    addTearDown(reader.close);
    final first = await reader.loadChapter(0);
    final failed = reader.loadChapter(3);
    await expectLater(failed, throwsFormatException);
    final retry = reader.loadChapter(3);
    expect(identical(retry, failed), isFalse);
    await expectLater(retry, throwsFormatException);
    expect(identical(await reader.loadChapter(0), first), isTrue);
    expect((await reader.loadChapter(2)).text, contains('Third 中文 chapter'));
  });

  test('worker open failure removes input and permits clean retry', () async {
    await source.writeAsString('Not an EPUB');
    await expectLater(factory.open(publication()), throwsFormatException);
    expect(await copies(), isEmpty);
    expect(
      await FlowConversionCacheGuard(inputs).maintain(() async {}),
      isTrue,
    );
    final original = epubConversionFixture();
    await source.writeAsBytes(original);
    final reader = await factory.open(publication());
    expect((await reader.loadChapter(0)).text, contains('First'));
    await reader.close();
    expect(await copies(), isEmpty);
    expect(await source.readAsBytes(), original);
  });
}
