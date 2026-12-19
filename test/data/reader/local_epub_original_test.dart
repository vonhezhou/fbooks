import 'dart:convert';
import 'dart:io';

import 'package:fbooks/application/reader/flow_link_resolver.dart';

import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/data/reader/epub_source_snapshots.dart';
import 'package:fbooks/data/reader/local_epub_original.dart';
import 'package:fbooks/data/reader/local_flow_reading_session.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/epub_conversion_fixture.dart';
import '../../support/epub_link_fixture.dart';

void main() {
  late Directory root;
  late File book;
  late Publication publication;
  late FlowReadingSession reading;
  late EpubSourceSnapshots snapshots;
  setUp(() async {
    root = await Directory.systemTemp.createTemp('fbooks-original-');
    book = await File('${root.path}/book.epub')
        .writeAsBytes(epubConversionFixture());
    publication = Publication(
      id: 'book',
      title: 'Original fixture',
      format: PublicationFormat.epub,
      source: const LibrarySource(
        id: 'local',
        kind: LibrarySourceKind.local,
        name: 'Local',
      ),
      assets: [
        PublicationAsset(
          id: 'file',
          publicationId: 'book',
          kind: PublicationAssetKind.localFile,
          location: book.uri,
        ),
      ],
    );
    reading = await LocalFlowReadingSessionFactory(
      sourceSnapshots: EpubSourceSnapshots(
        Directory('${root.path}/flow-inputs'),
      ),
    ).open(publication);
    snapshots = EpubSourceSnapshots(Directory('${root.path}/original'));
  });
  tearDown(() async {
    await reading.close();
    await root.delete(recursive: true);
  });

  Future<void> expectReleased() async {
    expect(
      await snapshots.root
          .list(recursive: true)
          .where((f) => f.path.endsWith('.epub'))
          .toList(),
      isEmpty,
    );
  }

  test('按阅读会话顺序打开 NCX 逆序的章节，隔离两个同时打开的视图', () async {
    final first = await LocalEpubOriginal.open(
      snapshots,
      publication,
      reading,
      0,
      () => false,
    );
    addTearDown(first.close);
    final other = await LocalEpubOriginal.open(
      snapshots,
      publication,
      reading,
      1,
      () => false,
    );
    addTearDown(other.close);
    expect(first.location.path, endsWith('a.xhtml'));
    expect(other.location.path, endsWith('b.xhtml'));
    expect((await first.read(first.location))?.mimeType, 'text/html');
    expect(first.linkAt(0)?.chapterIndex, 1);
    expect(first.linkAt(0)?.anchor, 'target');
    expect(other.linkAt(0), isNull);
    expect(await first.read(other.location), isNull);
    expect(await first.read(first.location.resolve('b.xhtml')), isNull);
    final pending = first.read(first.location);
    await Future.wait([first.close(), first.close()]);
    expect(await pending, isNull);
    expect(first.linkAt(0), isNull);
    expect(await first.read(first.location), isNull);
    expect((await other.read(other.location))?.mimeType, 'text/html');
    await other.close();
    await expectReleased();
  });
  test('原版链接编号只在当前章有效，复用脚注、回链与唯一锚点校验', () async {
    await reading.close();
    await writeEpubLinkFixture(book);
    reading = await LocalFlowReadingSessionFactory(
      sourceSnapshots: EpubSourceSnapshots(Directory('${root.path}/links')),
    ).open(publication);
    final page = await LocalEpubOriginal.open(
      snapshots,
      publication,
      reading,
      0,
      () => false,
    );
    addTearDown(page.close);
    expect(page.linkAt(0), isNull);
    final resource = (await page.read(page.location))!;
    final html = utf8.decode(resource.bytes);
    expect(html, contains('href="?fbooks-link=0"'));
    expect(html, isNot(contains('https://example.com')));
    expect(html, isNot(contains('absent.xhtml')));
    expect(page.linkAt(-1), isNull);
    expect(page.linkAt(6), isNull);
    final note = page.linkAt(0)!;
    expect(note.isFootnote, isTrue);
    final first = (await resolveFlowLink(reading, note))!.footnote!;
    expect(first.text, contains('First footnote text.'));
    expect(first.links.first.target.anchor, 'ref');
    final nested = await resolveFlowLink(reading, first.links.last.target);
    expect(nested?.footnote?.text, contains('Second footnote text.'));
    expect(page.linkAt(1)?.chapterIndex, 0);
    expect(page.linkAt(2)?.chapterIndex, 1);
    expect(await resolveFlowLink(reading, page.linkAt(3)!), isNull);
    expect(await resolveFlowLink(reading, page.linkAt(4)!), isNull);
    expect(page.linkAt(5)?.anchor, '结');
    expect(await page.read(page.location.resolve('?fbooks-link=0')), isNull);
  });

  test('原件发生变化或取消打开时不留下快照', () async {
    await book.writeAsBytes(epubConversionFixture(first: '<p>changed</p>'));
    await expectLater(
      LocalEpubOriginal.open(snapshots, publication, reading, 0, () => false),
      throwsFormatException,
    );
    await expectLater(
      LocalEpubOriginal.open(snapshots, publication, reading, 0, () => true),
      throwsStateError,
    );
    await expectReleased();
  });
}
