import 'dart:convert';
import 'dart:io';

import 'package:fbooks/application/reader/epub_original.dart';
import 'package:fbooks/application/reader/epub_original_position.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/application/reader/kf8_preview.dart';
import 'package:fbooks/data/reader/local_kf8_preview.dart';
import 'package:fbooks/data/reader/packaged_flow_reading_session.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/reading_annotation.dart';
import 'package:fbooks/domain/reading/reading_highlight.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' show parse;

import '../../support/kf8_media_fixture.dart';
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

  test('KF8 只将书内链接改写为本章编号，目标章独立授权', () async {
    final dir = await Directory.systemTemp.createTemp();
    addTearDown(() => dir.delete(recursive: true));
    final file = await File('${dir.path}/links.azw3').writeAsBytes(
      kf8MediaFixture(
        markup: '<a href="part0002.html#ch" target="_blank">下章</a>'
            '<a href="https://example.org/">外部</a>'
            '<a href="?fbooks-link=0">伪造</a><a href="missing.html">缺失</a>',
        audio: utf8.encode(''), video: utf8.encode(''),
      ),
    );
    final session = await open(file.path);
    final page = await session.openKf8(0, () => false);
    final doc = parse(utf8.decode((await page.read(page.location))!.bytes));
    expect(doc.querySelectorAll('a[href]').single.attributes['href'], '?fbooks-link=0');
    expect(doc.querySelectorAll('[target]'), isEmpty);
    final target = page.linkAt(0)!;
    expect(target.chapterIndex, 2);
    expect(target.anchor, 'ch');
    expect(page.linkAt(1), isNull);
    expect(await page.read(page.location.resolve('part0002.html')), isNull);
    await page.close();
    expect(page.linkAt(0), isNull);
    final next = await session.openKf8(target.chapterIndex, () => false);
    expect(next.chapterKey, 'mobi:part0002.html');
  });

  test('KF8 首标题与列表标记不占 DOM 坐标，选区、高亮和朗读可双向定位', () async {
    final dir = await Directory.systemTemp.createTemp();
    addTearDown(() => dir.delete(recursive: true));
    final file = await File('${dir.path}/text.azw3').writeAsBytes(
      kf8MediaFixture(
        markup: '<h1>标题</h1><ol><li>甲😀</li><li>甲😀</li></ol>',
        audio: utf8.encode(''), video: utf8.encode(''),
      ),
    );
    final session = await open(file.path);
    final page = await session.openKf8(0, () => false);
    final chapter = await session.loadChapter(0);
    final doc = parse(utf8.decode((await page.read(page.location))!.bytes));
    doc.querySelector('h1')!.remove();
    final body = doc.body!.text;
    final start = body.lastIndexOf('甲');
    final view = (body: body, start: start, scroll: (0, 0), size: (390, 720));
    final position = page.matchPosition(chapter, view)!;
    final selected = position.selection(body, start, start + 3)!;
    expect(selected.quote, '甲😀');
    final first = FlowTextIndex(chapter).text.lastIndexOf('甲');
    expect(selected.locator.textRange!.start, first);
    expect(position.selection(body, start, start + 2), isNull);
    expect(position.restore(selected.locator), start);
    expect(position.resume(view, sameChapter: false)!.textRange!.start, first);
    expect(position.highlights([
      TransientReadingHighlight(locator: selected.locator, color: AnnotationColor.pink),
    ]), [start, start + 3, AnnotationColor.pink.index]);
  });

  test('KF8 双语逐行对照使用生效的两列声明，保留原文顺序', () async {
    final dir = await Directory.systemTemp.createTemp();
    addTearDown(() => dir.delete(recursive: true));
    final file = await File('${dir.path}/parallel.azw3').writeAsBytes(
      kf8MediaFixture(
        markup: '<div style="display:grid;grid-template-columns:1fr 1fr">'
            '<p lang="zh">甲</p><p lang="en">A</p>'
            '<p lang="zh">乙</p><p lang="en">B</p></div>',
        audio: utf8.encode(''),
        video: utf8.encode(''),
      ),
    );
    final session = await open(file.path);
    final chapter = await session.loadChapter(0);
    expect(chapter.requiresSpatialLayout, isTrue);
    expect(FlowTextIndex(chapter).text, '甲A乙B');
  });

  test('KF8 底图标注保留坐标依赖，搜索与原版仍使用同一正文', () async {
    final dir = await Directory.systemTemp.createTemp();
    addTearDown(() => dir.delete(recursive: true));
    final file = await File('${dir.path}/map.azw3').writeAsBytes(
      kf8MediaFixture(
        markup:
            '<div style="position:relative"><img src="kindle:embed:0009?mime=image/gif"/>'
            '<span style="position:absolute;top:20%;left:15%">港口</span></div>',
        image: base64Decode('R0lGODlhAQABAIAAAAAAAP///ywAAAAAAQABAAACAUwAOw=='),
        audio: utf8.encode(''),
        video: utf8.encode(''),
      ),
    );
    final session = await open(file.path);
    final chapter = await session.loadChapter(0);
    expect(chapter.requiresSpatialLayout, isTrue);
    final page = await session.openKf8(0, () => false);
    final body = parse(utf8.decode((await page.read(page.location))!.bytes))
        .body!
        .text;
    expect(page.offsets?.matchesBody(body), isTrue);
    expect(
      page.revision,
      FlowTextIndex(await session.loadSearchChapter(0)).revision,
    );
  });

  test('KF8 段内图片与文字共用一段，搜索和阅读保持相同定位', () async {
    final dir = await Directory.systemTemp.createTemp();
    addTearDown(() => dir.delete(recursive: true));
    final file = await File('${dir.path}/inline.azw3').writeAsBytes(
      kf8MediaFixture(
        markup: '<p>前<img src="kindle:embed:0009?mime=image/gif" width="24"/>后</p><img style="float:left" src="kindle:embed:0009?mime=image/gif"/>',
        image: base64Decode('R0lGODlhAQABAIAAAAAAAP///ywAAAAAAQABAAACAUwAOw=='),
        audio: utf8.encode('RIFF0000WAVE'),
        video: utf8.encode('0000ftypisom'),
      ),
    );
    final session = await open(file.path);
    final chapter = await session.loadChapter(0);
    final runs = chapter.blocks
        .firstWhere((b) => b.text.trim() == '前后')
        .inlines;
    final image = runs.singleWhere((run) => run.isImage);
    expect(image.imageBytes, isNotEmpty);
    expect(image.imageLayout?.width?.value, 24);
    final floating = chapter.blocks
        .expand((b) => b.inlines)
        .singleWhere((r) => r.floating != null);
    expect(floating.floating?.side, FlowFloatSide.left);
    expect(floating.imageBytes, image.imageBytes);
    final source = await session.openKf8(0, () => false);
    final gallery = source as EpubChapterImages;
    expect(gallery.imageCount, 2);
    expect((await gallery.readImage(1))!.bytes, image.imageBytes);
    await source.close();
    expect(await gallery.readImage(1), isNull);
    expect(
      FlowTextIndex(await session.loadSearchChapter(0)).revision,
      FlowTextIndex(chapter).revision,
    );
  });

  test('KF8 回退文字和段内样式不干扰重复引文的选区、高亮与续读', () async {
    final dir = await Directory.systemTemp.createTemp();
    addTearDown(() => dir.delete(recursive: true));
    final file = await File('${dir.path}/fallback.azw3').writeAsBytes(
      kf8MediaFixture(
        markup:
            '<style>p{color:red}</style><h1>首题</h1>'
            '<p>甲𠮷<audio title="播放">请<style>b{color:red}</style>'
            '<a href="part0002.html#ch"><b>听</b></a>'
            '<img src="kindle:embed:0009?mime=image/gif"/></audio>'
            '<video>看&amp;读</video>甲𠮷</p>',
        image: base64Decode('R0lGODlhAQABAIAAAAAAAP///ywAAAAAAQABAAACAUwAOw=='),
        audio: utf8.encode(''),
        video: utf8.encode(''),
      ),
    );
    final session = await open(file.path);
    final chapter = await session.loadChapter(0);
    final page = await session.openKf8(0, () => false);
    final doc = parse(utf8.decode((await page.read(page.location))!.bytes));
    final players = doc.querySelectorAll('a[data-fbooks-play]');
    expect(players.map((node) => node.text), ['请听', '看&读']);
    expect(players.expand((node) => node.children), isEmpty);
    expect(page.linkAt(0)?.mediaIndex, 0);
    expect(page.linkAt(1)?.mediaIndex, 1);
    expect(page.linkAt(2), isNull);
    expect((page as EpubChapterImages).imageCount, 0);
    expect(doc.body!.querySelector('style'), isNotNull);
    doc.body!.querySelector('style')!.remove();
    doc.body!.querySelector('h1')!.remove();
    final body = doc.body!.text;
    expect(body.trim(), '甲𠮷请听看&读甲𠮷');
    expect(FlowTextIndex(chapter).text, '首题甲𠮷请听看&读甲𠮷');
    expect(page.offsets?.matchesBody(body), isTrue);
    final start = body.lastIndexOf('甲');
    final view = (body: body, start: start, scroll: (0, 100), size: (400, 800));
    final match = page.matchPosition(chapter, view)!;
    final selection = match.selection(body, start, body.length)!;
    expect(selection.quote, '甲𠮷');
    expect(
      selection.locator.textRange!.start,
      FlowTextIndex(chapter).text.lastIndexOf('甲'),
    );
    expect(match.restore(match.visiblePosition(view)), start);
    expect(
      match.highlights([
        TransientReadingHighlight(
          locator: selection.locator,
          color: AnnotationColor.pink,
        ),
      ]),
      [start, start + 3, AnnotationColor.pink.index],
    );
    expect(
      match.selection(body.replaceFirst('请听', '不同'), start, body.length),
      isNull,
    );
  });

  test('KF8 媒体按资源区编号和记录偏移读取，跨类型、越界和外部引用不可用', () async {
    final dir = await Directory.systemTemp.createTemp();
    addTearDown(() => dir.delete(recursive: true));
    final file = await File('${dir.path}/media.azw3').writeAsBytes(
      kf8MediaFixture(
        markup: '<p>前<audio title="歌"><source src="kindle:embed:C"/>'
            '<source src="kindle:embed:000A"/></audio>中'
            '<video src="kindle:embed:000B?mime=video/mp4"></video>后</p>'
            '<audio src="kindle:embed:B"></audio>'
            '<video src="https://example.org/x.mp4"></video>',
        audio: utf8.encode('RIFF0000WAVE'),
        video: utf8.encode('0000ftypisom'),
      ),
    );
    final session = await open(file.path);
    final chapter = await session.loadChapter(0);
    expect(chapter.text.trim(), '前中后');
    expect((await session.loadSearchChapter(0)).text, chapter.text);
    final runs = chapter.blocks.expand((block) => block.inlines);
    expect(runs.map((run) => run.media?.index).whereType<int>(), [0, 1, 2, 3]);
    final media = await session.openChapterMedia(0);
    expect(media.media.map((item) => item.sourceCount), [1, 1, 0, 0]);
    expect(media.media.first.label, '歌');
    await file.writeAsBytes(mobiFixture());
    final audio = (await media.readMedia(0))!;
    expect(audio.mimeType, 'audio/wav');
    expect(utf8.decode(audio.bytes), 'RIFF0000WAVE');
    expect((await media.readMedia(1))!.mimeType, 'video/mp4');
    expect(await media.readMedia(0, candidate: 1), isNull);
    expect(await media.readMedia(2), isNull);
    expect(await media.readMedia(3), isNull);
    expect(await (await session.openChapterMedia(1)).readMedia(0), isNull);
    final preview = await session.openKf8(0, () => false);
    expect(await preview.read(preview.location.resolve('a')), isNull);
    final doc = parse(utf8.decode((await preview.read(preview.location))!.bytes));
    expect(doc.querySelectorAll('a[data-fbooks-play]'), hasLength(4));
    expect(doc.querySelectorAll('audio,video,source'), isEmpty);
    final originalMedia = preview as EpubChapterMedia;
    expect(preview.linkAt(1)!.mediaIndex, 1);
    expect((await originalMedia.readMedia(1))!.mimeType, 'video/mp4');
    await preview.close();
    expect(await originalMedia.readMedia(1), isNull);
    await session.close();
    expect(await media.readMedia(0), isNull);
  });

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
    await expectLater(session.openChapterMedia(0), throwsStateError);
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
    final position = preview.matchPosition(chapter, initial)!;
    final changed = FlowChapter(
      index: 2,
      title: chapter.title,
      sourceKey: chapter.sourceKey,
      text: '${chapter.text}x',
    );
    expect(preview.matchPosition(changed, initial), isNull);
    expect(
      preview.matchPosition(chapter, view(0, 0, text: 'x')),
      isNull,
    );
    expect(position.resume(initial, sameChapter: true), isNull);
    expect(position.resume(view(2819, 1579), sameChapter: true), isNull);
    expect(position.resume(view(2844, 1800, text: '${body}x'), sameChapter: true), isNull);
    final saved = position.resume(view(2844, 1800), sameChapter: true)!;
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
