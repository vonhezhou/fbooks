import 'dart:convert';
import 'dart:io';

import 'package:fbooks/application/reader/epub_original.dart';
import 'package:fbooks/data/reader/epub_media_controller.dart';
import 'package:fbooks/application/reader/flow_link_resolver.dart';

import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/data/reader/epub_source_snapshots.dart';
import 'package:fbooks/data/reader/local_epub_original.dart';
import 'package:fbooks/data/reader/local_flow_reading_session.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as parser;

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

  test('图片预览只接受本章声明的编号，保留链接并隔离不安全 SVG', () async {
    await reading.close();
    await book.writeAsBytes(
      epubConversionFixture(
        first: """
        <p data-fbooks-image="0">caption</p>
        <img src="../images/pixel.gif"/>
        <a href="b.xhtml"><img src="../images/pixel.gif"/></a>
        <img src="../unsafe.svg"/>
        <img src="https://invalid.example/pixel.gif" data-fbooks-image="1"/>
        <img src="../styles/main.css"/>
        <img src="../unlisted.png"/>
        <img src="../images/pixel.gif?other"/>
        <img src="../valid.svg"/>
        <img src="../broken.svg"/>
        <svg xmlns:xlink="http://www.w3.org/1999/xlink"><image xlink:href="../images/pixel.gif"/></svg>
      """,
        extraManifest: """
        <item id="bad" href="unsafe.svg" media-type="image/svg+xml"/>
        <item id="broken" href="broken.svg" media-type="image/svg+xml"/>
        <item id="good" href="valid.svg" media-type="image/svg+xml"/>
      """,
        extraFiles: const {
          'OPS/broken.svg': '<svg>',
          'OPS/unsafe.svg': '<svg><script>alert(1)</script></svg>',
          'OPS/valid.svg': '<svg width="40" height="20"><rect width="30" height="10"/></svg>',
          'OPS/unlisted.png': 'unlisted',
        },
      ),
    );
    reading = await LocalFlowReadingSessionFactory().open(publication);
    final page = await LocalEpubOriginal.open(
      snapshots,
      publication,
      reading,
      0,
      () => false,
    );
    addTearDown(page.close);
    final images = page as EpubChapterImages;
    expect(await images.readImage(0), isNull);
    final doc = parser.parse(
      utf8.decode((await page.read(page.location))!.bytes),
    );
    expect(
      doc
          .querySelectorAll('[data-fbooks-image]')
          .map((e) => e.attributes['data-fbooks-image']),
      ['0', '1', '2', '3', '4', '5'],
    );
    expect(doc.querySelector('a > img')?.attributes['data-fbooks-image'], '1');
    expect(page.linkAt(0)?.chapterIndex, 1);
    expect((await images.readImage(0))?.mimeType, 'image/gif');
    final sanitized = utf8.decode((await images.readImage(2))!.bytes);
    expect(sanitized, isNot(contains('script')));
    expect(sanitized, isNot(contains('alert')));
    expect(await images.readImage(4), isNull);
    expect((await images.readImage(3))?.mimeType, 'image/svg+xml');
    expect((await images.readImage(5))?.mimeType, 'image/gif');
    expect(await images.readImage(6), isNull);
    expect(await images.readImage(-1), isNull);
    await page.close();
    expect(await images.readImage(0), isNull);
  });

  test('同一媒体按原顺序提供本地备选，忽略重复、跨类型和远程，拒绝伪装资源', () async {
    await reading.close();
    await book.writeAsBytes(epubConversionFixture(
      first: '''
        <audio><source src="../track.ogg"/><source src="../track.ogg"/>
          <source src="../movie.mov"/><source src="https://example.com/x.wav"/>
          <source src="../next.wav"/></audio>
        <video src="../movie.mov"></video>
        <audio src="../fake.flac"></audio>
      ''',
      extraManifest: '''
        <item id="ogg" href="track.ogg" media-type="audio/ogg"/>
        <item id="mov" href="movie.mov" media-type="video/quicktime"/>
        <item id="wav" href="next.wav" media-type="audio/x-wav"/>
        <item id="flac" href="fake.flac" media-type="audio/flac"/>
      ''',
      extraFiles: const {
        'OPS/track.ogg': 'OggSdata',
        'OPS/next.wav': 'RIFF0000WAVE',
        'OPS/movie.mov': '0000ftypqt  ',
        'OPS/fake.flac': '#EXTM3U',
      },
    ));
    reading = await LocalFlowReadingSessionFactory().open(publication);
    final page = await LocalEpubOriginal.open(
      snapshots, publication, reading, 0, () => false,
    );
    addTearDown(page.close);
    await page.read(page.location);
    final media = page as EpubChapterMedia;
    expect(media.media.first.sourceCount, 2);
    expect((await media.readMedia(0))?.mimeType, 'audio/ogg');
    expect((await media.readMedia(0, candidate: 1))?.mimeType, 'audio/x-wav');
    expect(await media.readMedia(0, candidate: 2), isNull);
    expect((await media.readMedia(1))?.mimeType, 'video/quicktime');
    expect(await media.readMedia(2), isNull);
  });

  test('音视频仅按当前章编号读取，拒绝未声明、缺失、远程、伪装列表和跨类型资源', () async {
    await reading.close();
    await book.writeAsBytes(
      epubConversionFixture(
        first: """
        <p>before</p>
        <audio title="music" data-fbooks-media="8" src="../song.mp3" autoplay>fallback</audio>
        <video><source src="https://invalid.example/v"/><source src="../clip.mp4"/></video>
        <audio src="../missing.mp3"></audio>
        <audio src="../other.mp3"></audio>
        <audio src="file:///tmp/song.mp3"></audio>
        <video src="../song.mp3"></video>
        <audio src="../fake.mp3"></audio>
        <p>after</p>
      """,
        extraManifest: """
        <item id="song" href="song.mp3" media-type="audio/mpeg"/>
        <item id="movie" href="clip.mp4" media-type="video/mp4"/>
        <item id="missing" href="missing.mp3" media-type="audio/mpeg"/>
        <item id="fake" href="fake.mp3" media-type="audio/mpeg"/>
      """,
        extraFiles: const {
          'OPS/song.mp3': 'ID3music',
          'OPS/clip.mp4': '0000ftypisom',
          'OPS/other.mp3': 'ID3other',
          'OPS/fake.mp3': '#EXTM3U\nhttps://invalid.example',
        },
      ),
    );
    reading = await LocalFlowReadingSessionFactory().open(publication);
    final chapter = await reading.loadChapter(0);
    final nodes = parser.parse(chapter.transitionalHtml!).querySelectorAll('audio, video');
    expect(nodes.map((node) => node.attributes['data-fbooks-media']),
        ['0', '1', '2', '3', '4', '5', '6']);
    final page = await LocalEpubOriginal.open(
      snapshots,
      publication,
      reading,
      0,
      () => false,
    );
    addTearDown(page.close);
    final media = page as EpubChapterMedia;
    final html = utf8.decode((await page.read(page.location))!.bytes);
    expect(
      parser.parse(html).body!.text.replaceAll(RegExp(r'\s+'), ''),
      'beforefallbackafter',
    );
    expect(html, contains('?fbooks-link=0'));
    expect(
      html,
      isNot(matches(RegExp(r'<audio|<video|<source|autoplay|invalid.example'))),
    );
    expect(page.linkAt(1)?.mediaIndex, 1);
    expect(await page.read(page.location.resolve('../song.mp3')), isNull);
    expect(media.media.first.label, 'music');
    final data = (await media.readMedia(0))!;
    expect(utf8.decode(data.bytes), 'ID3music');
    final controller = await EpubMediaController.prepare(data);
    final file = File.fromUri(Uri.parse(controller.dataSource));
    expect(await file.readAsString(), 'ID3music');
    await controller.dispose();
    expect(await file.parent.exists(), isFalse);
    expect((await media.readMedia(1))?.mimeType, 'video/mp4');
    for (final index in [-1, 2, 3, 4, 5, 6, 7]) {
      expect(await media.readMedia(index), isNull, reason: 'index $index');
    }
    await page.close();
    expect(await media.readMedia(0), isNull);
    await expectReleased();
  });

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
