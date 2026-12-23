import 'dart:convert';
import 'dart:io';

import 'package:fbooks/application/reader/epub_original_position.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/application/reader/kf8_preview.dart';
import 'package:fbooks/data/reader/local_kf8_preview.dart';
import 'package:fbooks/data/reader/packaged_flow_reading_session.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' show parse;

import '../../support/mobi_fixture.dart';

void main() {
  const fixture = 'test/fixtures/mobi/kf8-navigation.azw3';
  Future<PackagedFlowReadingSession> open(String path) async {
    final session = await PackagedFlowReadingSession.open(
      format: PublicationFormat.mobi,
      publicationId: 'alice',
      filePath: path,
      registerFont: (_) async {},
    );
    addTearDown(session.close);
    return session;
  }

  test('单图封面只提取本地位图引用，复杂图层和远端地址不降级为封面', () {
    final svg = parse(
      '<svg onload="x"><image xlink:href="image00001.jpg" onerror="x"/></svg>',
    ).querySelector('svg')!;
    final image = kf8CoverImage(svg)!;
    expect(image.localName, 'img');
    expect(image.attributes['src'], 'image00001.jpg');
    expect(image.attributes.keys, unorderedEquals(['src', 'style']));
    for (final markup in [
      '<image href="https://example.org/a.jpg"/>',
      '<image href="../a.jpg"/>',
      '<image href="a.jpg"/><image href="b.jpg"/>',
      '<image href="a.jpg" transform="rotate(90)"/>',
    ]) {
      expect(
        kf8CoverImage(parse('<svg>$markup</svg>').querySelector('svg')!),
        isNull,
      );
    }
  });

  test('按实际格式隔离传统 MOBI，不按扩展名开放预览', () async {
    final dir = await Directory.systemTemp.createTemp();
    addTearDown(() => dir.delete(recursive: true));
    final file = await File('${dir.path}/legacy.azw3')
        .writeAsBytes(mobiFixture());
    final session = await open(file.path);
    expect(session.canPreviewKf8, isFalse);
    await expectLater(session.openKf8(0, () => false), throwsStateError);
  });

  test('预览沿用会话原件，禁止跨章、跨会话请求，关闭和取消撤销授权', () async {
    final dir = await Directory.systemTemp.createTemp();
    addTearDown(() => dir.delete(recursive: true));
    final file = await File(fixture).copy('${dir.path}/alice.mobi');
    final session = await open(file.path);
    expect(session.canPreviewKf8, isTrue);
    await file.writeAsBytes(mobiFixture());
    final source = await session.openKf8(2, () => false);
    final page = source.location;
    final markup = utf8.decode((await source.read(page))!.bytes);
    expect(source.chapterKey, 'mobi:part0002.html');
    expect(markup, contains('width=device-width'));
    // 仓库夹具刻意清空了图片，残留无源 img 会使 WKWebView 拒绝整章。
    final doc = parse(markup);
    expect(doc.querySelectorAll('img'), isEmpty);
    expect(doc.querySelectorAll('span[role="img"][aria-label]'), isNotEmpty);
    expect(source.offsets!.matchesBody(doc.body!.text), isTrue);
    expect(
      parse(markup).querySelectorAll('a[href],script,iframe,base'),
      isEmpty,
    );
    expect(source.linkAt(0), isNull);
    final other = await session.openKf8(2, () => false);
    for (final url in [
      other.location,
      page.resolve('part0003.html'),
      page.replace(query: 'fbooks-link=1'),
      page.replace(fragment: 'text'),
      Uri.file(file.path),
    ]) {
      expect(await source.read(url), isNull);
    }
    await source.close();
    expect(await source.read(page), isNull);
    expect(await other.read(other.location), isNotNull);
    var calls = 0;
    await expectLater(session.openKf8(2, () => ++calls > 1), throwsStateError);
    await session.close();
    expect(await other.read(other.location), isNull);
    expect(session.canPreviewKf8, isFalse);
    await expectLater(session.openKf8(2, () => false), throwsStateError);
  });

  test('只接续同章同修订的可见位置，原地关闭或正文变化时保留标准进度', () async {
    final session = await open(fixture);
    final preview = await session.openKf8(2, () => false);
    addTearDown(preview.close);
    final chapter = await session.loadChapter(2);
    final offsets = preview.offsets!;
    final html = utf8.decode((await preview.read(preview.location))!.bytes);
    final body = parse(html).body!.text;
    expect(offsets.matchesBody(body), isTrue);
    OriginalViewport view(int start, int y, {String? text}) =>
        (body: text ?? body, start: start, scroll: (0, y), size: (402, 778));
    final initial = view(2819, 1578);
    final position = Kf8PreviewPosition.match(preview, chapter, initial)!;
    final changed = FlowChapter(
      index: 2,
      title: chapter.title,
      sourceKey: chapter.sourceKey,
      text: '${chapter.text}x',
    );
    expect(Kf8PreviewPosition.match(preview, changed, initial), isNull);
    expect(
      Kf8PreviewPosition.match(preview, chapter, view(0, 0, text: 'x')),
      isNull,
    );
    expect(position.resume(initial), isNull);
    expect(position.resume(view(2819, 1579)), isNull);
    expect(position.resume(view(2844, 1800, text: '${body}x')), isNull);
    final saved = position.resume(view(2844, 1800))!;
    expect(saved.textRange!.start, 2191);
    expect(position.restore(saved), 2844);
    expect(
      position.restore(
        TextOffsetLocator(
          chapterIndex: 1,
          offset: 0,
          textRange: saved.textRange,
        ),
      ),
      isNull,
    );
    final other = FlowTextIndex(await session.loadChapter(1));
    expect(
      position.restore(
        TextOffsetLocator(
          chapterIndex: 2,
          offset: 0,
          textRange: other.range(0, 0),
        ),
      ),
      isNull,
    );
  });
}
