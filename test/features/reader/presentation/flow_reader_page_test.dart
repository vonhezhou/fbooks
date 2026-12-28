import 'package:fbooks/features/reader/presentation/reader_image.dart';
import 'package:fbooks/application/reader/kf8_preview.dart';
import 'package:fbooks/application/reader/flow_chapter_windows.dart';
import 'package:fbooks/domain/reading/flow_chapter_window.dart';
import 'package:fbooks/features/reader/presentation/epub_media_player.dart';
import 'package:fbooks/features/reader/presentation/epub_original_page.dart';
import 'package:image/image.dart' as image;
import 'package:fbooks/features/reader/presentation/reader_bookmarks_panel.dart';
import 'package:drift/native.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:crypto/crypto.dart';
import 'package:fbooks/domain/reading/annotation_anchor_proof.dart';
import 'package:fbooks/application/reader/annotation_resolver.dart';
import 'package:fbooks/application/reader/flow_annotation_evidence_reader.dart';
import 'package:fbooks/data/persistence/annotation_anchor_proof_codec.dart';
import 'package:fbooks/domain/reading/reading_highlight.dart';
import 'package:fbooks/application/audio/media_overlay_controller.dart';
import 'package:fbooks/domain/audio/media_overlay.dart';

import '../../../support/audio_fakes.dart';
import '../../../support/media_overlay_fakes.dart';

import 'package:flutter/services.dart';
import 'package:fbooks/application/speech/speech_controller.dart';
import 'package:fbooks/domain/speech/speech_playback.dart';

import '../../../application/speech/speech_controller_test.dart'
    as speech_support;

import 'package:fbooks/features/reader/presentation/epub_fixed_page.dart';
import 'package:fbooks/features/reader/presentation/reader_assistance.dart';
import 'package:fbooks/domain/reading/flow_reading_direction.dart';
import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/application/reader/flow_formula_codec.dart';
import 'package:fbooks/data/reader/mathml_formula.dart';
import 'package:fbooks/features/reader/presentation/reader_formula.dart';
import 'package:html/parser.dart' as math_html;
import 'package:html/dom.dart' as math_dom;

import 'dart:convert';

import 'package:flutter_svg/flutter_svg.dart';

import '../../../support/svg_fixture.dart';
import '../../../support/memory_reading_statistics.dart';
import '../../../support/memory_reading_annotations.dart';

import 'package:fbooks/domain/reading/reader_font.dart';
import 'package:fbooks/features/reader/presentation/reader_font_settings.dart';
import 'package:flutter_html/flutter_html.dart';

import 'package:fbooks/domain/reading/reading_annotation.dart';
import 'package:flutter/cupertino.dart' show cupertinoTextSelectionHandleControls;
import 'package:flutter/rendering.dart';

import 'dart:io';

import 'package:fbooks/domain/reading/flow_link.dart';
import 'package:fbooks/features/reader/presentation/flow_footnote_dialog.dart';
import 'package:fbooks/data/reader/local_flow_reading_session.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';

import '../../../support/epub_link_fixture.dart';

import 'package:fbooks/features/reader/presentation/flow_content_viewport.dart';
import 'package:fbooks/features/reader/presentation/reader_search_panel.dart';
import 'package:fbooks/features/reader/presentation/page_curl/page_curl_viewport.dart';

import 'dart:async';

import 'package:fbooks/domain/reading/reading_bookmark.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/application/reader/epub_original_position.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_id.dart';
import 'package:fbooks/domain/publication/publication_repository.dart';
import 'package:fbooks/domain/reading/reading_progress.dart';
import 'package:fbooks/domain/reading/reading_progress_repository.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/flow_layout_feature.dart';
import 'package:fbooks/domain/reading/text_reading_preferences.dart';
import 'package:fbooks/domain/reading/text_reading_preferences_repository.dart';
import 'package:fbooks/features/reader/presentation/flow_reader_page.dart';
import 'package:fbooks/features/reader/presentation/reader_chrome.dart';
import 'package:fbooks/features/reader/presentation/reader_statistics.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/reader_settings_expectations.dart';
import '../../../support/epub_conversion_fixture.dart';
import '../../../support/mobi_fixture.dart';

import 'package:fbooks/data/reader/mobi_flow_book.dart';
import 'package:fbooks/data/reader/fb2_flow_book.dart';

import '../../../support/source_visual_capture.dart';

import 'package:fbooks/app/theme.dart';
import 'package:fbooks/application/reader/flow_reading_migration.dart';
import 'package:fbooks/data/reader/converting_flow_reading_session.dart';
import 'package:fbooks/data/reader/local_epub_flow_conversion.dart';
import 'package:fbooks/data/reader/local_flow_conversion_artifacts.dart';

void main() {
  FlowDocument floatBook(String html, {Uint8List? png}) {
    final content = parseFlowHtml(
      html,
      resolveImage: (_) => png,
      inlineImages: true,
      preserveBlockStyles: true,
    );
    return FlowDocument(
      publicationId: _publicationId,
      chapters: [
        FlowChapter(
          index: 0,
          title: 'First',
          text: content.text,
          blocks: content.blocks,
          sourceKey: 'epub:a.xhtml#',
        ),
      ],
    );
  }

  Finder starts(String prefix) => find.byWidgetPredicate(
    (w) => w is RichText && w.text.toPlainText().startsWith(prefix),
  );

  testWidgets('浮动多图左右避让，跨段清除一侧和双侧后恢复正文宽度', (tester) async {
    await _setWindowSize(tester, const Size(410, 800));
    final book = floatBook(
      '<p><img style="float:left;width:60px;height:102px;margin-right:8px">\n  '
      '<img style="float:left;width:30px;height:65px">'
      '<img style="float:right;width:54px;height:190px">Alpha</p>'
      '<p>Bravo</p><p style="clear:left">Charlie</p>'
      '<p style="clear:both">Delta</p>',
    );
    await tester.pumpWidget(_readerApp(book));
    await tester.pumpAndSettle();
    final images = find.byType(FlowFigureBoundary);
    expect(images, findsNWidgets(3));
    final left = tester.getRect(images.at(0));
    final next = tester.getRect(images.at(1));
    final right = tester.getRect(images.at(2));
    expect(next.top, left.top);
    expect(next.left, closeTo(left.right + 8, 0.01));
    for (final prefix in ['Alpha', 'Bravo']) {
      final text = tester.getRect(starts(prefix));
      expect(text.left, closeTo(next.right, .01));
      expect(text.right, closeTo(right.left, .01));
    }
    final partial = tester.getRect(starts('Charlie'));
    expect(partial.top, greaterThanOrEqualTo(left.bottom));
    expect(partial.left, closeTo(left.left, .01));
    expect(partial.right, closeTo(right.left, .01));
    final full = tester.getRect(starts('Delta'));
    expect(full.top, greaterThanOrEqualTo(right.bottom));
    expect(full.left, closeTo(left.left, .01));
    expect(full.right, closeTo(right.right, .01));
  });

  testWidgets('浮动图跨行后在同段恢复全宽，缩放窗口时选文坐标保持一致', (tester) async {
    final book = floatBook(
      '<p><img style="float:right;width:25%;height:100px">'
      'START <b>${"word " * 65}</b>END</p>',
    );
    final index = FlowTextIndex(book.chapters.single);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    for (final size in const [
      Size(375, 812),
      Size(768, 1024),
      Size(1280, 800),
    ]) {
      await tester.binding.setSurfaceSize(size);
      await tester.pumpWidget(_readerApp(book));
      await tester.pumpAndSettle();
      final figure = tester.getRect(find.byType(FlowFigureBoundary));
      final first = tester.getRect(starts('START'));
      final last = tester.getRect(
        find.byWidgetPredicate(
          (w) => w is RichText && w.text.toPlainText().endsWith('END'),
        ),
      );
      expect(first.right, closeTo(figure.left, .01));
      expect(last.top, greaterThanOrEqualTo(figure.bottom));
      expect(last.right, closeTo(figure.right, .01));
      expect(figure.width, closeTo(last.width * .25, .01));
      final pieces = tester
          .widgetList<RichText>(
            find.descendant(
              of: find.byType(FlowContentViewport),
              matching: find.byType(RichText),
            ),
          )
          .map((w) => w.text.toPlainText())
          .where((s) => s.contains('word') || s.contains('END'))
          .toList();
      final quote = pieces.join();
      final range = index.selectionRange(pieces, 0, quote.length, quote);
      expect(range?.start, 0);
      expect(range?.end, index.text.length);
      expect(find.byKey(const Key('flow-position-unavailable')), findsNothing);
    }
  });

  testWidgets('浮动图注在页尾整体移到下一页，超高图片缩放后仍可翻回', (tester) async {
    await _setWindowSize(tester, const Size(400, 480));
    final book = floatBook(
      '<p>Lead</p><p>More</p><p>Before</p>'
      '<figure style="float:left"><img width="190" height="720">'
      '<figcaption>Caption</figcaption></figure><p>${"body " * 90}</p>',
    );
    await tester.pumpWidget(
      _readerApp(
        book,
        preferences: const TextReadingPreferences(
          mode: TextReadingMode.horizontal,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final viewport = tester.getRect(find.byType(FlowContentViewport));
    final figure = find.byType(FlowFigureBoundary);
    expect(tester.getRect(figure).height, lessThan(viewport.height));
    expect(starts('Caption').hitTestable(), findsNothing);
    await tester.tapAt(Offset(360, viewport.center.dy));
    await tester.pump(kDoubleTapTimeout);
    await tester.pumpAndSettle();
    final rect = tester.getRect(figure);
    expect(rect.top, greaterThanOrEqualTo(viewport.top));
    expect(rect.bottom, lessThanOrEqualTo(viewport.bottom));
    expect(starts('Caption').hitTestable(), findsOneWidget);
    await tester.tapAt(Offset(35, viewport.center.dy));
    await tester.pump(kDoubleTapTimeout);
    await tester.pumpAndSettle();
    expect(starts('Lead').hitTestable(), findsOneWidget);
  });

  testWidgets('浮动图旁选文拖到恢复全宽的文字后保存原文高亮', (tester) async {
    await _setWindowSize(tester, const Size(820, 600));
    final annotations = MemoryReadingAnnotations();
    final book = floatBook(
      '<p><img style="float:right;width:25%;height:60px">'
      'Alpha ${"word " * 28}Omega</p>',
    );
    await tester.pumpWidget(
      _readerApp(book, annotationRepository: annotations),
    );
    await tester.pumpAndSettle();
    Offset point(Finder finder, int offset) {
      final paragraph = tester.renderObject<RenderParagraph>(finder);
      return paragraph.localToGlobal(
        paragraph
            .getBoxesForSelection(
              TextSelection(baseOffset: offset, extentOffset: offset + 1),
            )
            .first
            .toRect()
            .center,
      );
    }

    final last = find.byWidgetPredicate(
      (w) => w is RichText && w.text.toPlainText().endsWith('Omega'),
    );
    final end = point(
      last,
      tester.widget<RichText>(last).text.toPlainText().length - 1,
    );
    await tester.longPressAt(point(starts('Alpha'), 2));
    await tester.pumpAndSettle();
    StaticSelectionContainerDelegate selection() =>
        tester
                .widgetList<SelectionContainer>(find.byType(SelectionContainer))
                .firstWhere((view) => view.child is Listener)
                .delegate!
            as StaticSelectionContainerDelegate;
    final endpoint = selection().value.endSelectionPoint!;
    final handle =
        MatrixUtils.transformPoint(
          selection().getTransformTo(null),
          endpoint.localPosition,
        ) -
        materialTextSelectionHandleControls.getHandleAnchor(
          endpoint.handleType,
          endpoint.lineHeight,
        ) +
        materialTextSelectionHandleControls
            .getHandleSize(endpoint.lineHeight)
            .center(Offset.zero);
    final gesture = await tester.startGesture(handle);

    await gesture.moveBy(const Offset(0, 25));
    await tester.pump();
    await gesture.moveTo(end + Offset(0, endpoint.lineHeight));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    if (find.text('Highlight').evaluate().isEmpty) {
      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('Highlight'));
    await tester.pumpAndSettle();
    final saved = annotations.items.single;

    expect(saved.quote, startsWith('Alpha'));
    expect(saved.quote, contains('Ome'));
    final range = (saved.locator as TextOffsetLocator).textRange!;
    expect(
      FlowTextIndex(book.chapters.single).text
          .substring(range.start, range.end),
      FlowTextIndex.normalize(saved.quote),
    );
  });

  testWidgets('浮动图在双页排版中按单页宽度环绕并保留图片比例', (tester) async {
    await _setWindowSize(tester, const Size(1000, 500));
    final book = floatBook(
      '<p>Lead</p><p>Intro</p><p>More</p>'
      '<p><img style="float:left;width:190px;height:720px">Alpha ${"word " * 120}</p>',
    );
    await tester.pumpWidget(
      _readerApp(
        book,
        preferences: const TextReadingPreferences(
          doublePage: true,
          mode: TextReadingMode.horizontal,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final bounds = tester.getRect(find.byType(FlowContentViewport));
    final picture = tester.getRect(find.byType(FlowFigureBoundary).last);
    expect(picture.left, greaterThanOrEqualTo(bounds.center.dx));
    expect(picture.top, greaterThanOrEqualTo(bounds.top));
    expect(picture.bottom, lessThanOrEqualTo(bounds.bottom));
    expect(picture.width / picture.height, closeTo(190 / 720, .001));
    expect(
      tester.getRect(starts('Alpha').last).left,
      closeTo(picture.right, .01),
    );
    expect(starts('Lead').hitTestable(), findsOneWidget);
    expect(starts('Alpha').hitTestable(), findsOneWidget);
  });

  testWidgets('浮动位图读取固有比例后，滚动模式按字号重排并清除浮动', (tester) async {
    await _setWindowSize(tester, const Size(480, 820));
    final book = floatBook(
      '<p><img src="side.png" style="float:right;width:4em">Alpha'
      '<br style="clear:right">Bravo</p>',
      png: image.encodePng(image.Image(width: 96, height: 144)),
    );
    for (final fontSize in [18.0, 25.0]) {
      await tester.pumpWidget(
        _readerApp(
          book,
          preferences: TextReadingPreferences(
            mode: TextReadingMode.scroll,
            fontSize: fontSize,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final bytes = tester.widget<ReaderImage>(find.byType(ReaderImage)).bytes;
      final natural = await tester.runAsync(() => ReaderImage.rasterSize(bytes));
      expect(natural, const Size(96, 144));
      await tester.pumpAndSettle();
      final picture = tester.getRect(find.byType(FlowFigureBoundary));
      expect(picture.size, Size(fontSize * 4, fontSize * 6));
      expect(tester.getRect(starts('Alpha')).right, closeTo(picture.left, .01));
      expect(tester.getRect(starts('Bravo')).top, closeTo(picture.bottom, .01));
      expect(find.byKey(const Key('flow-position-unavailable')), findsNothing);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('浮动插图在不同屏宽下与真实字体的正文分行避让', (tester) async {
    final book = floatBook(
      '<style>p {font-family: SourcePreview}</style>'
      '<p><svg style="float:left;width:26%;margin-right:12px" width="120" height="100" viewBox="0 0 120 100">'
      '<rect width="120" height="100" fill="#72adca"/><circle cx="90" cy="28" r="16" fill="#fff0be"/>'
      '<path d="M0 80L35 35L95 100H0Z" fill="#245e65"/></svg>'
      '${"山路向北，河水从松林下穿过。清晨的阳光照亮远处的山峰。" * 12}</p>',
    );
    addTearDown(() => tester.binding.setSurfaceSize(null));
    const key = Key('float-preview');
    for (final size in const [
      Size(375, 812),
      Size(768, 1024),
      Size(1280, 800),
    ]) {
      await tester.binding.setSurfaceSize(size);
      await tester.pumpWidget(
        RepaintBoundary(key: key, child: _readerApp(book)),
      );
      await tester.pumpAndSettle();
      final figure = tester.getRect(find.byType(FlowFigureBoundary));
      final text = tester.getRect(starts('山路').first);
      expect(text.left, closeTo(figure.right + 12, .01));
      expect(text.bottom, greaterThanOrEqualTo(figure.bottom));
      await captureSourcePreview(
        tester,
        key,
        '/private/tmp/float-${size.width.toInt()}.png',
      );
    }
  });

  testWidgets('标准阅读的图标与前后文字同行，CSS 尺寸覆盖 HTML，手机平板桌面均适用', (tester) async {
    final content = parseFlowHtml(
      '<style>img { width: 18px; height: 16px; vertical-align: middle }</style>'
      '<p>前<img width="96" src="icon.png" alt="图标">后</p>',
      inlineImages: true,
      resolveImage: (_) => image.encodePng(
        image.fillCircle(
          image.Image(width: 18, height: 16, numChannels: 4),
          x: 9,
          y: 8,
          radius: 7,
          color: image.ColorRgb8(211, 45, 45),
        ),
      ),
    );
    final book = FlowDocument(
      publicationId: _publicationId,
      chapters: [
        FlowChapter(
          index: 0,
          title: 'First',
          text: content.text,
          blocks: content.blocks,
          sourceKey: 'epub:a.xhtml#',
        ),
      ],
    );
    addTearDown(() => tester.binding.setSurfaceSize(null));
    for (final size in const [
      Size(375, 812),
      Size(768, 1024),
      Size(1280, 800),
    ]) {
      await tester.binding.setSurfaceSize(size);
      await tester.pumpWidget(_readerApp(book));
      await tester.pumpAndSettle();
      final paragraph = tester.renderObject<RenderParagraph>(
        find
            .byWidgetPredicate(
              (w) => w is RichText && w.text.toPlainText().contains('前\uFFFC后'),
            )
            .first,
      );
      final start = paragraph.text.toPlainText().indexOf('前');
      Rect glyph(int offset) => paragraph
          .getBoxesForSelection(
            TextSelection(
              baseOffset: start + offset,
              extentOffset: start + offset + 1,
            ),
          )
          .single
          .toRect();
      expect(glyph(1).size, const Size(18, 16));
      expect(glyph(0).right, lessThanOrEqualTo(glyph(1).left));
      expect(glyph(1).right, lessThanOrEqualTo(glyph(2).left));
      expect(
        glyph(1).center.dy,
        inInclusiveRange(glyph(0).top, glyph(0).bottom),
      );
      expect(glyph(2).top, glyph(0).top);
    }
  });

  testWidgets('兼容阅读也能在原位置显示媒体', (tester) async {
    const book = FlowDocument(
      publicationId: _publicationId,
      chapters: [
        FlowChapter(
          index: 0,
          title: 'First',
          sourceKey: 'epub:a.xhtml#',
          text: '前后',
          transitionalHtml: '<p>前<audio data-fbooks-media="0" title="歌"></audio>后</p>',
        ),
      ],
    );
    await tester.pumpWidget(_readerApp(book));
    await tester.pumpAndSettle();
    expect(find.text('歌').hitTestable(), findsOneWidget);
  });

  testWidgets('标准阅读在正文中按顺序呈现音视频，无需打开菜单', (tester) async {
    const chapter = FlowChapter(
      index: 0,
      title: 'First',
      sourceKey: 'epub:a.xhtml#',
      text: '前中后',
      blocks: [
        FlowBlock.text([
          FlowInline(text: '前'),
          FlowInline(
            text: '',
            media: (chapter: 0, index: 0, video: false, label: '歌曲'),
          ),
          FlowInline(text: '中'),
          FlowInline(
            text: '',
            media: (chapter: 0, index: 1, video: true, label: '短片'),
          ),
          FlowInline(text: '后'),
        ]),
      ],
    );
    const book = FlowDocument(publicationId: _publicationId, chapters: [chapter]);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    for (final size in const [
      Size(375, 812),
      Size(768, 1024),
      Size(1280, 800),
    ]) {
      await tester.binding.setSurfaceSize(size);
      await tester.pumpWidget(_readerApp(book));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('flow-position-unavailable')), findsNothing);
      final audio = find.text('歌曲').hitTestable();
      final video = find.text('短片').hitTestable();
      expect(tester.getCenter(audio).dy, lessThan(tester.getCenter(video).dy));
      final player = find.ancestor(of: video, matching: find.byType(InlineEpubMedia));
      expect(tester.getCenter(player).dx, closeTo(size.width / 2, 1));
      expect(find.byType(Dialog), findsNothing);
    }
  });

  testWidgets('KF8 遵循原版打开偏好，失败后可尝试下一章或返回标准阅读', (tester) async {
    const book = FlowDocument(
      publicationId: _publicationId,
      chapters: [
        FlowChapter(index: 0, title: 'First', text: 'Alice', sourceKey: 'mobi:a.html'),
        FlowChapter(index: 1, title: 'Next', text: 'Rabbit', sourceKey: 'mobi:b.html'),
      ],
    );
    final session = _UnavailableKf8Session(book);
    await tester.pumpWidget(
      _readerApp(
        book,
        publication: Publication(
          id: _publicationId,
          source: _publication.source,
          title: 'Alice',
          format: PublicationFormat.mobi,
        ),
        sessionFactory: _FixedSessionFactory(session),
        preferences: const TextReadingPreferences(
          mode: TextReadingMode.scroll,
          epubEngine: EpubEngine.original,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(session.requested, [0]);
    await tester.tap(find.byIcon(Icons.skip_next));
    await tester.pumpAndSettle();
    expect(session.requested, [0, 1]);
    await tester.tap(find.text('Return to standard reading'));
    await tester.pumpAndSettle();
    expect(find.byType(EpubOriginalPage), findsNothing);
    expect(find.text('Alice'), findsWidgets);
  });

  testWidgets('原版取消时保留工具栏，接续原文时收起工具栏并可再次唤出', (tester) async {
    const chapter = FlowChapter(
      index: 0,
      title: 'First',
      text: 'Before\nTarget',
      sourceKey: 'epub:a.xhtml#',
    );
    const book = FlowDocument(publicationId: _publicationId, chapters: [chapter]);
    await tester.pumpWidget(
      _readerApp(
        book,
        sessionFactory: _FixedSessionFactory(
          _EvidenceSession(book, scope: 'original-file'),
        ),
        preferences: const TextReadingPreferences(mode: TextReadingMode.scroll),
      ),
    );
    await tester.pumpAndSettle();
    await _showReaderControls(tester);
    final controls = find.byTooltip('Reading settings').hitTestable();
    await tapReaderAction(tester, 'Original layout');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Return to standard reading'));
    await tester.pumpAndSettle();
    expect(controls, findsOneWidget);

    await tapReaderAction(tester, 'Original layout');
    await tester.pumpAndSettle();
    final index = FlowTextIndex(chapter);
    final target = index.text.indexOf('Target');
    Navigator.of(tester.element(find.byType(EpubOriginalPage))).pop(
      TextOffsetLocator(
        chapterIndex: 0,
        offset: 0,
        textRange: index.range(target, target),
      ),
    );
    await tester.pumpAndSettle();
    expect(controls, findsNothing);
    await _showReaderControls(tester);
    expect(controls, findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  for (final (engine, positioned, opens) in [
    (EpubEngine.automatic, true, true),
    (EpubEngine.automatic, false, false),
    (EpubEngine.original, false, true),
    (EpubEngine.standard, true, false),
  ]) {
    testWidgets('EPUB 分窗章按索引选引擎，不整章加载 $engine positioned=$positioned', (
      tester,
    ) async {
      final book = FlowDocument(
        publicationId: _publicationId,
        chapters: [
          FlowChapter(
            index: 0,
            title: 'Map',
            text: '',
            sourceKey: 'epub:map.xhtml#',
            estimatedCharacterCount: 4,
            hasMixedImages: true,
            requiresSpatialLayout: positioned,
          ),
        ],
      );
      final session = _WindowEvidenceSession(book);
      await tester.pumpWidget(
        _readerApp(
          book,
          sessionFactory: _FixedSessionFactory(session),
          preferences: TextReadingPreferences(epubEngine: engine),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byType(EpubOriginalPage),
        opens ? findsOneWidget : findsNothing,
      );
      expect(session.wholeReads, 0);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));
  }

  testWidgets('混合版式自动选择在离开已关闭的原版章节后恢复', (tester) async {
    final book = (await tester.runAsync(() async {
      final dir = await Directory.systemTemp.createTemp('fbooks-mixed-');
      addTearDown(() => dir.delete(recursive: true));
      final file = await File('${dir.path}/mixed.epub')
          .writeAsBytes(mixedLayoutEpubFixture());
      final session =
          await ConvertingFlowReadingSessionFactory(
            legacy: LocalFlowReadingSessionFactory(),
            converter: () async => LocalEpubFlowConversion(
              LocalFlowConversionArtifacts(Directory('${dir.path}/cache')),
            ),
            loadRecords: (_) async => const FlowReadingCompatibilityRecords(),
          ).open(
            Publication(
              id: _publicationId,
              title: 'Layouts',
              source: _publication.source,
              format: PublicationFormat.epub,
              assets: [
                PublicationAsset(
                  id: 'mixed',
                  publicationId: _publicationId,
                  kind: PublicationAssetKind.localFile,
                  location: file.uri,
                ),
              ],
            ),
          );
      try {
        return FlowDocument(
          publicationId: _publicationId,
          chapters: [
            for (var i = 0; i < session.document.chapters.length; i++)
              await session.loadChapter(i),
          ],
        );
      } finally {
        await session.close();
      }
    }))!;
    expect(book.chapters, hasLength(4));
    expect(
      book.chapters[1].layoutFeatures,
      contains(FlowLayoutFeature.verticalWriting),
    );
    expect(
      book.chapters[2].layoutFeatures,
      isNot(contains(FlowLayoutFeature.fixedLayout)),
    );
    expect(
      book.chapters[3].layoutFeatures,
      contains(FlowLayoutFeature.fixedLayout),
    );
    await tester.pumpWidget(
      _readerApp(
        book,
        sessionFactory: _FixedSessionFactory(
          _EvidenceSession(book, scope: 'original-file'),
        ),
        preferences: const TextReadingPreferences(
          epubEngine: EpubEngine.automatic,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final original = find.byType(EpubOriginalPage);
    expect(original, findsNothing);
    for (final index in [1, 2, 3, 0, 3]) {
      await _showReaderControls(tester);
      await tapReaderAction(tester, 'Table of contents');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key('text-reader-toc-$index')));
      await tester.pumpAndSettle();
      if (index == 1 || index == 3) {
        expect(original, findsOneWidget, reason: 'chapter $index');
        expect(tester.widget<EpubOriginalPage>(original).initialChapter, index);
        if (index == 3) {
          // 从原版返回复杂竖排章，不能立刻再次打开原版。
          Navigator.of(tester.element(original))
              .pop(const TextOffsetLocator(chapterIndex: 1, offset: 0));
        } else {
          // 测试书库不提供原件。失败后回到标准阅读，不能立即重开当前章。
          await tester.tap(find.text('Return to standard reading'));
        }
        await tester.pumpAndSettle();
      }
      expect(original, findsNothing);
    }
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('原版原件不可用时可重试，回到标准阅读不会重复打开', (tester) async {
    const book = FlowDocument(
      publicationId: _publicationId,
      chapters: [
        FlowChapter(
          index: 0,
          title: 'Original',
          text: 'Keep this text',
          sourceKey: 'epub:a.xhtml#',
        ),
        FlowChapter(
          index: 1,
          title: 'Other',
          text: 'Other text',
          sourceKey: 'epub:b.xhtml#',
        ),
      ],
    );
    await tester.pumpWidget(
      _readerApp(
        book,
        sessionFactory: _FixedSessionFactory(
          _EvidenceSession(book, scope: 'original-file'),
        ),
        preferences: const TextReadingPreferences(
          epubEngine: EpubEngine.original,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(EpubOriginalPage), findsOneWidget);
    final strings = AppLocalizations.of(
      tester.element(find.byType(EpubOriginalPage)),
    );
    expect(find.text(strings.epubOriginalFailed), findsOneWidget);
    await tester.tap(find.text(strings.retry));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('epub-original-tools')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(strings.tableOfContents));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('text-reader-toc-1')));
    await tester.pumpAndSettle();
    expect(find.text('Other'), findsOneWidget);
    await tester.tap(find.byTooltip(strings.previousChapter));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(strings.nextChapter));
    await tester.pumpAndSettle();
    expect(find.text('Other'), findsOneWidget);
    await tester.tap(find.text(strings.epubStandard));
    await tester.pumpAndSettle();
    expect(find.byType(EpubOriginalPage), findsNothing);
    expect(find.text('Keep this text', findRichText: true), findsWidgets);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('原版跨章搜索进入目标章节，无法核对时书签不冒用旧位置', (tester) async {
    const book = FlowDocument(
      publicationId: _publicationId,
      chapters: [
        FlowChapter(index: 0, title: 'First', text: 'One', sourceKey: 'epub:a#'),
        FlowChapter(index: 1, title: 'Second', text: 'Two', sourceKey: 'epub:b#'),
      ],
    );
    await tester.pumpWidget(
      _readerApp(
        book,
        sessionFactory: _FixedSessionFactory(
          _EvidenceSession(book, scope: 'original-file'),
        ),
        preferences: const TextReadingPreferences(epubEngine: EpubEngine.original),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> openTool(String label) async {
      await tester.tap(find.byKey(const Key('epub-original-tools')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }
    await openTool('Search in book');
    final search = tester.widget<ReaderSearchPanel>(
      find.byType(ReaderSearchPanel),
    ).controller;
    await tester.runAsync(() async {
      search.submit('Two');
      while (search.searching) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
    });
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('reader-search-hit-0')));
    await tester.pumpAndSettle();
    expect(find.text('Second'), findsOneWidget);
    expect(find.byType(EpubOriginalPage), findsOneWidget);
    await openTool('Bookmarks');
    final panel = tester.widget<ReaderBookmarksPanel>(
      find.byType(ReaderBookmarksPanel),
    );
    expect(panel.defaultName(), 'Second');
    expect(panel.currentLocator(), isNull);
    await tester.tap(find.byTooltip('Add bookmark'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('bookmark-name')), findsNothing);
    expect(find.text('Wait until the current reading position is available.'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets('原版从书签进入第二章编辑跨章批注，再从批注列表返回首段', (tester) async {
    const book = FlowDocument(
      publicationId: _publicationId,
      chapters: [
        FlowChapter(index: 0, title: 'First', text: '山川草木', sourceKey: 'epub:a#'),
        FlowChapter(index: 1, title: 'Second', text: '春夏秋冬', sourceKey: 'epub:b#'),
      ],
    );
    final session = _EvidenceSession(book, scope: 'original-file');
    final locator = TextMultiChapterLocator([
      for (final chapter in book.chapters)
        TextOffsetLocator(
          chapterIndex: chapter.index,
          chapterId: chapter.sourceKey,
          offset: 0,
          textRange: FlowTextIndex(chapter).range(
            chapter.index == 0 ? 2 : 0,
            chapter.index == 0 ? 4 : 2,
          ),
        ),
    ]);
    final captured = (await AnnotationResolver(
      reader: FlowAnnotationEvidenceReader(session),
      codec: const JsonAnnotationAnchorProofCodec(),
    ).capture(publicationId: _publicationId, locator: locator))!;
    final notes = MemoryReadingAnnotations();
    notes.items.add(
      ReadingAnnotation(
        id: 'multi',
        publicationId: _publicationId,
        locator: locator,
        quote: captured.quote,
        anchorProof: captured.anchorProof,
        color: AnnotationColor.yellow,
        note: '四季',
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
      ),
    );
    await tester.pumpWidget(
      _readerApp(
        book,
        sessionFactory: _FixedSessionFactory(session),
        annotationRepository: notes,
        bookmarks: [
          ReadingBookmark(
            id: 'spring',
            publicationId: _publicationId,
            name: '春',
            locator: locator.ranges.last,
            createdAt: DateTime.utc(2026),
          ),
        ],
        preferences: const TextReadingPreferences(epubEngine: EpubEngine.original),
      ),
    );
    await tester.pumpAndSettle();
    EpubOriginalPage page() =>
        tester.widget<EpubOriginalPage>(find.byType(EpubOriginalPage));
    EpubOriginalPosition mapping(FlowChapter chapter) =>
        EpubOriginalPosition.match(chapter, (
          body: chapter.text,
          start: 0,
          scroll: (0, 0),
          size: (400, 800),
        ))!;
    await tester.tap(find.byKey(const Key('epub-original-tools')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bookmarks'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('spring')));
    await tester.pumpAndSettle();
    expect(find.text('Second'), findsOneWidget);
    final second = mapping(book.chapters.last);
    final hit = second.matchingHighlights(page().highlights, [(0, 2)]).single;
    final edit = page().onEdit!(hit);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('annotation-color-blue')));
    await tester.enterText(find.byKey(const Key('annotation-note')), '春夏');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    await edit;
    expect(notes.items.single.locator, same(locator));
    expect(notes.items.single.anchorProof, captured.anchorProof);
    expect(notes.items.single.note, '春夏');
    final blue = AnnotationColor.blue.index;
    expect(second.highlights(page().highlights), [0, 2, blue]);
    await tester.tap(find.byTooltip('Annotations'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('multi')));
    await tester.pumpAndSettle();
    expect(find.text('First'), findsOneWidget);
    expect(mapping(book.chapters.first).highlights(page().highlights), [2, 4, blue]);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('原版选文创建批注后可在原版内改色、编辑和删除，投影同步更新', (tester) async {
    const chapter = FlowChapter(
      index: 0,
      title: 'Body',
      text: '山川草木春夏秋冬',
      sourceKey: 'epub:a.xhtml#',
    );
    const book = FlowDocument(publicationId: _publicationId, chapters: [chapter]);
    final notes = MemoryReadingAnnotations();
    await tester.pumpWidget(
      _readerApp(
        book,
        sessionFactory: _FixedSessionFactory(
          _EvidenceSession(book, scope: 'original-file'),
        ),
        annotationRepository: notes,
        preferences: const TextReadingPreferences(epubEngine: EpubEngine.original),
      ),
    );
    await tester.pumpAndSettle();
    EpubOriginalPage page() =>
        tester.widget<EpubOriginalPage>(find.byType(EpubOriginalPage));
    final locator = TextOffsetLocator(
      chapterIndex: 0,
      chapterId: chapter.sourceKey,
      offset: 0,
      textRange: FlowTextIndex(chapter).range(2, 4),
    );
    await page().onAnnotate!(locator, '错误引文', false);
    await tester.pumpAndSettle();
    expect(notes.items, isEmpty);
    final create = page().onAnnotate!(locator, '草木', true);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('annotation-note')), '初稿');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    await create;
    final proof = notes.items.single.anchorProof;
    expect(proof, isNotNull);
    expect(page().highlights.single.annotation!.note, '初稿');
    final originalHit = page().highlights.single as ResolvedReadingHighlight;
    final edit = page().onEdit!(originalHit);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('annotation-color-blue')));
    await tester.enterText(find.byKey(const Key('annotation-note')), '修订');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    await edit;
    final edited = page().highlights.single as ResolvedReadingHighlight;
    expect(edited.color, AnnotationColor.blue);
    expect(edited.annotation.note, '修订');
    expect(edited.annotation.anchorProof, proof);
    await page().onEdit!(originalHit);
    expect(find.byKey(const Key('annotation-note')), findsNothing);
    await tester.tap(find.byTooltip('Annotations'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(page().highlights, isEmpty);
    expect(notes.items, isEmpty);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('原版接续更新书签候选位置，重开后放弃接续仍保留批注和原位置', (tester) async {
    final chapter = FlowChapter(
      index: 0,
      title: 'Original',
      text: '山川草木春夏秋冬' * 600,
      sourceKey: 'epub:a.xhtml#',
    );
    final book = FlowDocument(publicationId: _publicationId, chapters: [chapter]);
    final progress = _ReadingProgressRepository();
    final index = FlowTextIndex(chapter);
    final locator = TextOffsetLocator(
      chapterIndex: 0,
      offset: 0,
      textRange: index.range(3100, 3104),
    );
    final evidence = _EvidenceSession(book, scope: 'original-file');
    final captured = (await AnnotationResolver(
      reader: FlowAnnotationEvidenceReader(evidence),
      codec: const JsonAnnotationAnchorProofCodec(),
    ).capture(publicationId: _publicationId, locator: locator))!;
    await evidence.close();
    final note = ReadingAnnotation(
      id: 'note',
      publicationId: _publicationId,
      locator: locator,
      quote: captured.quote,
      anchorProof: captured.anchorProof,
      color: AnnotationColor.yellow,
      note: '四季',
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
    );
    final annotations = MemoryReadingAnnotations()..items.add(note);
    Widget reader(_ReadingProgressRepository repository) => _readerApp(
      book,
      sessionFactory: _FixedSessionFactory(
        _EvidenceSession(book, scope: 'original-file'),
      ),
      progressRepository: repository,
      annotationRepository: annotations,
      preferences: const TextReadingPreferences(epubEngine: EpubEngine.original),
    );
    await tester.pumpWidget(reader(progress));
    await tester.pumpAndSettle();
    final range = index.range(3100, 3100);
    Navigator.of(tester.element(find.byType(EpubOriginalPage))).pop(
      TextOffsetLocator(
        chapterIndex: 0,
        chapterId: chapter.sourceKey,
        offset: 0,
        textRange: range,
      ),
    );
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 450));
    final saved = progress.saved!.locator as TextOffsetLocator;
    expect(saved.textRange!.chapterKey, chapter.sourceKey);
    expect(saved.textRange!.start, 3100);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    await tester.pumpWidget(reader(
      _ReadingProgressRepository(pending: Future.value(progress.saved)),
    ));
    await tester.pumpAndSettle();
    final original = tester.widget<EpubOriginalPage>(find.byType(EpubOriginalPage));
    expect(original.initialPosition?.textRange?.start, 3100);
    Navigator.of(tester.element(find.byType(EpubOriginalPage))).pop();
    await tester.pumpAndSettle();
    final painted = tester
        .widgetList<FlowChapterRenderer>(find.byType(FlowChapterRenderer))
        .where((view) => !view.previewOnly)
        .expand((view) => view.annotations);
    expect(painted.map((item) => item.annotation?.id).toSet(), {'note'});
    expect(annotations.items.single, same(note));
    await _showReaderControls(tester);
    await tapReaderAction(tester, 'Bookmarks');
    await tester.pumpAndSettle();
    final panel = tester.widget<ReaderBookmarksPanel>(
      find.byType(ReaderBookmarksPanel),
    );
    final candidate = panel.currentLocator() as TextOffsetLocator;
    expect(candidate.textRange?.chapterKey, chapter.sourceKey);
    expect(candidate.textRange?.start, 3100);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadSourcePreviewFonts);
  const fixedHtml =
      '<meta name="viewport" content="width=400,height=600">'
      '<p style="position:absolute;left:20px;top:450px">First</p>'
      '<p style="position:absolute;left:20px;top:30px">Second</p>';
  final fixedBook = FlowDocument(
    publicationId: _publicationId,
    chapters: [
      for (var i = 0; i < 3; i++)
        FlowChapter(
          index: i,
          title: 'Sheet $i',
          sourceKey: 'epub:$i.xhtml#',
          text: 'FirstSecond',
          layoutFeatures: const {FlowLayoutFeature.fixedLayout},
          fixedLayoutHtml: i == 2 ? '<p>FirstSecond</p>' : fixedHtml,
        ),
    ],
  );
  final fixedReader = find.byKey(const Key('epub-fixed-reader'));
  for (final size in [
    const Size(390, 844),
    const Size(800, 1000),
    const Size(1280, 800),
  ]) {
    testWidgets(
      'fixed reader restores original text and falls back by chapter at $size',
      (tester) async {
        await _setWindowSize(tester, size);
        const preferences = TextReadingPreferences(
          epubPageLayout: EpubPageLayout.automatic,
        );
        final progress = _ReadingProgressRepository();
        await tester.pumpWidget(
          _readerApp(
            fixedBook,
            preferences: preferences,
            progressRepository: progress,
          ),
        );
        await tester.pumpAndSettle();
        expect(fixedReader, findsOneWidget);
        await tester.drag(fixedReader, const Offset(-170, 0));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Second', findRichText: true));
        await tester.pump(kDoubleTapTimeout);
        await tester.pumpAndSettle();
        await tester.pump(const Duration(milliseconds: 450));
        final saved = progress.saved!.locator as TextOffsetLocator;
        expect(saved.chapterIndex, 1);
        expect(saved.textRange!.start, 5);
        expect(saved.textRange!.chapterKey, 'epub:1.xhtml#');
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
        final restored = _ReadingProgressRepository(
          pending: Future.value(progress.saved),
        );
        await tester.pumpWidget(
          _readerApp(
            fixedBook,
            preferences: preferences,
            progressRepository: restored,
          ),
        );
        await tester.pumpAndSettle();
        await tester.pump(const Duration(milliseconds: 450));
        expect(
          (restored.saved!.locator as TextOffsetLocator).textRange!.start,
          5,
        );
        await tester.drag(fixedReader, const Offset(-170, 0));
        await tester.pumpAndSettle();
        expect(fixedReader, findsNothing);
        expect(find.byType(FlowContentViewport), findsWidgets);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'fixed reader requires explicit preference for compatibility markup',
    (tester) async {
      final book = FlowDocument(
        publicationId: _publicationId,
        chapters: [
          const FlowChapter(
            index: 0,
            title: 'Compatible',
            text: 'FirstSecond',
            sourceKey: 'epub:legacy.xhtml#',
            layoutFeatures: {FlowLayoutFeature.fixedLayout},
            transitionalHtml: fixedHtml,
          ),
        ],
      );
      await tester.pumpWidget(
        _readerApp(
          book,
          preferences: const TextReadingPreferences(
            epubPageLayout: EpubPageLayout.automatic,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(fixedReader, findsNothing);
      await _showReaderControls(tester);
      await tapReaderAction(tester, 'Reading settings');
      await tester.pumpAndSettle();
      final field = find.byKey(const Key('epub-page-layout'));
      await tester.ensureVisible(field);
      await tester.tap(field);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Prefer fixed layout').last);
      await tester.pumpAndSettle();
      expect(fixedReader, findsOneWidget);
      await tester.tap(field);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reflowable').last);
      await tester.pumpAndSettle();
      expect(fixedReader, findsNothing);
      expect(find.byType(FlowContentViewport), findsOneWidget);
    },
  );

  testWidgets(
    'fixed reader magnifies ambiguous text without guessing the locator',
    (tester) async {
      await _setWindowSize(tester, const Size(800, 600));
      final book = FlowDocument(
        publicationId: _publicationId,
        chapters: [
          const FlowChapter(
            index: 0,
            title: 'Tiny',
            text: 'AB',
            sourceKey: 'epub:tiny.xhtml#',
            layoutFeatures: {FlowLayoutFeature.fixedLayout},
            fixedLayoutHtml:
                '<meta name="viewport" content="width=800,height=600">'
                '<p style="position:absolute;left:383px;top:292px">A</p>'
                '<p style="position:absolute;left:400px;top:292px">B</p>',
          ),
        ],
      );
      final progress = _ReadingProgressRepository();
      await tester.pumpWidget(
        _readerApp(
          book,
          progressRepository: progress,
          preferences: const TextReadingPreferences(
            epubPageLayout: EpubPageLayout.automatic,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 450));
      await tester.longPressAt(const Offset(399.5, 300));
      await tester.pumpAndSettle();
      expect(find.byType(CloseButton), findsNothing);
      expect(find.text('Copy'), findsNothing);
      expect(find.text('Zoom in to select between nearby passages.'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      final original = progress.saved;
      final target = find.text('B', findRichText: true);
      await tester.tapAt(tester.getTopLeft(target) + const Offset(1, 5));
      await tester.pump(kDoubleTapTimeout);
      await tester.pumpAndSettle();
      expect(find.byType(CloseButton), findsOneWidget);
      await tester.tapAt(tester.getTopLeft(target) + const Offset(1, 5));
      await tester.pumpAndSettle();
      expect(
        find.text('Zoom in to select between nearby passages.'),
        findsOneWidget,
      );
      await tester.tap(find.byType(CloseButton));
      await tester.pumpAndSettle();
      expect(progress.saved, same(original));
      // 页面中心正好是 B，长按空白进入预览，再验证预览中的定位。
      await tester.longPressAt(
        tester.getCenter(fixedReader) + const Offset(0, 80),
      );
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 450));
      expect(
        (progress.saved!.locator as TextOffsetLocator).textRange!.start,
        1,
      );
    },
  );

  Future<void> doubleTapFixed(WidgetTester tester, Offset point) async {
    await tester.tapAt(point);
    await tester.pump(const Duration(milliseconds: 80));
    await tester.tapAt(point);
    await tester.pump(kDoubleTapTimeout);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'fixed reader keeps one Chinese character while dragging either way',
    (tester) async {
      await _setWindowSize(tester, const Size(390, 844));
      await tester.pumpWidget(
        _readerApp(
          const FlowDocument(
            publicationId: _publicationId,
            chapters: [
              FlowChapter(
                index: 0,
                title: 'Words',
                sourceKey: 'epub:words.xhtml#',
                text: '甲乙丙丁戊己庚辛',
                layoutFeatures: {FlowLayoutFeature.fixedLayout},
                fixedLayoutHtml:
                    '<meta name="viewport" content="width=800,height=1000">'
                    '<p style="position:absolute;left:336px;top:400px">甲乙丙丁戊己庚辛</p>',
              ),
            ],
          ),
          preferences: const TextReadingPreferences(
            epubPageLayout: EpubPageLayout.fixed,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final word = find.text('甲乙丙丁戊己庚辛', findRichText: true);
      await doubleTapFixed(tester, tester.getCenter(word));
      final paragraph = tester.renderObject<RenderParagraph>(word);
      Offset at(int i) => paragraph.localToGlobal(
        paragraph
            .getBoxesForSelection(
              TextSelection(baseOffset: i, extentOffset: i + 1),
            )
            .single
            .toRect()
            .center,
      );
      await tester.longPressAt(at(3));
      await tester.pumpAndSettle();
      final selected =
          tester
                  .widgetList<SelectionContainer>(
                    find.byType(SelectionContainer),
                  )
                  .firstWhere((view) => view.child is Listener)
                  .delegate!
              as StaticSelectionContainerDelegate;
      final first = selected.value.startSelectionPoint!;
      final origin = MatrixUtils.transformPoint(
        selected.getTransformTo(null),
        first.localPosition,
      );
      final handle =
          origin -
          cupertinoTextSelectionHandleControls.getHandleAnchor(
            first.handleType,
            first.lineHeight,
          ) +
          cupertinoTextSelectionHandleControls
              .getHandleSize(first.lineHeight)
              .center(Offset.zero);
      final left = await tester.startGesture(handle);
      await left.moveBy(const Offset(-22, 0));
      await tester.pump();
      await left.moveBy(Offset(at(1).dx - at(3).dx + 22, 0));
      await left.up();
      await tester.pumpAndSettle();
      expect(selected.getSelectedContent()?.plainText, '乙丙丁');
      final last = selected.value.endSelectionPoint!;
      final rightHandle =
          MatrixUtils.transformPoint(
            selected.getTransformTo(null),
            last.localPosition,
          ) -
          cupertinoTextSelectionHandleControls.getHandleAnchor(
            last.handleType,
            last.lineHeight,
          ) +
          cupertinoTextSelectionHandleControls
              .getHandleSize(last.lineHeight)
              .center(Offset.zero);
      final right = await tester.startGesture(rightHandle);
      await right.moveBy(at(1) - at(4));
      await tester.pump();
      await right.moveBy(at(6) - at(1));
      await right.up();
      await tester.pumpAndSettle();
      expect(selected.getSelectedContent()?.plainText, '乙丙丁戊己');
      await tester.tapAt(tester.getCenter(fixedReader));
      await tester.pumpAndSettle();
      final finger = await tester.startGesture(at(3));
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 20));
      await tester.pumpAndSettle();
      final live =
          tester
                  .widgetList<SelectionContainer>(
                    find.byType(SelectionContainer),
                  )
                  .firstWhere((view) => view.child is Listener)
                  .delegate!
              as StaticSelectionContainerDelegate;
      expect(live.getSelectedContent()?.plainText, '丁');
      for (final x in [0.45, -0.46, -0.53, 0.53]) {
        await finger.moveTo(at(3) + (at(4) - at(3)) * x);
        await tester.pump();
        expect(
          live.getSelectedContent()?.plainText,
          contains('丁'),
          reason: 'drift $x',
        );
      }
      for (final i in [4, 3, 2, 1, 3, 5]) {
        await finger.moveTo(at(i));
        await tester.pump();
        expect(
          live.getSelectedContent()?.plainText,
          contains('丁'),
          reason: 'at $i',
        );
      }
      await finger.up();
      await tester.pumpAndSettle();
      expect(live.getSelectedContent()?.plainText, '丁戊己');
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'fixed reader extends a selection after zoom and copies the range',
    (tester) async {
      final writes = <Object?>[];
      var feedback = 0;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'HapticFeedback.vibrate') feedback++;
          if (call.method == 'Clipboard.setData') writes.add(call.arguments);
          return null;
        },
      );
      await _setWindowSize(tester, const Size(560, 844));
      await tester.pumpWidget(
        _readerApp(
          FlowDocument(
            publicationId: _publicationId,
            chapters: const [
              FlowChapter(
                index: 0,
                title: 'Words',
                sourceKey: 'epub:words.xhtml#',
                text: 'A river flows',
                layoutFeatures: {FlowLayoutFeature.fixedLayout},
                fixedLayoutHtml:
                    '<meta name="viewport" content="width=560,height=600">'
                    '<p style="position:absolute;left:176px;top:160px">A river flows</p>',
              ),
            ],
          ),
          preferences: const TextReadingPreferences(
            epubPageLayout: EpubPageLayout.fixed,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final word = find.text('A river flows', findRichText: true);
      final width = tester.getRect(word).width;
      await doubleTapFixed(tester, tester.getCenter(word));
      expect(tester.getRect(word).width, greaterThan(width));
      final paragraph = tester.renderObject<RenderParagraph>(word);
      final last = paragraph
          .getBoxesForSelection(
            const TextSelection(baseOffset: 6, extentOffset: 7),
          )
          .single
          .toRect();
      await tester.longPressAt(
        paragraph.localToGlobal(last.centerRight - const Offset(1, 0)),
      );
      await tester.pumpAndSettle();
      expect(find.byType(CloseButton), findsNothing);
      await tester.tap(find.text('Copy'));
      await tester.pumpAndSettle();
      expect(writes, [
        {'text': 'river'},
      ]);
      expect(tester.getRect(word).width, greaterThan(width));
      // Redmi 上偏出行框约 4 个逻辑像素就会误开全屏预览。
      final bounds = tester.getRect(word);
      for (final y in [bounds.top - 5, bounds.bottom + 5]) {
        await tester.longPressAt(
          Offset(paragraph.localToGlobal(last.center).dx, y),
        );
        await tester.pumpAndSettle();
        expect(find.byType(CloseButton), findsNothing);
        await tester.tap(find.text('Copy'));
        await tester.pumpAndSettle();
        expect(writes.last, {'text': 'river'});
      }
      expect(writes, hasLength(3));
      await tester.longPressAt(paragraph.localToGlobal(last.center));
      await tester.pumpAndSettle();
      final delegate =
          tester
                  .widgetList<SelectionContainer>(
                    find.byType(SelectionContainer),
                  )
                  .firstWhere((view) => view.child is Listener)
                  .delegate!
              as StaticSelectionContainerDelegate;
      final beforePan = delegate.value.endSelectionPoint!.localPosition;
      final blank = tester.getRect(fixedReader).bottomCenter - const Offset(0, 80);
      await tester.dragFrom(blank, const Offset(-65, -45));
      await tester.pumpAndSettle();
      final delta = tester.getRect(word).center - bounds.center;
      expect(delta.dx, lessThan(0));
      expect(delta.dy, lessThan(0));
      expect(delegate.getSelectedContent()?.plainText, 'river');
      expect(delegate.value.endSelectionPoint!.localPosition, beforePan + delta);
      await tester.dragFrom(blank, const Offset(65, 45));
      await tester.pumpAndSettle();
      final controls =
          Theme.of(tester.element(word)).platform == TargetPlatform.iOS
          ? cupertinoTextSelectionHandleControls
          : materialTextSelectionHandleControls;
      Future<void> moveHandle(bool start, int to, double drift) async {
        final endpoint = (start
            ? delegate.value.startSelectionPoint
            : delegate.value.endSelectionPoint)!;
        final origin = MatrixUtils.transformPoint(
          delegate.getTransformTo(null),
          endpoint.localPosition,
        );
        final handle =
            origin -
            controls.getHandleAnchor(endpoint.handleType, endpoint.lineHeight) +
            controls.getHandleSize(endpoint.lineHeight).center(Offset.zero);
        final dx = bounds.left + bounds.width * to / 13 - origin.dx;
        final drag = await tester.startGesture(handle);
        await drag.moveBy(Offset(dx.sign * 24, 0));
        await tester.pump();
        await drag.moveBy(Offset(dx - dx.sign * 24, drift));
        await tester.pump();
        await drag.up();
        await tester.pumpAndSettle();
        expect(tester.getRect(word), bounds);
      }

      await moveHandle(false, 13, 0);
      expect(delegate.getSelectedContent()?.plainText, 'river flows');
      await moveHandle(false, 7, 17);
      expect(delegate.getSelectedContent()?.plainText, 'river');
      await moveHandle(true, 0, -16);
      expect(delegate.getSelectedContent()?.plainText, 'A river');
      await moveHandle(true, 2, 15);
      expect(delegate.getSelectedContent()?.plainText, 'river');
      await moveHandle(false, 13, 0);
      await tester.tap(find.text('Copy'));
      await tester.pumpAndSettle();
      expect(writes.last, {'text': 'river flows'});
      if (Theme.of(tester.element(word)).platform == TargetPlatform.iOS) {
        await tester.tapAt(tester.getCenter(fixedReader));
        await tester.pumpAndSettle();
      }
      feedback = 0;
      final finger = await tester.startGesture(
        paragraph.localToGlobal(last.center),
      );
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 20));
      await tester.pumpAndSettle();
      expect(feedback, 1);
      expect(find.byType(RawMagnifier), findsOneWidget);
      expect(find.text('Copy'), findsNothing);
      await finger.moveTo(bounds.centerRight - const Offset(8, 0));
      await tester.pumpAndSettle();
      final live =
          tester
                  .widgetList<SelectionContainer>(
                    find.byType(SelectionContainer),
                  )
                  .firstWhere((view) => view.child is Listener)
                  .delegate!
              as StaticSelectionContainerDelegate;
      expect(live.getSelectedContent()?.plainText, 'river flows');
      expect(feedback, 1);
      expect(find.byType(RawMagnifier), findsOneWidget);
      expect(find.text('Copy'), findsNothing);
      await finger.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      expect(live.getSelectedContent()?.plainText, 'river flows');
      final first = live.value.startSelectionPoint!;
      final left =
          MatrixUtils.transformPoint(
            live.getTransformTo(null),
            first.localPosition,
          ) -
          controls.getHandleAnchor(first.handleType, first.lineHeight) +
          controls.getHandleSize(first.lineHeight).center(Offset.zero);
      final immediate = await tester.startGesture(left);
      await immediate.moveBy(const Offset(-30, 0));
      await tester.pump();
      await immediate.moveBy(const Offset(-36, -4));
      await immediate.up();
      await tester.pumpAndSettle();
      expect(find.byType(RawMagnifier), findsNothing);
      expect(live.getSelectedContent()?.plainText, 'A river flows');
      expect(find.text('Copy'), findsOneWidget);
      await tester.tapAt(tester.getCenter(fixedReader));
      await tester.pumpAndSettle();
      await tester.longPressAt(paragraph.localToGlobal(last.center));
      await tester.pumpAndSettle();
      await tester.tapAt(tester.getCenter(fixedReader));
      await tester.pumpAndSettle();
      expect(find.text('Copy'), findsNothing);
      expect(
        find.descendant(of: fixedReader, matching: find.byType(SelectionArea)),
        findsNothing,
      );
      final cancelled = await tester.startGesture(
        paragraph.localToGlobal(last.center),
      );
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 20));
      await tester.pumpAndSettle();
      expect(find.byType(RawMagnifier), findsOneWidget);
      await cancelled.cancel();
      await tester.pumpAndSettle();
      expect(find.byType(RawMagnifier), findsNothing);
      expect(find.text('Copy'), findsNothing);
      await tester.drag(fixedReader, const Offset(-100, 0));
      await tester.pumpAndSettle();
      expect(tester.getCenter(word).dx, lessThan(bounds.center.dx));
      await tester.longPress(fixedReader);
      await tester.pumpAndSettle();
      expect(find.byType(CloseButton), findsOneWidget);
    },
    variant: TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );

  testWidgets('fixed reader zooms at a word without selecting or turning', (
    tester,
  ) async {
    await _setWindowSize(tester, const Size(160, 390));
    final progress = _ReadingProgressRepository();
    await tester.pumpWidget(
      _readerApp(
        fixedBook,
        progressRepository: progress,
        preferences: const TextReadingPreferences(
          epubPageLayout: EpubPageLayout.fixed,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 450));
    final word = find.text('Second', findRichText: true);
    final point = tester.getCenter(word);
    final width = tester.getRect(word).width;
    await doubleTapFixed(tester, point);
    await tester.pump(const Duration(milliseconds: 450));
    expect(tester.getRect(word).width, closeTo(width * 2.5, 0.01));
    expect((progress.saved!.locator as TextOffsetLocator).textRange!.start, 0);
    await tester.tapAt(const Offset(150, 190));
    await tester.pump(kDoubleTapTimeout);
    await tester.pumpAndSettle();
    await tester.tap(word);
    await tester.pump(kDoubleTapTimeout);
    await tester.pump(const Duration(milliseconds: 450));
    final saved = progress.saved!.locator as TextOffsetLocator;
    expect(saved.chapterIndex, 0);
    expect(saved.textRange!.start, 5);
    expect(saved.textRange!.end, 11);
    await tester.drag(fixedReader, const Offset(-120, 0));
    await tester.pumpAndSettle();
    expect(tester.getCenter(word).dx, lessThan(point.dx));
    expect((progress.saved!.locator as TextOffsetLocator).chapterIndex, 0);
    await doubleTapFixed(tester, tester.getCenter(fixedReader));
    expect(tester.getCenter(word), point);
    await tester.drag(fixedReader, const Offset(-120, 0));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 450));
    expect((progress.saved!.locator as TextOffsetLocator).chapterIndex, 1);
  });

  testWidgets(
    'fixed reader fits width, pans down and resets to the selected fit',
    (tester) async {
      await _setWindowSize(tester, const Size(840, 400));
      await tester.pumpWidget(
        _readerApp(
          fixedBook,
          preferences: const TextReadingPreferences(
            epubPageLayout: EpubPageLayout.fixed,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final top = find.text('Second', findRichText: true);
      final bottom = find.text('First', findRichText: true);
      final start = tester.getCenter(top);
      await _showReaderControls(tester);
      await tapReaderAction(tester, 'Fit width');
      await tester.pumpAndSettle();
      final fitted = tester.getCenter(top);
      expect(fitted.dx, lessThan(start.dx));
      expect(tester.getCenter(bottom).dy, greaterThan(400));
      await tester.drag(fixedReader, const Offset(54, -800));
      await tester.pumpAndSettle();
      expect(tester.getCenter(bottom).dy, lessThan(400));
      await tapReaderAction(tester, 'Reset zoom');
      await tester.pumpAndSettle();
      expect(tester.getCenter(top), fitted);
      await tapReaderAction(tester, 'Fit page');
      await tester.pumpAndSettle();
      expect(tester.getCenter(top), start);
    },
  );

  for (final mode in [TextReadingMode.scroll, TextReadingMode.paged]) {
    testWidgets('fixed reader pinch and pan preserve location in $mode', (
      tester,
    ) async {
      await _setWindowSize(tester, const Size(390, 700));
      final progress = _ReadingProgressRepository();
      await tester.pumpWidget(
        _readerApp(
          fixedBook,
          progressRepository: progress,
          preferences: TextReadingPreferences(
            mode: mode,
            epubPageLayout: EpubPageLayout.fixed,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final center = tester.getCenter(fixedReader);
      final word = find.text('First', findRichText: true);
      final width = tester.getRect(word).width;
      final a = await tester.startGesture(center - const Offset(40, 0));
      final b = await tester.startGesture(center + const Offset(40, 0));
      for (var i = 0; i < 4; i++) {
        await a.moveBy(const Offset(-18, 0));
        await b.moveBy(const Offset(18, 0));
        await tester.pump();
      }
      await a.up();
      await b.up();
      await tester.pumpAndSettle();
      expect(tester.getRect(word).width, greaterThan(width * 1.5));
      final after = tester.getCenter(word);
      await tester.drag(fixedReader, const Offset(0, -420));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 450));
      expect(tester.getCenter(word).dy, lessThan(after.dy));
      expect((progress.saved!.locator as TextOffsetLocator).chapterIndex, 0);
      await doubleTapFixed(tester, center);
      expect(tester.getRect(word).width, closeTo(width, 0.01));
    });
  }

  testWidgets(
    'fixed reader pans across a tall page after zooming a width-fitted strip',
    (tester) async {
      await _setWindowSize(tester, const Size(840, 400));
      final progress = _ReadingProgressRepository();
      await tester.pumpWidget(
        _readerApp(
          fixedBook,
          progressRepository: progress,
          preferences: const TextReadingPreferences(
            mode: TextReadingMode.scroll,
            epubPageLayout: EpubPageLayout.fixed,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _showReaderControls(tester);
      await tapReaderAction(tester, 'Fit width');
      await tester.pumpAndSettle();
      final word = find.text('First', findRichText: true);
      final point = tester.getCenter(word);
      expect(point.dy, greaterThan(400));
      final center = tester.getCenter(fixedReader);
      await doubleTapFixed(tester, center);
      await tester.drag(fixedReader, const Offset(500, -1450));
      await tester.pumpAndSettle();
      expect(tester.getCenter(word).dy, inInclusiveRange(0, 400));
      expect(tester.getCenter(word).dx, inInclusiveRange(0, 840));
      await doubleTapFixed(tester, center);
      expect(tester.getCenter(word), point);
      await tester.drag(fixedReader, const Offset(0, -760));
      await tester.pumpAndSettle();
      final scrolled = tester.getCenter(word);
      expect(scrolled.dy, inInclusiveRange(0, 400));
      await tester.longPress(word);
      await tester.pumpAndSettle();
      expect(find.text('Copy'), findsOneWidget);
      expect(tester.getCenter(word), scrolled);
      await tester.tapAt(center);
      await tester.pumpAndSettle();
      expect(tester.getCenter(word), scrolled);
      expect((progress.saved!.locator as TextOffsetLocator).chapterIndex, 0);
    },
  );

  testWidgets('fixed reader scroll commits only the visible chapter', (
    tester,
  ) async {
    final progress = _ReadingProgressRepository();
    await tester.pumpWidget(
      _readerApp(
        fixedBook,
        progressRepository: progress,
        preferences: const TextReadingPreferences(
          epubPageLayout: EpubPageLayout.fixed,
          mode: TextReadingMode.scroll,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 450));
    expect((progress.saved!.locator as TextOffsetLocator).chapterIndex, 0);
    await tester.drag(fixedReader, const Offset(0, -450));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 450));
    expect((progress.saved!.locator as TextOffsetLocator).chapterIndex, 1);
    await tester.drag(fixedReader, const Offset(0, 450));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 450));
    expect((progress.saved!.locator as TextOffsetLocator).chapterIndex, 0);
  });

  testWidgets('fixed reader skips only the displayed partner in landscape', (
    tester,
  ) async {
    await _setWindowSize(tester, const Size(1280, 800));
    final png = image.encodePng(image.Image(width: 60, height: 80));
    final book = FlowDocument(
      publicationId: _publicationId,
      chapters: [
        for (var i = 0; i < 3; i++)
          FlowChapter(
            index: i,
            title: 'Page $i',
            sourceKey: 'epub:$i.xhtml#',
            text: '',
            layoutFeatures: const {FlowLayoutFeature.fixedLayout},
            fixedLayoutHtml: '<html><head><meta name="viewport" content="width=60,height=80"/></head><body><img src="page.png"/></body></html>',
            blocks: [FlowBlock.image(png)],
          ),
      ],
    );
    final progress = _ReadingProgressRepository();
    await tester.pumpWidget(
      _readerApp(
        book,
        progressRepository: progress,
        sessionFactory: _FixedSessionFactory(_SpreadSession(book)),
        preferences: const TextReadingPreferences(
          epubPageLayout: EpubPageLayout.automatic,
          doublePage: true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('epub-fixed-spread')), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 450));
    expect(progress.saved!.progression, closeTo(2 / 3, 0.0001));
    expect((progress.saved!.locator as TextOffsetLocator).chapterIndex, 0);
    await tester.drag(fixedReader, const Offset(-200, 0));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 450));
    expect((progress.saved!.locator as TextOffsetLocator).chapterIndex, 2);
    expect(find.byKey(const Key('epub-fixed-spread')), findsNothing);
    expect(find.text('You have reached the end of the book'), findsNothing);
    await _showReaderControls(tester);
    expect(find.text('You have reached the end of the book'), findsOneWidget);
  });

  for (final (size, multiple) in [
    (const Size(390, 844), false),
    (const Size(800, 1000), true),
    (const Size(1280, 800), false),
  ]) {
    testWidgets('fixed layout preview navigates by source range at $size', (
      tester,
    ) async {
      await _setWindowSize(tester, size);
      const chapter = FlowChapter(
        index: 0,
        sourceKey: 'page.xhtml',
        title: 'Page',
        text: 'FirstSecond',
        layoutFeatures: {FlowLayoutFeature.fixedLayout},
        transitionalHtml:
            '<meta name="viewport" content="width=400,height=600">'
            '<p style="position:absolute;left:20px;top:450px">First</p>'
            '<p style="position:absolute;left:20px;top:30px">Second</p>',
      );
      await tester.pumpWidget(
        _readerApp(
          FlowDocument(
            publicationId: _publicationId,
            chapters: [
              chapter,
              if (multiple)
                const FlowChapter(index: 1, title: 'Next', text: 'Next'),
            ],
          ),
          preferences: const TextReadingPreferences(
            mode: TextReadingMode.scroll,
          ),
        ),
      );
      await tester.pumpAndSettle();
      FlowContentViewport viewport() =>
          tester.widget(find.byType(FlowContentViewport));
      final request = viewport().positionRequest;
      expect(viewport().leadingNonContentParagraphs, 3);
      await tester.tap(find.text('Preview layout'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(CloseButton));
      await tester.pumpAndSettle();
      expect(viewport().positionRequest, request);
      await tester.tap(find.text('Preview layout'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Second', findRichText: true));
      await tester.pumpAndSettle();
      expect(viewport().positionRequest, greaterThan(request));
      expect(viewport().position.textRange!.start, 5);
      expect(tester.takeException(), isNull);
    });
  }

  for (final size in [
    const Size(390, 844),
    const Size(800, 1000),
    const Size(1280, 800),
  ]) {
    testWidgets(
      'vertical reading saves source ranges and turns pages at $size',
      (tester) async {
        await _setWindowSize(tester, size);
        const text = '𠮷野よしのを登る。';
        final chapter = FlowChapter(
          index: 0,
          sourceKey: 'epub:poem.xhtml#',
          title: 'Poem',
          text: text + '春' * 80,
          layoutFeatures: const {FlowLayoutFeature.verticalWriting},
          fixedLayoutHtml:
              '<style>body{writing-mode:vertical-rl}</style>'
              '<p><ruby>𠮷野<rt>よしの</rt></ruby>を登る。</p>${'<p>春</p>' * 80}',
        );
        final document = FlowDocument(
          publicationId: _publicationId,
          chapters: [
            chapter,
            const FlowChapter(index: 1, title: 'Next', text: 'Next'),
          ],
        );
        final notes = MemoryReadingAnnotations();
        final progress = _ReadingProgressRepository();
        await tester.pumpWidget(
          _readerApp(
            document,
            annotationRepository: notes,
            progressRepository: progress,
            sessionFactory: _FixedSessionFactory(_EvidenceSession(document)),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('epub-vertical-reader')), findsOneWidget);
        expect(
          tester
              .widget<ReaderAssistance>(find.byType(ReaderAssistance))
              .rightToLeft,
          isTrue,
        );
        await tester.longPress(find.text('𠮷'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('る'));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Highlight'));
        await tester.pumpAndSettle();
        expect(notes.items.single.quote, '𠮷野よしのを登る');
        final range =
            (notes.items.single.locator as TextOffsetLocator).textRange!;
        expect(
          FlowTextIndex(chapter).validate(range),
          TextRangeStatus.resolved,
        );
        await tester.tapAt(Offset(40, size.height / 2));
        await tester.pump(kDoubleTapTimeout);
        await tester.pumpAndSettle();
        await tester.pump(const Duration(milliseconds: 450));
        final saved = (progress.saved!.locator as TextOffsetLocator).textRange!;
        expect(saved.start, greaterThan(0));
        expect(
          FlowTextIndex(chapter).validate(saved),
          TextRangeStatus.resolved,
        );
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
      },
    );
  }

  testWidgets(
    'vertical plain-text preference retains FB2 notes and MOBI images',
    (tester) async {
      final fb2 = parseFb2ForFlow(
        utf8.encode(
          '<FictionBook xmlns:l="http://www.w3.org/1999/xlink">'
          '<body><section><p>山<a type="note" l:href="#n">注</a></p></section></body>'
          '<body name="notes"><section id="n"><p>高山</p></section></body></FictionBook>',
        ),
      );
      final mobi = MobiFlowBook(
        mobiFixture(
          body: '<html><body><p>川</p><img recindex="1"></body></html>',
        ),
      );
      for (final chapter in [await fb2.chapter(0), await mobi.chapter(0)]) {
        await tester.pumpWidget(
          _readerApp(
            FlowDocument(publicationId: _publicationId, chapters: [chapter]),
            preferences: const TextReadingPreferences(plainTextVertical: true),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('epub-vertical-reader')), findsNothing);
        expect(find.byType(FlowContentViewport), findsOneWidget);
        final view = tester.widget<FlowChapterRenderer>(
          find.byType(FlowChapterRenderer),
        );
        if (chapter.sourceKey!.startsWith('fb2:')) {
          final link = view.chapter.blocks
              .expand((block) => block.inlines)
              .map((run) => run.linkTarget)
              .whereType<FlowLinkTarget>()
              .single;
          expect((await fb2.linkContent(link))!.footnote?.text, contains('高山'));
        } else {
          expect(
            view.chapter.blocks.any((block) => block.imageBytes != null),
            isTrue,
          );
        }
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
      }
    },
  );

  for (final format in ['TXT', 'MOBI', 'FB2']) {
    testWidgets(
      '$format vertical reading restores the source and switches back',
      (tester) async {
        await _setWindowSize(tester, const Size(390, 844));
        final lines = List.filled(60, '山川草木春夏秋冬');
        final paragraphs = lines.map((s) => '<p>$s</p>').join();
        final chapter = switch (format) {
          'MOBI' => await MobiFlowBook(
            mobiFixture(body: '<html><body>$paragraphs</body></html>'),
          ).chapter(0),
          'FB2' => await parseFb2ForFlow(
            utf8.encode(
              '<FictionBook><body><section>$paragraphs</section></body></FictionBook>',
            ),
          ).chapter(0),
          _ => FlowChapter(
            index: 0,
            sourceKey: 'text:body',
            title: 'TXT',
            text: lines.join('\n'),
          ),
        };
        final index = FlowTextIndex(chapter);
        final progress = _ReadingProgressRepository(
          pending: Future.value(
            ReadingProgress(
              publicationId: _publicationId,
              locator: TextOffsetLocator(
                chapterIndex: 0,
                offset: 0,
                textRange: index.range(160, 160),
              ),
              updatedAt: DateTime.now(),
            ),
          ),
        );
        final book = _BookPreferences()
          ..value = const TextReadingPreferences(
            plainTextVertical: true,
            epubWritingMode: EpubWritingMode.horizontal,
          );
        await tester.pumpWidget(
          _readerApp(
            FlowDocument(publicationId: _publicationId, chapters: [chapter]),
            progressRepository: progress,
            overrideRepository: book,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('epub-vertical-reader')), findsOneWidget);
        await _showReaderControls(tester);
        await tapReaderAction(tester, 'Reading settings');
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('epub-writing-mode')), findsNothing);
        final toggle = find.byKey(const Key('plain-text-vertical'));
        await tester.ensureVisible(toggle);
        await tester.tap(toggle);
        await tester.pumpAndSettle();
        expect(book.value!.plainTextVertical, isFalse);
        expect(book.value!.epubWritingMode, EpubWritingMode.horizontal);
        final view = tester.widget<FlowContentViewport>(
          find.byType(FlowContentViewport),
        );
        expect(view.position.textRange!.start, 160);
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
      },
    );
  }

  testWidgets(
    'vertical reading scrolls, restores a chapter and keeps its anchor on horizontal switch',
    (tester) async {
      await _setWindowSize(tester, const Size(390, 844));
      const line = '山川草木春夏秋冬';
      final chapter = FlowChapter(
        index: 0,
        sourceKey: 'epub:scroll.xhtml#',
        title: 'Scroll',
        text: List.filled(90, line).join('\n'),
        layoutFeatures: const {FlowLayoutFeature.verticalWriting},
        fixedLayoutHtml:
            '<style>body{writing-mode:vertical-lr}</style>${'<p>$line</p>' * 90}',
      );
      final document = FlowDocument(
        publicationId: _publicationId,
        chapters: [
          chapter,
          const FlowChapter(index: 1, title: 'Next', text: 'Next'),
        ],
      );
      final index = FlowTextIndex(chapter);
      final progress = _ReadingProgressRepository(
        pending: Future.value(
          ReadingProgress(
            publicationId: _publicationId,
            locator: TextOffsetLocator(
              chapterIndex: 0,
              offset: 0,
              textRange: index.range(160, 160),
            ),
            updatedAt: DateTime.now(),
          ),
        ),
      );
      await tester.pumpWidget(
        _readerApp(
          document,
          progressRepository: progress,
          preferences: const TextReadingPreferences(
            mode: TextReadingMode.scroll,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<ReaderAssistance>(find.byType(ReaderAssistance))
            .rightToLeft,
        isFalse,
      );
      await tester.drag(
        find.byKey(const Key('epub-vertical-reader')),
        const Offset(-220, 0),
      );
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 450));
      final saved = (progress.saved!.locator as TextOffsetLocator).textRange!;
      expect(saved.start, greaterThan(160));
      await _showReaderControls(tester);
      await tapReaderAction(tester, 'Reading settings');
      await tester.pumpAndSettle();
      final mode = find.byKey(const Key('epub-writing-mode'));
      await tester.ensureVisible(mode);
      await tester.tap(mode);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Force horizontal').last);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<FlowContentViewport>(find.byType(FlowContentViewport))
            .position
            .textRange!
            .start,
        saved.start,
      );
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'vertical reading turns across a horizontal chapter and returns to the last column',
    (tester) async {
      await _setWindowSize(tester, const Size(390, 844));
      const document = FlowDocument(
        publicationId: _publicationId,
        chapters: [
          FlowChapter(
            index: 0,
            sourceKey: 'epub:a#',
            title: 'First',
            text: '山川',
            layoutFeatures: {FlowLayoutFeature.verticalWriting},
            fixedLayoutHtml:
                '<style>body{writing-mode:vertical-rl}</style><p>山川</p>',
          ),
          FlowChapter(
            index: 1,
            sourceKey: 'epub:b#',
            title: 'Second',
            text: 'Horizontal content',
          ),
        ],
      );
      final progress = _ReadingProgressRepository();
      await tester.pumpWidget(
        _readerApp(document, progressRepository: progress),
      );
      await tester.pumpAndSettle();
      Future<void> turnLeft() async {
        await tester.tapAt(const Offset(40, 400));
        await tester.pump(kDoubleTapTimeout);
        await tester.pumpAndSettle();
        await tester.pump(const Duration(milliseconds: 450));
      }

      await turnLeft();
      expect((progress.saved!.locator as TextOffsetLocator).chapterIndex, 1);
      expect(find.text('Horizontal content', findRichText: true), findsWidgets);
      await turnLeft();
      final restored = progress.saved!.locator as TextOffsetLocator;
      expect(restored.chapterIndex, 0);
      expect(restored.textRange!.chapterKey, 'epub:a#');
      expect(find.text('山'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    },
  );

  testWidgets('竖排复制只写入选区原文，保留引号、标点和空格', (tester) async {
    final writes = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') writes.add(call.arguments);
        return null;
      },
    );
    const chapter = FlowChapter(
      index: 0,
      sourceKey: 'epub:plain.xhtml#',
      title: 'Plain',
      text: '甲“春眠，A B。”乙',
    );
    await tester.pumpWidget(
      _readerApp(
        const FlowDocument(publicationId: _publicationId, chapters: [chapter]),
        preferences: const TextReadingPreferences(
          epubWritingMode: EpubWritingMode.vertical,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.longPress(find.text('﹃'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('﹄'));
    await tester.pumpAndSettle();
    expect(writes, isEmpty);
    await tester.tap(find.byTooltip('Copy'));
    await tester.pumpAndSettle();
    expect(writes, [
      {'text': '“春眠，A B。”'},
    ]);
    expect(find.byTooltip('Copy'), findsNothing);
  });

  testWidgets(
    'vertical dictionary misses leave controls usable for immediate reselection',
    (tester) async {
      const channel = MethodChannel('fbooks/dictionary');
      final terms = <Object?>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        call,
      ) async {
        terms.add(call.arguments);
        return terms.length == 1 ? null : 'Definition';
      });
      const chapter = FlowChapter(
        index: 0,
        sourceKey: 'epub:plain.xhtml#',
        title: 'Plain',
        text: '山川草木',
      );
      await tester.pumpWidget(
        _readerApp(
          const FlowDocument(
            publicationId: _publicationId,
            chapters: [chapter],
          ),
          preferences: const TextReadingPreferences(
            epubWritingMode: EpubWritingMode.vertical,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.longPress(find.text('山'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('川'));
      await tester.pumpAndSettle();
      expect(terms, isEmpty);
      await tester.tap(find.byTooltip('Look Up'));
      await tester.pumpAndSettle();
      expect(terms, ['山川']);
      final message = find.textContaining('No definition found');
      expect(message, findsOneWidget);
      final cancel = find.byTooltip('Cancel');
      expect(
        tester.getBottomLeft(message).dy,
        lessThanOrEqualTo(tester.getTopLeft(cancel).dy),
      );
      await tester.tap(cancel);
      await tester.pumpAndSettle();
      expect(message, findsNothing);
      await tester.longPress(find.text('草'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('木'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Look Up'));
      await tester.pumpAndSettle();
      expect(terms, ['山川', '草木']);
      expect(find.text('Definition'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets(
    'vertical reading applies per-book settings and falls back for complex content',
    (tester) async {
      const chapter = FlowChapter(
        index: 0,
        sourceKey: 'epub:plain.xhtml#',
        title: 'Plain',
        text: '山川',
      );
      const document = FlowDocument(
        publicationId: _publicationId,
        chapters: [chapter],
      );
      final book = _BookPreferences()
        ..value = const TextReadingPreferences(
          epubWritingMode: EpubWritingMode.vertical,
          direction: FlowReadingDirection.leftToRight,
        );
      await tester.pumpWidget(
        _readerApp(
          document,
          overrideRepository: book,
          preferences: const TextReadingPreferences(
            epubWritingMode: EpubWritingMode.horizontal,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('epub-vertical-reader')), findsOneWidget);
      expect(
        tester
            .widget<ReaderAssistance>(find.byType(ReaderAssistance))
            .rightToLeft,
        isFalse,
      );
      await _showReaderControls(tester);
      await tapReaderAction(tester, 'Reading settings');
      await tester.pumpAndSettle();
      final mode = find.byKey(const Key('epub-writing-mode'));
      await tester.ensureVisible(mode);
      await tester.tap(mode);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Force horizontal').last);
      await tester.pumpAndSettle();
      expect(book.value!.epubWritingMode, EpubWritingMode.horizontal);
      expect(find.byType(FlowContentViewport), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      const linked = FlowChapter(
        index: 0,
        sourceKey: 'epub:linked.xhtml#',
        title: 'Linked',
        text: '山川',
        inlines: [FlowInline(text: '山川', linkTargetChapterIndex: 0)],
      );
      await tester.pumpWidget(
        _readerApp(
          const FlowDocument(publicationId: _publicationId, chapters: [linked]),
          preferences: const TextReadingPreferences(
            epubWritingMode: EpubWritingMode.vertical,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.textContaining('cannot be displayed vertically'),
        findsOneWidget,
      );
      expect(find.byType(FlowContentViewport), findsOneWidget);
    },
  );

  testWidgets('vertical preview closes in place and keeps ruby offsets', (
    tester,
  ) async {
    await _setWindowSize(tester, const Size(390, 844));
    const chapter = FlowChapter(
      index: 0,
      sourceKey: 'poem.xhtml',
      title: 'Poem',
      text: '山路やまみちを登る。',
      layoutFeatures: {FlowLayoutFeature.verticalWriting},
      fixedLayoutHtml:
          '<style>body{writing-mode:vertical-rl}</style>'
          '<p><ruby>山路<rt>やまみち</rt></ruby>を登る。</p>',
    );
    await tester.pumpWidget(
      _readerApp(
        FlowDocument(publicationId: _publicationId, chapters: [chapter]),
        preferences: const TextReadingPreferences(
          epubWritingMode: EpubWritingMode.horizontal,
          mode: TextReadingMode.scroll,
        ),
      ),
    );
    await tester.pumpAndSettle();
    FlowContentViewport viewport() =>
        tester.widget(find.byType(FlowContentViewport));
    final request = viewport().positionRequest;
    final button = find.text('Preview vertical text');
    expect(viewport().leadingNonContentParagraphs, 3);
    await tester.tap(button);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Horizontal pages'));
    await tester.pumpAndSettle();
    expect(find.text('Page 1 of 1'), findsOneWidget);
    await tester.longPress(find.text('山'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('る'));
    await tester.pumpAndSettle();
    expect(find.text('Go to text'), findsOneWidget);
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    expect(viewport().positionRequest, request);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Horizontal pages'), findsOneWidget);
    await tester.tap(find.byTooltip('Horizontal pages'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('み'));
    await tester.pumpAndSettle();
    expect(viewport().positionRequest, greaterThan(request));
    final range = viewport().position.textRange!;
    expect((range.start, range.end), (4, 5));
    expect(viewport().textIndex!.textFor(range), 'み');
  });

  for (final paged in [false, true]) {
    testWidgets(
      'vertical range requires confirmation and keeps original offsets paged=$paged',
      (tester) async {
        await _setWindowSize(tester, const Size(390, 844));
        const chapter = FlowChapter(
          index: 0,
          sourceKey: 'poem.xhtml',
          title: 'Poem',
          text: '山路やまみちを22年WebKit春夏秋冬天地玄黄宇宙',
          layoutFeatures: {FlowLayoutFeature.verticalWriting},
          fixedLayoutHtml:
              '<style>body{writing-mode:vertical-rl}</style>'
              '<p><ruby>山路<rt>やまみち</rt></ruby>を</p>'
              '<p><span style="text-combine-upright:all">22</span>年</p>'
              '<p>WebKit</p><p>春</p><p>夏</p><p>秋</p><p>冬</p><p>天</p>'
              '<p>地</p><p>玄</p><p>黄</p><p>宇</p><p>宙</p>',
        );
        await tester.pumpWidget(
          _readerApp(
            FlowDocument(publicationId: _publicationId, chapters: [chapter]),
            preferences: const TextReadingPreferences(
              epubWritingMode: EpubWritingMode.horizontal,
              mode: TextReadingMode.scroll,
            ),
          ),
        );
        await tester.pumpAndSettle();
        FlowContentViewport viewport() =>
            tester.widget(find.byType(FlowContentViewport));
        final request = viewport().positionRequest;
        await tester.tap(find.text('Preview vertical text'));
        await tester.pumpAndSettle();
        if (paged) {
          await tester.tap(find.byTooltip('Horizontal pages'));
          await tester.pumpAndSettle();
        }
        final confirm = find.text('Go to text');
        // iOS 会在隐式滚动标记切换时替换原生容器，取消后可能无法再按文字命中。
        bool hasScrollContainer() {
          SemanticsNode? node = tester.getSemantics(find.text('山'));
          while (node != null) {
            if (node.getSemanticsData().flagsCollection.hasImplicitScrolling) {
              return true;
            }
            node = node.parent;
          }
          return false;
        }

        if (!paged) expect(hasScrollContainer(), isTrue);
        await tester.longPress(find.text('22'));
        await tester.pumpAndSettle();
        if (!paged) expect(hasScrollContainer(), isTrue);
        expect(find.text('Tap the end'), findsOneWidget);
        expect(confirm, findsNothing);
        final start = tester.getCenter(find.text('22'));
        await tester.dragFrom(const Offset(75, 420), const Offset(260, 0));
        await tester.pumpAndSettle();
        expect(tester.getCenter(find.text('22')), start);
        if (paged) {
          await tester.tap(find.byTooltip('Next page'));
          await tester.pumpAndSettle();
          expect(find.text('Page 2 of 2'), findsOneWidget);
          expect(find.text('Tap the end'), findsOneWidget);
          await tester.tap(find.byTooltip('Previous page'));
          await tester.pumpAndSettle();
          expect(find.text('Page 1 of 2'), findsOneWidget);
        }
        await tester.tapAt(const Offset(70, 420));
        await tester.pumpAndSettle();
        expect(confirm, findsNothing);
        await tester.tap(find.text('山'));
        await tester.pumpAndSettle();
        expect(confirm, findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        if (!paged) expect(hasScrollContainer(), isTrue);
        expect(confirm, findsNothing);
        expect(
          find.byTooltip(paged ? 'Continuous scroll' : 'Horizontal pages'),
          findsOneWidget,
        );
        await tester.longPress(find.text('山'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('年'));
        await tester.pumpAndSettle();
        expect(confirm, findsOneWidget);
        if (!paged) {
          // 辅助功能将屏幕外的列移入视口时，原选区不能再确认。
          void reveal(String text) {
            tester
                .renderObject(find.text(text, skipOffstage: false))
                .showOnScreen();
          }

          expect(find.text('宙').hitTestable(), findsNothing);
          reveal('宙');
          await tester.pumpAndSettle();
          expect(find.text('宙').hitTestable(), findsOneWidget);
          expect(confirm, findsNothing);
          reveal('山');
          await tester.pumpAndSettle();
        }
        const rotated = Size(844, 390);
        tester.view.physicalSize = rotated;
        await tester.binding.setSurfaceSize(rotated);
        await tester.pumpAndSettle();
        expect(confirm, findsNothing);
        expect(find.text('Cancel'), findsNothing);
        if (paged) {
          await tester.longPress(find.text('山'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('22'));
        } else {
          final word = find.text('WebKit', findRichText: true);
          final paragraph = tester.renderObject<RenderParagraph>(word);
          final rect = paragraph
              .getBoxesForSelection(
                const TextSelection(baseOffset: 3, extentOffset: 4),
              )
              .single
              .toRect();
          await tester.longPressAt(paragraph.localToGlobal(rect.center));
          await tester.pumpAndSettle();
          await tester.tap(find.text('み'));
        }
        await tester.pumpAndSettle();
        expect(confirm, findsOneWidget);
        await tester.tap(confirm);
        await tester.pumpAndSettle();
        expect(viewport().positionRequest, greaterThan(request));
        final range = viewport().position.textRange!;
        expect((range.start, range.end), paged ? (0, 9) : (4, 14));
        expect(
          viewport().textIndex!.textFor(range),
          paged ? '山路やまみちを22' : 'みちを22年WebK',
        );
      },
    );
  }

  testWidgets(
    'large vertical selection actions remain usable on a narrow phone',
    (tester) async {
      await _setWindowSize(tester, const Size(320, 740));
      const chapter = FlowChapter(
        index: 0,
        title: 'Poem',
        text: '天地玄黄宇宙',
        layoutFeatures: {FlowLayoutFeature.verticalWriting},
        fixedLayoutHtml:
            '<style>body{writing-mode:vertical-rl}</style>'
            '<p>天</p><p>地</p><p>玄</p><p>黄</p><p>宇</p><p>宙</p>',
      );
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(3)),
            child: child!,
          ),
          home: const Scaffold(body: Text('Launch')),
        ),
      );
      await tester.pumpAndSettle();
      final result = VerticalTextPreview.parse(chapter)!.show(
        tester.element(find.text('Launch')),
        const _FlowReadingSession(
          FlowDocument(publicationId: 'book', chapters: [chapter]),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Horizontal pages'));
      await tester.pumpAndSettle();
      await tester.longPress(find.text('天'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Next page'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('宇'));
      await tester.pumpAndSettle();
      final cancel = find.widgetWithText(TextButton, 'Cancel');
      final confirm = find.widgetWithText(TextButton, 'Go to text');
      expect(
        tester.getRect(cancel).left,
        greaterThanOrEqualTo(tester.getRect(find.byType(CloseButton)).right),
      );
      expect(tester.getRect(confirm).right, lessThanOrEqualTo(320));
      await tester.tap(cancel);
      await tester.pumpAndSettle();
      expect(confirm, findsNothing);
      await tester.longPress(find.text('宇'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('宙'));
      await tester.pumpAndSettle();
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      final range = (await result)!.textRange!;
      expect((range.start, range.end), (4, 6));
    },
  );

  for (final reverse in [false, true]) {
    testWidgets('vertical range spans only adjacent pages reverse=$reverse', (
      tester,
    ) async {
      await _setWindowSize(tester, const Size(390, 844));
      const text = '天地玄黄宇宙洪荒日月盈昃辰宿列张寒来暑往';
      final chapter = FlowChapter(
        index: 0,
        sourceKey: 'pages.xhtml',
        title: 'Pages',
        text: text,
        layoutFeatures: {FlowLayoutFeature.verticalWriting},
        fixedLayoutHtml:
            '<style>body{writing-mode:vertical-rl}</style>'
            '${text.split('').map((c) => '<p>$c</p>').join()}',
      );
      await tester.pumpWidget(
        _readerApp(
          FlowDocument(publicationId: _publicationId, chapters: [chapter]),
          preferences: const TextReadingPreferences(
            epubWritingMode: EpubWritingMode.horizontal,
            mode: TextReadingMode.scroll,
          ),
        ),
      );
      await tester.pumpAndSettle();
      FlowContentViewport viewport() =>
          tester.widget(find.byType(FlowContentViewport, skipOffstage: false));
      final request = viewport().positionRequest;
      Future<void> tap(Finder target) async {
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      final next = find.byTooltip('Next page');
      final back = find.byTooltip('Previous page');
      final confirm = find.text('Go to text');
      await tap(find.text('Preview vertical text'));
      await tap(find.byTooltip('Horizontal pages'));
      expect(find.text('Page 1 of 3'), findsOneWidget);
      if (reverse) {
        await tap(next);
        await tap(next);
      }
      final start = find.text(reverse ? '寒' : '荒');
      await tester.longPress(start);
      await tester.pumpAndSettle();
      await tap(reverse ? back : next);
      await tap(find.text('月'));
      expect(confirm, findsOneWidget);
      await tap(reverse ? back : next);
      expect(find.text('Page 2 of 3'), findsOneWidget);
      expect(confirm, findsOneWidget);
      await tap(reverse ? next : back);
      expect(confirm, findsNothing);
      expect(find.text('Tap the end'), findsOneWidget);
      await tap(reverse ? back : next);
      await tap(find.text('Cancel'));
      expect(find.text('Page 2 of 3'), findsOneWidget);
      expect(viewport().positionRequest, request);
      await tester.longPress(find.text('月'));
      await tester.pumpAndSettle();
      await tap(reverse ? next : back);
      await tap(start);
      await tap(confirm);
      expect(viewport().positionRequest, greaterThan(request));
      final range = viewport().position.textRange!;
      expect(
        viewport().textIndex!.textFor(range),
        reverse ? '月盈昃辰宿列张寒' : '荒日月',
      );
    });
  }

  for (final contact in [Duration.zero, const Duration(milliseconds: 50)]) {
    testWidgets(
      'real flow reader first timer tap survives resize and reflow ${contact.inMilliseconds}ms',
      (tester) async {
        tester.view.devicePixelRatio = 1.5;
        tester.view.physicalSize = const Size(1920, 1200);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          _readerApp(
            FlowDocument(
              publicationId: _publicationId,
              chapters: [
                FlowChapter(
                  index: 0,
                  title: 'Resize reading',
                  text: List.generate(
                    40,
                    (index) =>
                        'Paragraph $index. Reading continues while the window changes size.',
                  ).join('\n\n'),
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();
        await _showReaderControls(tester);
        final statistics = tester.state<ReaderStatisticsState>(
          find.byType(ReaderStatistics),
        );
        final session = statistics.record!.id;
        expect(
          tester
              .widget<ReaderTimerButton>(find.byType(ReaderTimerButton))
              .compact,
          isFalse,
        );

        tester.view.physicalSize = const Size(1280, 1200);
        // 只完成缩放首帧；按住期间仍允许正文重排，核真实阅读页接线。
        await tester.pump();
        expect(
          tester
              .widget<ReaderTimerButton>(find.byType(ReaderTimerButton))
              .compact,
          isTrue,
        );
        final events = <PointerEvent>[];
        void observe(PointerEvent event) {
          if (event is PointerDownEvent || event is PointerUpEvent) {
            events.add(event);
          }
        }

        tester.binding.pointerRouter.addGlobalRoute(observe);
        try {
          const down = Duration(seconds: 5);
          final gesture = await tester.createGesture();
          await gesture.down(
            tester.getCenter(find.byKey(const Key('reading-timer-status'))),
            timeStamp: down,
          );
          await tester.pump(contact);
          await gesture.up(timeStamp: down + contact);
          await tester.pump();
          expect(events, hasLength(2));
          expect(events.last.timeStamp - events.first.timeStamp, contact);
          expect(find.byKey(const Key('reading-timer-toggle')), findsOneWidget);
          expect(
            tester.state<ReaderStatisticsState>(find.byType(ReaderStatistics)),
            same(statistics),
          );
          expect(statistics.record!.id, session);
        } finally {
          tester.binding.pointerRouter.removeGlobalRoute(observe);
        }
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );
  }
  testWidgets(
    'confirmed highlights survive reflow while legacy and changed-source records remain unpainted',
    (tester) async {
      await _setWindowSize(tester, const Size(800, 600));
      const chapter = FlowChapter(
        index: 0,
        title: 'Body',
        sourceKey: 'body',
        text: 'a part and another sentence.',
      );
      const document = FlowDocument(
        publicationId: _publicationId,
        chapters: [chapter],
      );
      final session = _EvidenceSession(document);
      final locator = TextOffsetLocator(
        chapterIndex: 0,
        offset: 0,
        textRange: FlowTextIndex(chapter).range(0, 5),
      );
      final captured = (await AnnotationResolver(
        reader: FlowAnnotationEvidenceReader(session),
        codec: const JsonAnnotationAnchorProofCodec(),
      ).capture(publicationId: _publicationId, locator: locator))!;
      ReadingAnnotation annotation(String id, String? proof) =>
          ReadingAnnotation(
            id: id,
            publicationId: _publicationId,
            locator: locator,
            quote: captured.quote,
            anchorProof: proof,
            color: AnnotationColor.yellow,
            note: '',
            createdAt: DateTime.utc(2026),
            updatedAt: DateTime.utc(2026),
          );
      final repository = MemoryReadingAnnotations()
        ..items.addAll([
          annotation('valid', captured.anchorProof),
          annotation('legacy', null),
          annotation(
            'changed',
            captured.anchorProof.replaceFirst(
              session.annotationSourceIdentity!.sha256,
              List.filled(64, 'b').join(),
            ),
          ),
        ]);
      await tester.pumpWidget(
        _readerApp(
          document,
          sessionFactory: _FixedSessionFactory(session),
          annotationRepository: repository,
        ),
      );
      await tester.pumpAndSettle();
      Iterable<ReadingHighlight> painted() => tester
          .widgetList<FlowChapterRenderer>(find.byType(FlowChapterRenderer))
          .where((view) => !view.previewOnly)
          .expand((view) => view.annotations);
      expect(painted().map((item) => item.annotation?.id).toSet(), {'valid'});
      await _setWindowSize(tester, const Size(390, 800));
      await tester.pumpAndSettle();
      expect(painted().map((item) => item.annotation?.id).toSet(), {'valid'});
      expect(repository.items.map((item) => item.id), [
        'valid',
        'legacy',
        'changed',
      ]);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      const changedChapter = FlowChapter(
        index: 0,
        title: 'Body',
        sourceKey: 'body',
        text: 'apart and another sentence.',
      );
      const changedDocument = FlowDocument(
        publicationId: _publicationId,
        chapters: [changedChapter],
      );
      await tester.pumpWidget(
        _readerApp(changedDocument, annotationRepository: repository),
      );
      await tester.pumpAndSettle();
      expect(painted(), isEmpty);
      expect(repository.items, hasLength(3));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('empty annotation path does not ask for source evidence', (
    tester,
  ) async {
    const document = FlowDocument(
      publicationId: _publicationId,
      chapters: [
        FlowChapter(index: 0, title: 'Body', text: 'Unannotated text'),
      ],
    );
    final session = _EvidenceSession(document);
    await tester.pumpWidget(
      _readerApp(document, sessionFactory: _FixedSessionFactory(session)),
    );
    await tester.pumpAndSettle();
    expect(session.identityReads, 0);
  });

  testWidgets(
    'native selection tree survives source chapter progress and saves one cross-chapter highlight',
    (tester) async {
      await _setWindowSize(tester, const Size(820, 600));
      final annotations = MemoryReadingAnnotations();
      final progress = _ReadingProgressRepository();
      final document = FlowDocument(
        publicationId: _publicationId,
        chapters: [
          for (var chapter = 0; chapter < 3; chapter++)
            FlowChapter(
              index: chapter,
              title: 'Chapter $chapter',
              sourceKey: 'source:$chapter',
              text: [
                for (var line = 0; line < 12; line++)
                  'Chapter $chapter line $line. Reading keeps exact source positions. Reading words cross chapter boundaries safely.',
              ].join('\n'),
            ),
        ],
      );
      await tester.pumpWidget(
        _readerApp(
          document,
          annotationRepository: annotations,
          progressRepository: progress,
        ),
      );
      await tester.pumpAndSettle();
      FlowBookSelectionView active() => tester
          .widgetList<FlowBookSelectionView>(find.byType(FlowBookSelectionView))
          .where((view) => !view.previewOnly)
          .single;
      final owner = tester.element(find.byWidget(active()));
      final bounds = tester.getRect(find.byType(FlowContentViewport));
      Offset? target;
      var distance = double.infinity;
      for (final paragraph in tester.renderObjectList<RenderParagraph>(
        find.byType(RichText),
      )) {
        for (final match in RegExp(
          'Reading',
        ).allMatches(paragraph.text.toPlainText())) {
          for (final box in paragraph.getBoxesForSelection(
            TextSelection(baseOffset: match.start, extentOffset: match.end),
          )) {
            final point = paragraph.localToGlobal(box.toRect().center);
            if (!bounds.deflate(24).contains(point) ||
                !tester
                    .hitTestOnBinding(point)
                    .path
                    .any((entry) => identical(entry.target, paragraph))) {
              continue;
            }
            final delta = (point - bounds.center).distanceSquared;
            if (delta < distance) {
              target = point;
              distance = delta;
            }
          }
        }
      }
      expect(target, isNotNull);
      await tester.longPressAt(target!);
      await tester.pumpAndSettle();
      StaticSelectionContainerDelegate selection() =>
          tester
                  .widgetList<SelectionContainer>(
                    find.byType(SelectionContainer),
                  )
                  .firstWhere((view) => view.child is Listener)
                  .delegate!
              as StaticSelectionContainerDelegate;
      final endpoint = selection().value.endSelectionPoint!;
      final handle =
          MatrixUtils.transformPoint(
            selection().getTransformTo(null),
            endpoint.localPosition,
          ) -
          materialTextSelectionHandleControls.getHandleAnchor(
            endpoint.handleType,
            endpoint.lineHeight,
          ) +
          materialTextSelectionHandleControls
              .getHandleSize(endpoint.lineHeight)
              .center(Offset.zero);
      final gesture = await tester.startGesture(handle);
      await gesture.moveTo(Offset(bounds.right - 5, bounds.center.dy));
      await tester.pump();
      await gesture.moveBy(const Offset(0, 1));
      await tester.pump();
      for (
        var turn = 0;
        turn < 40 &&
            progress.saved?.locator.textSegments.first.chapterIndex != 1;
        turn++
      ) {
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pumpAndSettle();
      }
      expect(tester.element(find.byWidget(active())), same(owner));
      expect((progress.saved!.locator as TextOffsetLocator).chapterIndex, 1);
      expect(
        (progress.saved!.locator as TextOffsetLocator).textRange!.chapterKey,
        'source:1',
      );
      await gesture.up();
      await tester.pumpAndSettle();
      if (find.text('Highlight').evaluate().isEmpty) {
        await tester.tap(find.byIcon(Icons.more_vert));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('Highlight'));
      await tester.pumpAndSettle();
      final saved = annotations.items.single;
      expect(saved.locator, isA<TextMultiChapterLocator>());
      expect(
        saved.locator.textSegments.map((segment) => segment.chapterIndex),
        [0, 1],
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'one multi-chapter note retains its selection owner and edits and deletes as one record',
    (tester) async {
      await _setWindowSize(tester, const Size(1200, 820));
      final annotations = MemoryReadingAnnotations();
      final progress = _ReadingProgressRepository();
      await tester.pumpWidget(
        _readerApp(
          _documentWithTableOfContents,
          annotationRepository: annotations,
          progressRepository: progress,
        ),
      );
      await tester.pumpAndSettle();
      FlowBookSelectionView active() => tester
          .widgetList<FlowBookSelectionView>(find.byType(FlowBookSelectionView))
          .where((view) => !view.previewOnly)
          .single;
      final owner = tester.element(find.byWidget(active()));
      final first = FlowTextIndex(_documentWithTableOfContents.chapters[0]);
      final second = FlowTextIndex(_documentWithTableOfContents.chapters[1]);
      final locator = TextMultiChapterLocator([
        TextOffsetLocator(
          chapterIndex: 0,
          offset: 0,
          chapterId: first.chapterKey,
          textRange: first.range(1, first.end),
        ),
        TextOffsetLocator(
          chapterIndex: 1,
          offset: 0,
          chapterId: second.chapterKey,
          textRange: second.range(0, 3),
        ),
      ]);
      active().onSelectionChanged!(true);
      await tester.pumpAndSettle();
      expect(tester.element(find.byWidget(active())), same(owner));
      await tester.pump(const Duration(milliseconds: 500));
      final savedPosition = progress.saved!.locator as TextOffsetLocator;
      expect(savedPosition.chapterIndex, 0);
      expect(savedPosition.textRange!.chapterKey, first.chapterKey);
      final quote =
          '${first.textFor(locator.ranges.first.textRange!)}\n${second.textFor(locator.ranges.last.textRange!)}';
      final pending = active().onAnnotate!(locator, quote, true);
      active().onSelectionChanged!(false);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('annotation-note')),
        'Across chapters',
      );
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      await pending;
      final saved = annotations.items.single;
      expect(saved.locator, same(locator));
      expect(saved.note, 'Across chapters');
      await _showReaderControls(tester);
      await tapReaderAction(tester, 'Annotations');
      await tester.pumpAndSettle();
      expect(find.byKey(ValueKey(saved.id)), findsOneWidget);
      await tester.tap(find.byTooltip('Edit'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('annotation-note')),
        'One edited note',
      );
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(annotations.items.single.id, saved.id);
      expect(annotations.items.single.locator, same(locator));
      expect(annotations.items.single.note, 'One edited note');
      await tester.tap(find.byTooltip('Edit'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(annotations.items, isEmpty);
      expect(find.text('No annotations yet'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
  for (final width in [390.0, 800.0, 1280.0]) {
    for (final dark in [false, true]) {
      for (final fallback in [false, true]) {
        testWidgets(
          'formal converted reader width=$width dark=$dark fallback=$fallback',
          (tester) async {
            await _setWindowSize(tester, Size(width, 844));
            final session = (await tester.runAsync(() async {
              final directory = await Directory.systemTemp.createTemp(
                'fbooks-reader-selection-',
              );
              addTearDown(() => directory.delete(recursive: true));
              final file = File('${directory.path}/source.epub');
              await file.writeAsBytes(
                epubConversionFixture(
                  first: fallback
                      ? '<html><body><p id="first">First 中文 <strong>bold</strong></p>'
                            '<iframe>Legacy embedded text</iframe></body></html>'
                      : '<html><body><p id="first">First 中文 <strong>bold</strong></p>'
                            '<p><a href="b.xhtml#target">Next</a></p></body></html>',
                ),
              );
              final publication = Publication(
                id: _publicationId,
                title: 'Book',
                source: _publication.source,
                format: PublicationFormat.epub,
                assets: [
                  PublicationAsset(
                    id: 'asset',
                    publicationId: _publicationId,
                    kind: PublicationAssetKind.localFile,
                    location: file.uri,
                  ),
                ],
              );
              final selected = await ConvertingFlowReadingSessionFactory(
                legacy: LocalFlowReadingSessionFactory(),
                converter: () async => LocalEpubFlowConversion(
                  LocalFlowConversionArtifacts(
                    Directory('${directory.path}/cache'),
                  ),
                ),
                loadRecords: (_) async =>
                    const FlowReadingCompatibilityRecords(),
              ).open(publication);
              final chapters = [
                for (var i = 0; i < selected.document.chapters.length; i++)
                  await selected.loadChapter(i),
              ];
              // worker 的真实异步边界已由会话测试验证，UI 使用实际加载的章节快照。
              return _PreparedCompatibilitySession(selected, chapters);
            }))!;
            const captureKey = Key('formal-conversion-preview');
            await tester.pumpWidget(
              RepaintBoundary(
                key: captureKey,
                child: _readerApp(
                  session.document,
                  sessionFactory: _FixedSessionFactory(session),
                  theme: sourcePreviewTheme(
                    buildFbooksTheme(dark ? Brightness.dark : Brightness.light),
                  ),
                  preferences: TextReadingPreferences(
                    mode: TextReadingMode.scroll,
                    appearance: dark
                        ? TextReadingAppearance.dark
                        : TextReadingAppearance.light,
                  ),
                ),
              ),
            );
            await tester.pump();
            await tester.pumpAndSettle();
            final renderer = tester
                .widgetList<FlowChapterRenderer>(
                  find.byType(FlowChapterRenderer),
                )
                .where((widget) => !widget.previewOnly)
                .single;
            expect(renderer.chapter.hasTransitionalHtml, fallback);
            if (!fallback) expect(renderer.chapter.blocks, isNotEmpty);
            final originalRange = FlowTextIndex(renderer.chapter).range(0, 5);
            final stage = find.byKey(const Key('text-reader-stage-gesture'));
            await tester.tapAt(tester.getCenter(stage));
            await tester.pump(kDoubleTapTimeout);
            await tester.pumpAndSettle();
            if (fallback) {
              if (find.byTooltip('Compatibility layout').evaluate().isEmpty) {
                await tester.tap(find.byTooltip('Reading actions'));
                await tester.pumpAndSettle();
                await tester.tap(find.text('Compatibility layout'));
              } else {
                await tester.tap(find.byTooltip('Compatibility layout'));
              }
              await tester.pumpAndSettle();
              expect(find.byType(AlertDialog), findsOneWidget);
              expect(
                find.textContaining('chapter and link positions'),
                findsOneWidget,
              );
            } else {
              expect(find.byTooltip('Compatibility layout'), findsNothing);
              expect(find.byType(Html), findsNothing);
            }
            expect(
              FlowTextIndex(renderer.chapter).validate(originalRange),
              TextRangeStatus.resolved,
            );
            expect(tester.takeException(), isNull);
            await captureSourcePreview(
              tester,
              captureKey,
              '/private/tmp/fbooks-formal-conversion-$width-$dark-$fallback.png',
            );
            if (fallback) {
              await tester.tap(find.widgetWithText(TextButton, 'Close'));
              await tester.pumpAndSettle();
              expect(find.byType(AlertDialog), findsNothing);
            }
            await tester.pumpWidget(const SizedBox());
            await tester.runAsync(session.close);
          },
        );
      }
    }
  }
  for (final follow in [true, false]) {
    testWidgets('原版朗读临时高亮不可编辑，暂停清除，章节跟随 $follow', (tester) async {
      const book = FlowDocument(
        publicationId: _publicationId,
        chapters: [
          FlowChapter(index: 0, title: 'First', text: 'One.', sourceKey: 'epub:a#'),
          FlowChapter(index: 1, title: 'Second', text: 'Two.', sourceKey: 'epub:b#'),
        ],
      );
      final engine = speech_support.SpeechTestEngine();
      final controller = SpeechController(
        engine: engine,
        repository: speech_support.SpeechTestStore(),
        publications: speech_support.SpeechTestPublications(),
        sessions: speech_support.SpeechTestSessions()..content = book.chapters,
      );
      await controller.initialize();
      controller.setFollow(follow);
      await tester.pumpWidget(
        _readerApp(
          book,
          speechController: controller,
          sessionFactory: _FixedSessionFactory(
            _EvidenceSession(book, scope: 'original-file'),
          ),
          preferences: const TextReadingPreferences(epubEngine: EpubEngine.original),
        ),
      );
      await tester.pumpAndSettle();
      EpubOriginalPage page() =>
          tester.widget<EpubOriginalPage>(find.byType(EpubOriginalPage));
      await tester.tap(find.byKey(const Key('epub-original-tools')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Read aloud'));
      await tester.pumpAndSettle();
      expect(find.text('Read from current position'), findsNothing);
      Navigator.pop(tester.element(find.text('Read aloud').last));
      await tester.pumpAndSettle();
      await controller.add(speech_support.book(_publicationId), play: true);
      await tester.pumpAndSettle();
      final mapping = EpubOriginalPosition.match(book.chapters.first, (
        body: 'One.',
        start: 0,
        scroll: (0, 0),
        size: (400, 800),
      ))!;
      expect(mapping.highlights(page().highlights), [0, 4, AnnotationColor.blue.index]);
      expect(mapping.matchingHighlights(page().highlights, [(0, 4)]), isEmpty);
      engine.finish();
      await tester.pumpAndSettle();
      expect(find.text(follow ? 'Second' : 'First'), findsOneWidget);
      expect(page().highlights.single.locator.textSegments.single.chapterIndex, 1);
      await controller.pause();
      await tester.pumpAndSettle();
      expect(page().highlights, isEmpty);
      await tester.pumpWidget(const SizedBox());
      await controller.close();
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets('speech passage highlight and chapter following $follow', (
      tester,
    ) async {
      const document = FlowDocument(
        publicationId: _publicationId,
        chapters: speech_support.chapters,
      );
      final engine = speech_support.SpeechTestEngine();
      final controller = SpeechController(
        engine: engine,
        repository: speech_support.SpeechTestStore(),
        publications: speech_support.SpeechTestPublications(),
        sessions: speech_support.SpeechTestSessions(),
      );
      await controller.initialize();
      controller.setFollow(follow);
      await tester.pumpWidget(
        _readerApp(document, speechController: controller),
      );
      await tester.pumpAndSettle();
      await controller.add(speech_support.book(_publicationId), play: true);
      await tester.pumpAndSettle();
      engine.finish();
      await tester.pumpAndSettle();
      engine.finish();
      await tester.pumpAndSettle();
      final current = tester
          .widgetList<FlowChapterRenderer>(find.byType(FlowChapterRenderer))
          .where((view) => !view.previewOnly)
          .single;
      expect(current.chapter.index, follow ? 2 : 0);
      expect(
        tester
            .widgetList<FlowBookSelectionView>(
              find.byType(FlowBookSelectionView),
            )
            .where((view) => !view.previewOnly)
            .single
            .annotations
            .any((item) => item is TransientReadingHighlight),
        isTrue,
      );
      expect(controller.state.status, SpeechPlaybackStatus.playing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await controller.close();
    });
  }
  for (final (follow, original) in [
    (true, false),
    (false, false),
    (true, true),
    (false, true),
  ]) {
    testWidgets(
      'EPUB narration highlights canonical passages and follows chapters $follow original=$original',
      (tester) async {
        const document = FlowDocument(
          publicationId: _publicationId,
          chapters: [
            FlowChapter(
              index: 0,
              title: 'A',
              sourceKey: 'epub:a#',
              text: 'First sentence.',
            ),
            FlowChapter(
              index: 1,
              title: 'Empty',
              sourceKey: 'epub:empty#',
              text: ' ',
            ),
            FlowChapter(
              index: 2,
              title: 'B',
              sourceKey: 'epub:b#',
              text: 'Last sentence.',
            ),
          ],
        );
        final index = FlowTextIndex(document.chapters[2]);
        final plan = MediaOverlayPlan(
          revision: overlayRevision,
          cues: [
            MediaOverlayCue(
              audioResource: 'book.m4a',
              begin: Duration.zero,
              end: const Duration(seconds: 8),
              text: index.sourceText,
              locator: TextOffsetLocator(
                chapterIndex: 2,
                offset: 0,
                chapterId: index.chapterKey,
                textRange: index.range(0, index.text.length),
              ),
            ),
          ],
        );
        final factory = _OverlaySessionFactory(document, plan);
        final controller = MediaOverlayController(
          engine: TestAudioEngine(),
          inspector: TestAudioInspector(),
          progress: MemoryOverlayProgress(),
          publications: _PublicationRepository(
            Publication(
              id: _publicationId,
              source: _publication.source,
              title: 'Narrated EPUB',
              format: PublicationFormat.epub,
            ),
          ),
          sessions: factory,
          media: TestAudioMedia(),
          cacheRoot: () async => Uri.directory('/tmp/overlay-cache'),
        );
        await controller.initialize();
        await controller.setFollow(follow);
        await tester.pumpWidget(
          _readerApp(
            document,
            overlayController: controller,
            sessionFactory: factory,
            preferences: TextReadingPreferences(
              epubEngine: original
                  ? EpubEngine.original
                  : EpubEngine.standard,
            ),
          ),
        );
        await tester.pumpAndSettle();
        final started = controller.start(_publicationId);
        await tester.pumpAndSettle();
        await started;
        await tester.pumpAndSettle();
        EpubOriginalPage page() =>
            tester.widget<EpubOriginalPage>(find.byType(EpubOriginalPage));
        if (original) {
          expect(find.text(follow ? 'B' : 'A'), findsOneWidget);
          expect(page().onOverlay, isNotNull);
          expect(
            page().highlights.single.locator,
            same(plan.cues.single.locator),
          );
        } else {
          final current = tester
              .widgetList<FlowChapterRenderer>(
                find.byType(FlowChapterRenderer),
              )
              .where((view) => !view.previewOnly)
              .single;
          expect(current.chapter.index, follow ? 2 : 0);
          expect(
            tester
                .widgetList<FlowBookSelectionView>(
                  find.byType(FlowBookSelectionView),
                )
                .where((view) => !view.previewOnly)
                .single
                .annotations
                .any((annotation) => annotation is TransientReadingHighlight),
            true,
          );
        }
        final paused = controller.pause();
        await tester.pumpAndSettle();
        await paused;
        if (original) {
          expect(page().highlights, isEmpty);
        } else {
          final pausedView = tester
              .widgetList<FlowChapterRenderer>(
                find.byType(FlowChapterRenderer),
              )
              .where((view) => !view.previewOnly)
              .single;
          expect(
            pausedView.annotations.any(
              (annotation) => annotation is TransientReadingHighlight,
            ),
            false,
          );
        }
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        final closing = controller.close();
        await tester.runAsync(() async {});
        await tester.pump();
        await tester.runAsync(() async {});
        await tester.pump();
        await closing;
      },
      variant: original
          ? TargetPlatformVariant.only(TargetPlatform.android)
          : const DefaultTestVariant(),
    );
  }
  testWidgets('EPUB narration follows a later range within the same chapter', (
    tester,
  ) async {
    final paragraphs = List.generate(
      90,
      (i) =>
          'Narrated passage $i. Stable source mapping follows the packaged audio timeline. 中文配音范围保持稳定。',
    );
    final chapter = FlowChapter(
      index: 0,
      title: 'Narration',
      text: paragraphs.join(),
      sourceKey: 'epub:body.xhtml#',
      transitionalHtml:
          '<html><body>${paragraphs.map((text) => '<p>$text</p>').join()}</body></html>',
    );
    final document = FlowDocument(
      publicationId: _publicationId,
      chapters: [chapter],
    );
    final index = FlowTextIndex(chapter);
    final later = index.text.indexOf(FlowTextIndex.normalize(paragraphs[60]));
    final plan = MediaOverlayPlan(
      revision: overlayRevision,
      cues: [
        for (final start in [0, later])
          MediaOverlayCue(
            audioResource: 'book.m4a',
            begin: Duration.zero,
            end: const Duration(seconds: 8),
            text: 'Passage',
            locator: TextOffsetLocator(
              chapterIndex: 0,
              offset: 0,
              chapterId: index.chapterKey,
              textRange: index.range(start, start + 20),
            ),
          ),
      ],
    );
    final factory = _OverlaySessionFactory(document, plan);
    final controller = MediaOverlayController(
      engine: TestAudioEngine(),
      inspector: TestAudioInspector(),
      progress: MemoryOverlayProgress(),
      publications: _PublicationRepository(
        Publication(
          id: _publicationId,
          source: _publication.source,
          title: 'Narration',
          format: PublicationFormat.epub,
        ),
      ),
      sessions: factory,
      media: TestAudioMedia(),
      cacheRoot: () async => Uri.directory('/tmp/overlay-cache'),
    );
    await tester.pumpWidget(
      _readerApp(
        document,
        overlayController: controller,
        sessionFactory: factory,
      ),
    );
    await tester.pumpAndSettle();
    final started = controller.start(_publicationId);
    await tester.pumpAndSettle();
    await started;
    final next = controller.nextCue();
    await tester.pumpAndSettle();
    await next;
    await tester.pumpAndSettle();
    expect(
      tester.widget<ReaderPageInput>(find.byType(ReaderPageInput)).currentPage,
      greaterThan(1),
    );
    final paused = controller.pause();
    await tester.pumpAndSettle();
    await paused;
    await tester.pumpWidget(const SizedBox());
    final closing = controller.close();
    await tester.runAsync(() async {});
    await tester.pump();
    await tester.runAsync(() async {});
    await tester.pump();
    await closing;
  });
  testWidgets('RTL keyboard and side taps retain logical page numbers', (
    tester,
  ) async {
    final text = List.generate(
      100,
      (i) => 'Stable paragraph $i. 中文阅读保持正常顺序。',
    ).join('\n');
    await tester.pumpWidget(
      _readerApp(
        FlowDocument(
          publicationId: _publicationId,
          pageDirection: FlowReadingDirection.rightToLeft,
          chapters: [FlowChapter(index: 0, title: 'RTL', text: text)],
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _showReaderControls(tester);
    int page() => tester
        .widget<ReaderPageInput>(find.byType(ReaderPageInput))
        .currentPage;
    expect(page(), 1);
    final navigation = find.byType(ReaderPageNavigation);
    final total = find.descendant(
      of: navigation,
      matching: find.byWidgetPredicate(
        (widget) => widget is Text && widget.data?.startsWith('/ ') == true,
      ),
    );
    expect(
      tester.getCenter(find.byType(ReaderPageInput)).dx,
      lessThan(tester.getCenter(total).dx),
    );
    expect(
      tester.getCenter(find.byTooltip('Previous page').hitTestable()).dx,
      greaterThan(
        tester.getCenter(find.byTooltip('Next page').hitTestable()).dx,
      ),
    );
    for (final (key, expected) in [
      (LogicalKeyboardKey.arrowLeft, 2),
      (LogicalKeyboardKey.arrowRight, 1),
      (LogicalKeyboardKey.pageDown, 2),
      (LogicalKeyboardKey.pageUp, 1),
    ]) {
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
      expect(page(), expected);
    }
    final rect = tester.getRect(
      find.byKey(const Key('text-reader-stage-gesture')),
    );
    await tester.tapAt(Offset(rect.left + 3, rect.center.dy));
    await tester.pump(kDoubleTapTimeout);
    await tester.pumpAndSettle();
    expect(page(), 2);
    await tester.tapAt(Offset(rect.right - 3, rect.center.dy));
    await tester.pump(kDoubleTapTimeout);
    await tester.pumpAndSettle();
    expect(page(), 1);
    expect(tester.takeException(), isNull);
  });

  for (final (global, book, declared, expected) in [
    (
      FlowReadingDirection.leftToRight,
      null,
      FlowReadingDirection.rightToLeft,
      true,
    ),
    (
      FlowReadingDirection.rightToLeft,
      FlowReadingDirection.leftToRight,
      FlowReadingDirection.rightToLeft,
      false,
    ),
    (
      FlowReadingDirection.rightToLeft,
      FlowReadingDirection.automatic,
      FlowReadingDirection.automatic,
      true,
    ),
  ]) {
    testWidgets(
      'reader direction priority global=$global book=$book declared=$declared',
      (tester) async {
        final overrides = _BookPreferences()
          ..value = book == null
              ? null
              : TextReadingPreferences(direction: book);
        await tester.pumpWidget(
          _readerApp(
            FlowDocument(
              publicationId: _publicationId,
              pageDirection: declared,
              chapters: const [
                FlowChapter(index: 0, title: 'Direction', text: 'Reading text'),
              ],
            ),
            preferences: TextReadingPreferences(direction: global),
            overrideRepository: overrides,
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<FlowChapterRenderer>(find.byType(FlowChapterRenderer))
              .preferences
              .rightToLeft,
          expected,
        );
        expect(
          tester.widget<PageCurlViewport>(find.byType(PageCurlViewport)).rtl,
          expected,
        );
        expect(
          tester
              .widget<ReaderAssistance>(find.byType(ReaderAssistance))
              .rightToLeft,
          expected,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'book direction save failure restores selection and retries without changing global',
    (tester) async {
      final book = _BookPreferences()..value = const TextReadingPreferences();
      const document = FlowDocument(
        publicationId: _publicationId,
        pageDirection: FlowReadingDirection.rightToLeft,
        chapters: [
          FlowChapter(index: 0, title: 'RTL', text: 'Stable reading text'),
        ],
      );
      final global = _TextReadingPreferencesRepository(
        TextReadingPreferences.defaults,
      );
      await tester.pumpWidget(
        _readerApp(
          document,
          preferencesRepository: global,
          overrideRepository: book,
        ),
      );
      await tester.pumpAndSettle();
      await _showReaderControls(tester);
      await tapReaderAction(tester, 'Reading settings');
      await tester.pumpAndSettle();
      Future<void> pick(String label) async {
        final field = find.byType(DropdownButton<FlowReadingDirection>);
        await tester.ensureVisible(field);
        await tester.tap(field);
        await tester.pumpAndSettle();
        await tester.tap(find.text(label).last);
        await tester.pumpAndSettle();
      }

      book.fail = true;
      await pick('Left to right');
      expect(book.value!.direction, FlowReadingDirection.automatic);
      expect(
        tester
            .widget<DropdownButton<FlowReadingDirection>>(
              find.byType(DropdownButton<FlowReadingDirection>),
            )
            .value,
        FlowReadingDirection.automatic,
      );
      book.fail = false;
      await pick('Left to right');
      expect(book.value!.direction, FlowReadingDirection.leftToRight);
      expect(global.preferences.direction, FlowReadingDirection.automatic);
      await tester.tap(find.byTooltip('Close settings'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<PageCurlViewport>(find.byType(PageCurlViewport)).rtl,
        isFalse,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'table of contents forwards same-chapter anchors to link resolution',
    (tester) async {
      final session = _ControlledLinkSession();
      await tester.pumpWidget(
        _readerApp(
          session.document,
          sessionFactory: _FixedSessionFactory(session),
        ),
      );
      await tester.pumpAndSettle();
      await _showReaderControls(tester);
      await tapReaderAction(tester, 'Table of contents');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Middle of first'));
      await tester.pumpAndSettle();
      expect(session.targets.single.chapterIndex, 0);
      expect(session.targets.single.anchor, 'middle');
      final chapter = session.document.chapters.first;
      session.pending[0]!.complete(
        FlowLinkContent(
          locator: TextOffsetLocator(
            chapterIndex: 0,
            offset: 0,
            textRange: FlowTextIndex(chapter).range(3, 3),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('text-reader-table-of-contents-surface')),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'book preference write and reset failures preserve visible scope and saved settings for retry',
    (tester) async {
      final repository = _BookPreferences();
      await tester.pumpWidget(
        _readerApp(
          _documentWithTableOfContents,
          overrideRepository: repository,
        ),
      );
      await tester.pumpAndSettle();
      await _showReaderControls(tester);
      await tapReaderAction(tester, 'Reading settings');
      await tester.pumpAndSettle();
      SwitchListTile scope() => tester.widget<SwitchListTile>(
        find.widgetWithText(SwitchListTile, 'Settings for this book only'),
      );
      repository.fail = true;
      scope().onChanged!(true);
      await tester.pumpAndSettle();
      expect(scope().value, isFalse);
      expect(repository.value, isNull);
      expect(find.text('Bad state: preferences unavailable'), findsOneWidget);
      repository.fail = false;
      scope().onChanged!(true);
      await tester.pumpAndSettle();
      expect(scope().value, isTrue);
      repository.fail = true;
      final setting = tester.widget<ReaderFontSettings>(
        find.byType(ReaderFontSettings),
      );
      await setting.onChanged!(setting.preferences.copyWith(letterSpacing: 2));
      await tester.pumpAndSettle();
      expect(repository.value!.letterSpacing, 0);
      expect(
        tester
            .widget<ReaderFontSettings>(find.byType(ReaderFontSettings))
            .preferences
            .letterSpacing,
        0,
      );
      scope().onChanged!(false);
      await tester.pumpAndSettle();
      expect(scope().value, isTrue);
      expect(repository.value, isNotNull);
      repository.fail = false;
      scope().onChanged!(false);
      await tester.pumpAndSettle();
      expect(scope().value, isFalse);
      expect(repository.value, isNull);
      expect(find.text('Bad state: preferences unavailable'), findsNothing);
    },
  );

  for (final html in [false, true]) {
    testWidgets(
      '${html ? 'EPUB' : 'TXT'} typography preserves canonical text, selection and stable ranges after reflow',
      (tester) async {
        final text = List.generate(
          100,
          (index) => 'Paragraph $index 中文正文必须保持稳定定位。 More text for wrapping.',
        ).join('\n');
        final document = FlowDocument(
          publicationId: _publicationId,
          chapters: [
            FlowChapter(
              index: 0,
              title: 'Typography',
              text: text,
              transitionalHtml: html
                  ? '<p>${text.replaceAll('\n', '</p><p>')}</p>'
                  : null,
            ),
          ],
        );
        final repository = _ReadingProgressRepository();
        await tester.pumpWidget(
          _readerApp(document, progressRepository: repository),
        );
        await tester.pumpAndSettle();
        await _showReaderControls(tester);
        tester
            .widget<ReaderPageNavigation>(find.byType(ReaderPageNavigation))
            .onPageSelected(3);
        await tester.pumpAndSettle();
        await tester.pump(const Duration(milliseconds: 500));
        final before = repository.saved!.locator as TextOffsetLocator;
        await tapReaderAction(tester, 'Reading settings');
        await tester.pumpAndSettle();
        final setting = tester.widget<ReaderFontSettings>(
          find.byType(ReaderFontSettings),
        );
        await setting.onChanged!(
          setting.preferences.copyWith(
            paragraphSpacing: 12,
            firstLineIndent: 2,
            alignment: TextReadingAlignment.justify,
            letterSpacing: 1,
            topPadding: 40,
            bottomPadding: 32,
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Close settings'));
        await tester.pumpAndSettle();
        await tester.pump(const Duration(milliseconds: 500));
        final after = repository.saved!.locator as TextOffsetLocator;
        expect(after.textRange!.start, before.textRange!.start);
        expect(after.textRange!.revision, before.textRange!.revision);
        final viewport = tester
            .widgetList<FlowContentViewport>(find.byType(FlowContentViewport))
            .where((w) => !w.previewOnly)
            .first;
        expect(viewport.pagePadding.top, 40);
        expect(viewport.pagePadding.bottom, 32);
        final paragraphs = tester
            .renderObjectList<RenderParagraph>(find.byType(RichText))
            .where((r) => r.text.toPlainText().contains('Paragraph '))
            .toList();
        final rendered = paragraphs.map((r) => r.text.toPlainText()).toList();
        expect(
          rendered.any((p) => p.startsWith('\ufffc')),
          isTrue,
          reason: rendered
              .take(2)
              .map((p) => p.substring(0, p.length.clamp(0, 45)))
              .join('|'),
        );
        final indented = paragraphs.firstWhere(
          (p) => p.text.toPlainText().startsWith('\ufffc'),
        );
        final firstGlyph = indented
            .getBoxesForSelection(
              const TextSelection(baseOffset: 1, extentOffset: 2),
            )
            .first;
        expect(
          firstGlyph.left,
          greaterThanOrEqualTo(30),
          reason: 'First-line indent must occupy visible width',
        );
        final index = viewport.textIndex!;
        expect(
          index.mapParagraphs(rendered).every((offset) => offset != null),
          isTrue,
        );
        final joined = rendered.join().replaceAll('\ufffc', '');
        final selected = joined.indexOf('Paragraph 1 ');
        final range = index.selectionRange(
          rendered,
          selected + 1,
          selected + 1 + 'Paragraph 1'.length,
          'Paragraph 1',
        );
        expect(range, isNotNull);
        expect(index.textFor(range!), 'Paragraph 1');
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'book setting snapshots isolate edits and switching off restores current global defaults',
    (tester) async {
      final global = _TextReadingPreferencesRepository(
        TextReadingPreferences.defaults,
      );
      await tester.pumpWidget(
        _readerApp(_documentWithTableOfContents, preferencesRepository: global),
      );
      await tester.pumpAndSettle();
      await _showReaderControls(tester);
      await tapReaderAction(tester, 'Reading settings');
      await tester.pumpAndSettle();
      final scope = tester.widget<SwitchListTile>(
        find.widgetWithText(SwitchListTile, 'Settings for this book only'),
      );
      scope.onChanged!(true);
      await tester.pumpAndSettle();
      var settings = tester.widget<ReaderFontSettings>(
        find.byType(ReaderFontSettings),
      );
      await settings.onChanged!(
        settings.preferences.copyWith(paragraphSpacing: 24),
      );
      await tester.pumpAndSettle();
      expect(global.preferences.paragraphSpacing, 0);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(FlowReaderPage)),
      );
      expect(
        (await container
                .read(textReadingOverrideRepositoryProvider)
                .load(_publicationId))!
            .paragraphSpacing,
        24,
      );
      await global.save(global.preferences.copyWith(letterSpacing: 2));
      container.invalidate(textReadingPreferencesProvider);
      await tester.pumpAndSettle();
      tester
          .widget<SwitchListTile>(
            find.widgetWithText(SwitchListTile, 'Settings for this book only'),
          )
          .onChanged!(false);
      await tester.pumpAndSettle();
      settings = tester.widget<ReaderFontSettings>(
        find.byType(ReaderFontSettings),
      );
      expect(settings.preferences.paragraphSpacing, 0);
      expect(settings.preferences.letterSpacing, 2);
      expect(
        await container
            .read(textReadingOverrideRepositoryProvider)
            .load(_publicationId),
        isNull,
      );
      expect(tester.takeException(), isNull);
    },
  );

  for (final html in [false, true]) {
    testWidgets(
      '${html ? 'EPUB' : 'TXT'} applies primary and CJK fallback fonts and keeps its anchor after change',
      (tester) async {
        final text = List.generate(
          100,
          (index) => 'Paragraph $index 中文阅读定位保持。 Some text for pagination.',
        ).join('\n');
        final document = FlowDocument(
          publicationId: _publicationId,
          chapters: [
            FlowChapter(
              index: 0,
              title: 'Fonts',
              text: text,
              transitionalHtml: html
                  ? '<p>${text.replaceAll('\n', '</p><p>')}</p>'
                  : null,
            ),
          ],
        );
        final repository = _ReadingProgressRepository();
        await tester.pumpWidget(
          _readerApp(document, progressRepository: repository),
        );
        await tester.pumpAndSettle();
        if (html) {
          expect(
            tester
                .widgetList<Html>(find.byType(Html))
                .first
                .style['*']!
                .fontFamily,
            isNull,
            reason: 'Default preferences must allow packaged font families',
          );
        }
        await _showReaderControls(tester);
        tester
            .widget<ReaderPageNavigation>(find.byType(ReaderPageNavigation))
            .onPageSelected(3);
        await tester.pumpAndSettle();
        await tester.pump(const Duration(milliseconds: 500));
        final before =
            (repository.saved!.locator as TextOffsetLocator).textRange!.start;
        expect(before, greaterThan(0));
        await tapReaderAction(tester, 'Reading settings');
        await tester.pumpAndSettle();
        final settings = tester.widget<ReaderFontSettings>(
          find.byType(ReaderFontSettings),
        );
        await settings.onChanged!(
          settings.preferences.copyWith(fontId: 'serif', fallbackFontId: 'cjk'),
        );
        await tester.pumpAndSettle();
        // 关闭设置后检查正文渲染所用的实际样式与恢复位置。
        await tester.tap(find.byTooltip('Close settings'));
        await tester.pumpAndSettle();
        await tester.pump(const Duration(milliseconds: 500));
        final after =
            (repository.saved!.locator as TextOffsetLocator).textRange!.start;
        expect(after, before);
        if (html) {
          final style = tester
              .widgetList<Html>(find.byType(Html))
              .first
              .style['*']!;
          expect(style.fontFamily, 'Times');
          expect(style.fontFamilyFallback, ['CJK']);
        } else {
          final styles = tester
              .widgetList<Text>(find.byType(Text))
              .map((w) => w.textSpan)
              .whereType<TextSpan>()
              .expand((s) => s.children ?? <InlineSpan>[])
              .map((s) => s.style)
              .where((s) => s?.fontFamily == 'Times');
          expect(styles, isNotEmpty);
          expect(styles.first!.fontFamilyFallback, ['CJK']);
        }
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'search result jumps across chapters and within the current chapter',
    (tester) async {
      final text = List.generate(
        150,
        (i) =>
            'Paragraph $i contains a search target and enough text for layout.',
      ).join('\n');
      final document = FlowDocument(
        publicationId: _publicationId,
        chapters: [
          const FlowChapter(index: 0, title: 'First', text: 'Beginning'),
          FlowChapter(
            index: 1,
            sourceKey: 'second',
            title: 'Second',
            text: text,
          ),
        ],
      );
      await tester.pumpWidget(_readerApp(document));
      await tester.pumpAndSettle();
      await _showReaderControls(tester);
      await tapReaderAction(tester, 'Search in book');
      await tester.pumpAndSettle();
      final panel = tester.widget<ReaderSearchPanel>(
        find.byType(ReaderSearchPanel),
      );
      await tester.enterText(
        find.byKey(const Key('reader-search-query')),
        'Paragraph 90',
      );
      await tester.runAsync(() async {
        await tester.testTextInput.receiveAction(TextInputAction.search);
        while (panel.controller.searching) {
          await Future<void>.delayed(const Duration(milliseconds: 5));
        }
      });
      await tester.pumpAndSettle();
      expect(panel.controller.hits, hasLength(1));
      await tester.tap(find.byKey(const Key('reader-search-hit-0')));
      await tester.pumpAndSettle();
      expect(find.byType(ReaderSearchPanel), findsNothing);
      final renderer = tester.widget<FlowChapterRenderer>(
        find.byType(FlowChapterRenderer).last,
      );
      expect(renderer.chapter.index, 1);
      final viewport = tester.widget<FlowContentViewport>(
        find.byType(FlowContentViewport).last,
      );
      expect(viewport.position.textRange!.start, greaterThan(3000));
      expect(
        viewport.position.textRange!.chapterKey,
        startsWith('flow-selection:'),
      );
      final sourceView = tester
          .widgetList<FlowBookSelectionView>(find.byType(FlowBookSelectionView))
          .where((view) => !view.previewOnly)
          .single;
      expect(sourceView.initialPosition.textRange!.chapterKey, 'second');
      await _showReaderControls(tester);
      await tapReaderAction(tester, 'Search in book');
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<ReaderSearchPanel>(find.byType(ReaderSearchPanel))
            .controller
            .hits,
        hasLength(1),
      );
      await tester.enterText(
        find.byKey(const Key('reader-search-query')),
        'Paragraph 20',
      );
      await tester.runAsync(() async {
        await tester.testTextInput.receiveAction(TextInputAction.search);
        while (panel.controller.searching) {
          await Future<void>.delayed(const Duration(milliseconds: 5));
        }
      });
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('reader-search-hit-0')));
      await tester.pumpAndSettle();
      final nextViewport = tester.widget<FlowContentViewport>(
        find.byType(FlowContentViewport).last,
      );
      expect(
        nextViewport.position.textRange!.start,
        lessThan(viewport.position.textRange!.start),
      );
      final targetPage = tester
          .widget<ReaderPageInput>(find.byType(ReaderPageInput))
          .currentPage;
      expect(targetPage, greaterThan(1));
      tester
          .widget<ReaderPageInput>(find.byType(ReaderPageInput))
          .onPageSelected(2);
      await tester.pumpAndSettle();
      await _showReaderControls(tester);
      await tapReaderAction(tester, 'Search in book');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('reader-search-hit-0')));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<ReaderPageInput>(find.byType(ReaderPageInput))
            .currentPage,
        targetPage,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'remount waits for refreshed progress instead of latching the cached locator',
    (tester) async {
      final repository = _ReloadingProgressRepository();
      final loaded = <int>[];
      await tester.pumpWidget(
        _readerApp(
          _documentWithTableOfContents,
          progressRepository: repository,
          onLoadChapter: loaded.add,
          readerKey: const ValueKey('first-reader'),
        ),
      );
      await tester.pumpAndSettle();
      final container = ProviderScope.containerOf(
        tester.element(find.byType(FlowReaderPage)),
      );
      final refresh = Completer<ReadingProgress?>();
      repository.refresh = refresh.future;
      container.invalidate(readingProgressProvider(_publicationId));
      loaded.clear();
      await tester.pumpWidget(
        _readerApp(
          _documentWithTableOfContents,
          progressRepository: repository,
          onLoadChapter: loaded.add,
          readerKey: const ValueKey('reopened-reader'),
        ),
      );
      await tester.pump();
      expect(loaded, isEmpty);
      expect(find.byType(CircularProgressIndicator), findsWidgets);
      refresh.complete(
        ReadingProgress(
          publicationId: _publicationId,
          locator: const TextOffsetLocator(chapterIndex: 1, offset: 0),
          updatedAt: DateTime(2026),
        ),
      );
      await tester.pumpAndSettle();
      expect(loaded, [1]);
      expect(
        tester
            .widget<FlowChapterRenderer>(find.byType(FlowChapterRenderer))
            .chapter
            .index,
        1,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  setUp(() => SharedPreferences.setMockInitialValues({}));
  testWidgets(
    'background flushes text progress before debounce and retries failed writes',
    (tester) async {
      final repository = _ReadingProgressRepository(failWrites: true);
      await tester.pumpWidget(
        _readerApp(
          _documentWithTableOfContents,
          progressRepository: repository,
        ),
      );
      await tester.pumpAndSettle();
      expect(repository.saveCalls, 0);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      await tester.pump();
      expect(repository.saved, isNull);
      expect(repository.saveCalls, 1);
      repository.failWrites = false;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      expect(repository.saved, isNotNull);
      expect(repository.saveCalls, 2);
      expect(
        (repository.saved!.locator as TextOffsetLocator).textRange,
        isNotNull,
      );
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('应用退出时在正文防抖结束前保存定位，不依赖页面销毁', (tester) async {
    final repository = _ReadingProgressRepository();
    await tester.pumpWidget(
      _readerApp(_documentWithTableOfContents, progressRepository: repository),
    );
    await tester.pumpAndSettle();
    expect(repository.saveCalls, 0);
    await tester.binding.handleRequestAppExit();
    expect(repository.saveCalls, 1);
    expect(
      (repository.saved!.locator as TextOffsetLocator).textRange,
      isNotNull,
    );
    await tester.pumpWidget(const SizedBox());
    expect(repository.saveCalls, 1);
  });

  testWidgets(
    'closing before the debounce flushes the last reported position',
    (tester) async {
      final repository = _ReadingProgressRepository();
      await tester.pumpWidget(
        _readerApp(
          _documentWithTableOfContents,
          progressRepository: repository,
        ),
      );
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      final saved = repository.saved!.locator as TextOffsetLocator;
      expect(saved.chapterIndex, 0);
      expect(saved.textRange, isNotNull);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'closing an unresolved position preserves the persisted progress',
    (tester) async {
      final old = ReadingProgress(
        publicationId: _publicationId,
        locator: TextOffsetLocator(
          chapterIndex: 0,
          offset: 900,
          textRange: TextRange(
            chapterKey: 'epub:body.xhtml#',
            revision: 'old',
            start: 50,
            end: 50,
          ),
        ),
        updatedAt: DateTime(2026),
        progression: .7,
      );
      final repository = _ReadingProgressRepository(pending: Future.value(old));
      await tester.pumpWidget(
        _readerApp(
          const FlowDocument(
            publicationId: _publicationId,
            chapters: [
              FlowChapter(
                index: 0,
                sourceKey: 'epub:body.xhtml#',
                title: 'Changed',
                text: 'Changed content.',
              ),
            ],
          ),
          progressRepository: repository,
        ),
      );
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 500));
      expect(
        find.byKey(const Key('flow-position-unavailable')),
        findsOneWidget,
      );
      expect(repository.saved, isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      expect(repository.saved, isNull);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'restores reordered chapters by stable key and persists the text range',
    (tester) async {
      const target = FlowChapter(
        index: 1,
        sourceKey: 'epub:target.xhtml#',
        title: 'Target',
        text: 'Stable body text.',
      );
      final range = FlowTextIndex(target).range(3, 3);
      final repository = _ReadingProgressRepository(
        pending: Future.value(
          ReadingProgress(
            publicationId: _publicationId,
            locator: TextOffsetLocator(
              chapterIndex: 0,
              offset: 0,
              textRange: range,
            ),
            updatedAt: DateTime(2026),
          ),
        ),
      );
      final loaded = <int>[];
      await tester.pumpWidget(
        _readerApp(
          const FlowDocument(
            publicationId: _publicationId,
            chapters: [
              FlowChapter(
                index: 0,
                sourceKey: 'epub:new.xhtml#',
                title: 'New',
                text: 'New chapter.',
              ),
              target,
            ],
          ),
          progressRepository: repository,
          onLoadChapter: loaded.add,
        ),
      );
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 500));
      expect(loaded, [1]);
      final saved = repository.saved!.locator as TextOffsetLocator;
      expect(saved.chapterIndex, 1);
      expect(saved.chapterId, target.sourceKey);
      expect(saved.textRange!.start, 3);
      expect(saved.textRange!.revision, range.revision);
      expect(find.byKey(const Key('flow-position-unavailable')), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  for (final size in [
    const Size(390, 844),
    const Size(800, 1000),
    const Size(1200, 820),
  ]) {
    testWidgets(
      'text outline reveals the restored chapter and updates after selection at $size',
      (tester) async {
        await _setWindowSize(tester, size);
        final progress = _ReadingProgressRepository(
          pending: Future.value(
            ReadingProgress(
              publicationId: _publicationId,
              locator: const TextOffsetLocator(chapterIndex: 180, offset: 0),
              updatedAt: DateTime(2026),
            ),
          ),
        );
        await tester.pumpWidget(
          _readerApp(
            FlowDocument(
              publicationId: _publicationId,
              chapters: [
                for (var index = 0; index < 200; index++)
                  FlowChapter(
                    index: index,
                    title: 'Chapter ${index + 1}',
                    text: 'Body ${index + 1}',
                  ),
              ],
            ),
            progressRepository: progress,
          ),
        );
        await tester.pumpAndSettle();
        await _showReaderControls(tester);
        await tapReaderAction(tester, 'Table of contents');
        await tester.pumpAndSettle();
        final current = find.byKey(const Key('text-reader-toc-180'));
        expect(current.hitTestable(), findsOneWidget);
        expect(tester.widget<ListTile>(current).selected, isTrue);
        expect(
          find.text('Current position · Chapter 181 of 200'),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('text-reader-toc-181')));
        await tester.pumpAndSettle();
        await tapReaderAction(tester, 'Table of contents');
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<ListTile>(find.byKey(const Key('text-reader-toc-181')))
              .selected,
          isTrue,
        );
        expect(
          find.text('Current position · Chapter 182 of 200'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets(
    'distant chapters release cached bodies and wait for a fresh read on return',
    (tester) async {
      await _setWindowSize(tester, const Size(390, 844));
      final session = _ReloadableChapterSession();
      await tester.pumpWidget(
        _readerApp(
          session.document,
          preferences: const TextReadingPreferences(
            mode: TextReadingMode.scroll,
          ),
          sessionFactory: _FixedSessionFactory(session),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> choose(int i) async {
        await _showReaderControls(tester);
        await tapReaderAction(tester, 'Table of contents');
        await tester.pumpAndSettle();
        final target = find.byKey(Key('text-reader-toc-$i'));
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
        await tester.tap(target);
      }

      for (var i = 1; i < 5; i++) {
        await choose(i);
        await tester.pumpAndSettle();
        expect(
          tester
              .widgetList<FlowChapterRenderer>(find.byType(FlowChapterRenderer))
              .where((r) => !r.previewOnly)
              .single
              .chapter
              .index,
          i,
        );
      }
      final reload = session.pending = Completer<FlowChapter>();
      await choose(0);
      await tester.pump(const Duration(milliseconds: 500));
      expect(
        tester
            .widgetList<FlowChapterRenderer>(find.byType(FlowChapterRenderer))
            .where((r) => r.chapter.index == 0),
        isEmpty,
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      reload.complete(
        const FlowChapter(
          index: 0,
          title: 'Chapter 0',
          text: 'Refreshed body',
          sourceKey: 'body:0',
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester
            .widgetList<FlowChapterRenderer>(find.byType(FlowChapterRenderer))
            .where((r) => !r.previewOnly)
            .single
            .chapter
            .text,
        'Refreshed body',
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('sparse outline marks the entry containing the current chapter', (
    tester,
  ) async {
    final progress = _ReadingProgressRepository(
      pending: Future.value(
        ReadingProgress(
          publicationId: _publicationId,
          locator: const TextOffsetLocator(chapterIndex: 2, offset: 0),
          updatedAt: DateTime(2026),
        ),
      ),
    );
    await tester.pumpWidget(
      _readerApp(
        FlowDocument(
          publicationId: _publicationId,
          chapters: [
            for (var index = 0; index < 5; index++)
              FlowChapter(
                index: index,
                title: 'Chapter $index',
                text: 'Body $index',
              ),
          ],
          tableOfContents: const [
            FlowTableOfContentsEntry(title: 'Part one', chapterIndex: 0),
            FlowTableOfContentsEntry(title: 'Part two', chapterIndex: 3),
          ],
        ),
        progressRepository: progress,
      ),
    );
    await tester.pumpAndSettle();
    await _showReaderControls(tester);
    await tapReaderAction(tester, 'Table of contents');
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<ListTile>(find.byKey(const Key('text-reader-toc-0')))
          .selected,
      isTrue,
    );
    expect(
      tester
          .widget<ListTile>(find.byKey(const Key('text-reader-toc-1')))
          .selected,
      isFalse,
    );
    expect(find.text('Current position · Chapter 3 of 5'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  for (final preferences in [
    const TextReadingPreferences(),
    const TextReadingPreferences(doublePage: true),
    const TextReadingPreferences(mode: TextReadingMode.scroll),
  ]) {
    testWidgets(
      'text side taps navigate ${preferences.mode} doublePage=${preferences.doublePage}',
      (tester) async {
        await _setWindowSize(tester, const Size(800, 1000));
        final progress = _ReadingProgressRepository();
        await tester.pumpWidget(
          _readerApp(
            FlowDocument(
              publicationId: _publicationId,
              chapters: [
                FlowChapter(
                  index: 0,
                  title: 'Long chapter',
                  text: List.filled(
                    100,
                    'Read the next line and keep the text anchor.\n',
                  ).join(),
                ),
              ],
            ),
            preferences: preferences,
            progressRepository: progress,
          ),
        );
        await tester.pumpAndSettle();
        if (preferences.mode == TextReadingMode.scroll) {
          await tester.drag(
            find.byKey(const Key('flow-content-scroll')),
            const Offset(0, -150),
          );
          await tester.pumpAndSettle();
          await tester.tapAt(const Offset(100, 400));
          await tester.pump(kDoubleTapTimeout);
          await tester.pumpAndSettle();
          await tester.pump(const Duration(milliseconds: 500));
          expect((progress.saved!.locator as TextOffsetLocator).offset, 0);
        }
        await tester.tapAt(const Offset(700, 400));
        await tester.pump(kDoubleTapTimeout);
        await tester.pumpAndSettle();
        await tester.pump(const Duration(milliseconds: 500));
        expect(
          (progress.saved!.locator as TextOffsetLocator).offset,
          greaterThan(0),
        );
        expect(
          tester
              .widget<AnimatedOpacity>(
                find.byKey(const Key('text-reader-toolbar-visibility')),
              )
              .opacity,
          0,
        );
        await tester.tapAt(const Offset(100, 400));
        await tester.pump(kDoubleTapTimeout);
        await tester.pumpAndSettle();
        await tester.pump(const Duration(milliseconds: 500));
        expect((progress.saved!.locator as TextOffsetLocator).offset, 0);
        await tester.tapAt(const Offset(400, 400));
        await tester.pump(kDoubleTapTimeout);
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<AnimatedOpacity>(
                find.byKey(const Key('text-reader-toolbar-visibility')),
              )
              .opacity,
          1,
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets(
    'book page input jumps across unloaded chapters and signals the end',
    (tester) async {
      final repository = _ReadingProgressRepository();
      await tester.pumpWidget(
        _readerApp(
          FlowDocument(
            publicationId: _publicationId,
            chapters: [
              FlowChapter(
                index: 0,
                title: 'First',
                text: List.filled(100, 'A longer first chapter.\n').join(),
              ),
              const FlowChapter(
                index: 1,
                title: 'Second',
                text: 'Second chapter.',
              ),
              const FlowChapter(
                index: 2,
                title: 'Third',
                text: 'Third chapter.',
              ),
              const FlowChapter(index: 3, title: 'Last', text: 'Last chapter.'),
            ],
          ),
          progressRepository: repository,
        ),
      );
      await tester.pumpAndSettle();
      await _showReaderControls(tester);
      var navigation = tester.widget<ReaderPageNavigation>(
        find.byType(ReaderPageNavigation),
      );
      expect(find.textContaining('≈'), findsNothing);
      expect(find.textContaining('about'), findsNothing);
      final input = find.byKey(const Key('reader-page-input'));
      await tester.enterText(input, navigation.pageCount.toString());
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 500));
      expect((repository.saved!.locator as TextOffsetLocator).chapterIndex, 3);
      navigation = tester.widget<ReaderPageNavigation>(
        find.byType(ReaderPageNavigation),
      );
      expect(navigation.currentPage, navigation.pageCount);
      expect(find.text('You have reached the end of the book'), findsOneWidget);
      await tester.enterText(input, '1');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 500));
      expect((repository.saved!.locator as TextOffsetLocator).chapterIndex, 0);
      expect(_pageInput(tester).controller!.text, '1');
      expect(find.text('You have reached the end of the book'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('empty text publications keep the close action available', (
    tester,
  ) async {
    await tester.pumpWidget(
      _readerApp(
        const FlowDocument(publicationId: _publicationId, chapters: []),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byTooltip('Close'), findsOneWidget);
    expect(find.byTooltip('Reading settings').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final size in [
    const Size(390, 844),
    const Size(800, 1000),
    const Size(1200, 820),
  ]) {
    testWidgets(
      'reading controls start hidden and toggle by tapping text at $size',
      (tester) async {
        await _setWindowSize(tester, size);
        await tester.pumpWidget(_readerApp(_documentWithTableOfContents));
        await tester.pumpAndSettle();
        expect(find.byTooltip('Reading settings').hitTestable(), findsNothing);
        expect(
          find.byKey(const Key('text-reader-desktop-table-of-contents')),
          findsNothing,
        );
        final stage = find.byKey(const Key('text-reader-stage-gesture'));
        expect(tester.getSize(stage), Size(size.width, size.height));
        await tester.tapAt(tester.getCenter(stage));
        await tester.pump(kDoubleTapTimeout);
        await tester.pumpAndSettle();
        expect(
          find.byTooltip('Reading settings').hitTestable(),
          findsOneWidget,
        );
        await tester.tapAt(tester.getCenter(stage));
        await tester.pump(kDoubleTapTimeout);
        await tester.pumpAndSettle();
        expect(find.byTooltip('Reading settings').hitTestable(), findsNothing);
        expect(tester.getSize(stage), Size(size.width, size.height));
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'cancelled boundary preview preserves the previous chapter restore anchor',
    (tester) async {
      await tester.pumpWidget(
        _readerApp(
          FlowDocument(
            publicationId: _publicationId,
            chapters: [
              FlowChapter(
                index: 0,
                title: 'Long first',
                text: List.filled(160, 'Original chapter anchor.\n').join(),
              ),
              const FlowChapter(
                index: 1,
                title: 'Second',
                text: 'Current source',
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _showReaderControls(tester);
      await tapReaderAction(tester, 'Table of contents');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('text-reader-toc-1')));
      await tester.pumpAndSettle();
      final bounds = tester.getRect(
        find.byKey(const Key('text-reader-content')),
      );
      final drag = await tester.startGesture(
        Offset(bounds.left + 40, bounds.center.dy),
      );
      await drag.moveTo(
        Offset(bounds.left + 100, bounds.center.dy + 10),
        timeStamp: const Duration(milliseconds: 100),
      );
      await tester.pumpAndSettle();
      await drag.up(timeStamp: const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(find.text('Current source').hitTestable(), findsOneWidget);
      await tapReaderAction(tester, 'Table of contents');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('text-reader-toc-0')));
      await tester.pumpAndSettle();
      expect(_pageInput(tester).controller!.text, '1');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'chapter handoff keeps the same viewport while pagination becomes ready',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(top: 24, bottom: 24);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPadding);
      await tester.pumpWidget(_readerApp(_documentWithTableOfContents));
      await tester.pumpAndSettle();
      await _showReaderControls(tester);
      final bounds = tester.getRect(
        find.byKey(const Key('text-reader-content')),
      );
      await tapReaderAction(tester, 'Table of contents');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('text-reader-toc-1')));
      for (var frame = 0; frame < 5; frame++) {
        await tester.pump(const Duration(milliseconds: 20));
        expect(
          tester.getRect(find.byKey(const Key('text-reader-content'))),
          bounds,
        );
      }
      await tester.pumpAndSettle();
      expect(find.text('Continue').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  for (final startChapter in [0, 2]) {
    testWidgets('opening EPUB only loads the restored chapter $startChapter', (
      tester,
    ) async {
      final loads = <int>[];
      await tester.pumpWidget(
        _readerApp(
          FlowDocument(
            publicationId: _publicationId,
            chapters: [
              for (var index = 0; index < 4; index++)
                FlowChapter(
                  index: index,
                  title: 'Chapter $index',
                  text: 'Content $index',
                ),
            ],
          ),
          progressRepository: _ReadingProgressRepository(
            pending: Future.value(
              ReadingProgress(
                publicationId: _publicationId,
                locator: TextOffsetLocator(
                  chapterIndex: startChapter,
                  offset: 0,
                ),
                updatedAt: DateTime(2026),
              ),
            ),
          ),
          onLoadChapter: loads.add,
        ),
      );
      await tester.pumpAndSettle();
      expect(loads, [startChapter]);
      expect(find.text('Content $startChapter').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets(
    'loads chapter renderers on demand and saves only the active position',
    (tester) async {
      final repository = _ReadingProgressRepository();
      await tester.pumpWidget(
        _readerApp(
          FlowDocument(
            publicationId: _publicationId,
            chapters: [
              for (var i = 0; i < 5; i++)
                FlowChapter(index: i, title: 'Chapter $i', text: 'Content $i'),
            ],
          ),
          progressRepository: repository,
        ),
      );
      await tester.pumpAndSettle();
      await _showReaderControls(tester);
      expect(
        tester
            .widgetList<FlowChapterRenderer>(find.byType(FlowChapterRenderer))
            .map((w) => w.chapter.index)
            .toSet(),
        {0},
      );
      await tapReaderAction(tester, 'Table of contents');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('text-reader-toc-3')));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 500));
      expect(
        tester
            .widgetList<FlowChapterRenderer>(find.byType(FlowChapterRenderer))
            .map((w) => w.chapter.index)
            .toSet(),
        {3},
      );
      expect((repository.saved!.locator as TextOffsetLocator).chapterIndex, 3);
      expect(find.text('Content 3').hitTestable(), findsOneWidget);
      expect(find.text('Content 2').hitTestable(), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'failed cached neighbor can retry and the prepared renderer survives commit',
    (tester) async {
      var attempts = 0;
      final repository = _ReadingProgressRepository();
      await tester.pumpWidget(
        _readerApp(
          _documentWithTableOfContents,
          progressRepository: repository,
          onLoadChapter: (index) {
            if (index == 1 && ++attempts == 1) {
              throw StateError('Transient chapter failure');
            }
          },
        ),
      );
      await tester.pumpAndSettle();
      await _showReaderControls(tester);
      await tester.pump(const Duration(milliseconds: 500));
      final bounds = tester.getRect(
        find.byKey(const Key('text-reader-content')),
      );
      final failedDrag = await tester.startGesture(
        Offset(bounds.right - 40, bounds.center.dy),
      );
      await failedDrag.moveTo(Offset(bounds.left + 40, bounds.center.dy + 20));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('reader-page-curl')), findsNothing);
      await failedDrag.up();
      await tester.pumpAndSettle();
      expect(attempts, 1);
      expect((repository.saved!.locator as TextOffsetLocator).chapterIndex, 0);
      final drag = await tester.startGesture(
        Offset(bounds.right - 40, bounds.center.dy),
      );
      await drag.moveTo(Offset(bounds.left + 40, bounds.center.dy + 20));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('reader-page-curl')), findsOneWidget);
      final target = find.byWidgetPredicate(
        (w) => w is FlowChapterRenderer && w.chapter.index == 1,
      );
      final prepared = tester.element(target);
      expect((repository.saved!.locator as TextOffsetLocator).chapterIndex, 0);
      await drag.up();
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.element(target), same(prepared));
      expect(attempts, 2);
      expect((repository.saved!.locator as TextOffsetLocator).chapterIndex, 1);
      expect(find.text('Continue').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'page progress updates do not reload or rebuild chapter content',
    (tester) async {
      var loads = 0;
      await tester.pumpWidget(
        _readerApp(
          FlowDocument(
            publicationId: _publicationId,
            chapters: [
              FlowChapter(
                index: 0,
                title: 'Long chapter',
                text: List.filled(
                  160,
                  'Stable chapter content and pagination.\n',
                ).join(),
              ),
            ],
          ),
          onLoadChapter: (_) => loads++,
        ),
      );
      await tester.pumpAndSettle();
      await _showReaderControls(tester);
      final initialLoads = loads;
      expect(initialLoads, greaterThan(0));
      for (var page = 2; page <= 3; page++) {
        await tester.tap(find.byTooltip('Next page'));
        await tester.pumpAndSettle();
        expect(_pageInput(tester).controller!.text, '$page');
        expect(loads, initialLoads);
      }
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'curl previews chapters without saving and commits correct anchors in both directions',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repository = _ReadingProgressRepository();
      await tester.pumpWidget(
        _readerApp(
          _documentWithTableOfContents,
          progressRepository: repository,
        ),
      );
      await tester.pumpAndSettle();
      await _showReaderControls(tester);
      await tester.pump(const Duration(milliseconds: 500));
      expect((repository.saved!.locator as TextOffsetLocator).chapterIndex, 0);
      final bounds = tester.getRect(
        find.byKey(const Key('text-reader-content')),
      );
      final forward = await tester.startGesture(
        Offset(bounds.right - 40, bounds.center.dy),
      );
      await forward.moveTo(Offset(bounds.left + 70, bounds.center.dy + 20));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('reader-page-curl')), findsOneWidget);
      expect((repository.saved!.locator as TextOffsetLocator).chapterIndex, 0);
      await forward.up();
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Continue'), findsOneWidget);
      expect((repository.saved!.locator as TextOffsetLocator).chapterIndex, 1);
      expect(repository.saved!.progression, 1);
      final backward = await tester.startGesture(
        Offset(bounds.left + 40, bounds.center.dy),
      );
      await backward.moveTo(Offset(bounds.right - 60, bounds.center.dy + 20));
      await tester.pumpAndSettle();
      expect((repository.saved!.locator as TextOffsetLocator).chapterIndex, 1);
      await backward.up();
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Read'), findsOneWidget);
      expect((repository.saved!.locator as TextOffsetLocator).chapterIndex, 0);
      expect(repository.saved!.progression, inExclusiveRange(0, 1));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'page buttons cross chapter boundaries and return to the last page',
    (tester) async {
      final repository = _ReadingProgressRepository();
      await tester.pumpWidget(
        _readerApp(
          FlowDocument(
            publicationId: _publicationId,
            chapters: [
              FlowChapter(
                index: 0,
                title: 'Long first',
                text: List.filled(100, 'First chapter line\n').join(),
              ),
              const FlowChapter(index: 1, title: 'Second', text: 'Arrival'),
            ],
          ),
          progressRepository: repository,
        ),
      );
      await tester.pumpAndSettle();
      await _showReaderControls(tester);
      await tapReaderAction(tester, 'Table of contents');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('text-reader-toc-1')));
      await tester.pumpAndSettle();
      expect(find.text('Arrival'), findsOneWidget);
      await tester.tap(find.byTooltip('Previous page'));
      await tester.pumpAndSettle();
      final page = int.parse(_pageInput(tester).controller!.text);
      final count = tester
          .widget<ReaderPageNavigation>(find.byType(ReaderPageNavigation))
          .pageCount;
      expect(page, count - 1);
      expect(page, greaterThan(1));
      await tester.tap(find.byTooltip('Next page'));
      await tester.pumpAndSettle();
      expect(find.text('Arrival'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 500));
      expect((repository.saved!.locator as TextOffsetLocator).chapterIndex, 1);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'waits for saved progress and keeps reading after a write failure',
    (tester) async {
      final pending = Completer<ReadingProgress?>();
      final repository = _ReadingProgressRepository(
        pending: pending.future,
        failWrites: true,
      );
      await tester.pumpWidget(
        _readerApp(
          _documentWithTableOfContents,
          progressRepository: repository,
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(repository.saved, isNull);
      expect(find.text('Read'), findsNothing);
      pending.complete(
        ReadingProgress(
          publicationId: _publicationId,
          locator: const TextOffsetLocator(chapterIndex: 1, offset: 0),
          updatedAt: DateTime(2026),
        ),
      );
      await tester.pumpAndSettle();
      await _showReaderControls(tester);
      expect(find.text('Continue'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.byTooltip('Previous page'));
      await tester.pumpAndSettle();
      expect(find.text('Read'), findsOneWidget);
      expect(tester.takeException(), isNull);
      repository.failWrites = false;
      await tester.tap(find.byTooltip('Next page'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 500));
      expect((repository.saved!.locator as TextOffsetLocator).chapterIndex, 1);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'EPUB notes preserve position and links support exact jumps and return',
    (tester) async {
      final directory = await tester.runAsync(
        () => Directory.systemTemp.createTemp('fbooks-link-widget-'),
      );
      final file = File('${directory!.path}/links.epub');
      final session = await tester.runAsync(() async {
        await writeEpubLinkFixture(file);
        final reader = await LocalFlowReadingSessionFactory().open(
          Publication(
            id: _publicationId,
            source: _publication.source,
            title: 'Links',
            format: PublicationFormat.epub,
            assets: [
              PublicationAsset(
                id: 'links-asset',
                publicationId: _publicationId,
                kind: PublicationAssetKind.localFile,
                location: file.uri,
              ),
            ],
          ),
        );
        final loaded = [
          await reader.loadChapter(0),
          await reader.loadChapter(1),
        ];
        return _TrackingLinkSession(reader, loaded);
      });
      addTearDown(
        () => tester.runAsync(() async {
          await session!.close();
          await directory.delete(recursive: true);
        }),
      );
      final repository = _ReadingProgressRepository();
      await tester.pumpWidget(
        _readerApp(
          session!.document,
          progressRepository: repository,
          sessionFactory: _FixedSessionFactory(session),
        ),
      );
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 500));
      final before = repository.saved;
      Future<void> follow(String label) async {
        await tester.runAsync(() async {
          final finder = find
              .byWidgetPredicate(
                (widget) =>
                    widget is RichText &&
                    widget.text.toPlainText().contains(label),
              )
              .hitTestable()
              .first;
          final paragraph = tester.renderObject<RenderParagraph>(finder);
          final start = paragraph.text.toPlainText().indexOf(label);
          final box = paragraph
              .getBoxesForSelection(
                TextSelection(
                  baseOffset: start,
                  extentOffset: start + label.length,
                ),
              )
              .first;
          await tester.tapAt(paragraph.localToGlobal(box.toRect().center));
          await session.resolving;
          await Future<void>.delayed(Duration.zero);
        });
        await tester.pumpAndSettle();
      }

      await follow('Read note');
      expect(find.byType(FlowFootnoteDialog), findsOneWidget);
      expect(find.textContaining('First footnote text.'), findsWidgets);
      expect(identical(repository.saved, before), isTrue);
      await follow('Nested note');
      expect(find.textContaining('Second footnote text.'), findsWidgets);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      expect(identical(repository.saved, before), isTrue);
      await follow('Missing');
      expect(
        find.text(
          'This link could not be resolved. Your reading position has been kept.',
        ),
        findsOneWidget,
      );
      expect(
        tester
            .widget<ReaderPageInput>(find.byType(ReaderPageInput))
            .currentPage,
        1,
      );
      await follow('Same chapter');
      expect(
        tester
            .widget<ReaderPageInput>(find.byType(ReaderPageInput))
            .currentPage,
        greaterThan(1),
      );
      await tapReaderAction(tester, 'Return to reference');
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<ReaderPageInput>(find.byType(ReaderPageInput))
            .currentPage,
        1,
      );
      await follow('Other chapter');
      expect(
        tester
            .widget<FlowChapterRenderer>(find.byType(FlowChapterRenderer).last)
            .chapter
            .index,
        1,
      );
      await tapReaderAction(tester, 'Return to reference');
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<ReaderPageInput>(find.byType(ReaderPageInput))
            .currentPage,
        1,
      );
      expect(tester.takeException(), isNull);
      // 真实文件清理需在假时钟外完成，再卸载会调用 close 的阅读页。
      await tester.runAsync(session.close);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'late internal link resolutions cannot overwrite newer navigation',
    (tester) async {
      final session = _ControlledLinkSession();
      await tester.pumpWidget(
        _readerApp(
          session.document,
          sessionFactory: _FixedSessionFactory(session),
        ),
      );
      await tester.pumpAndSettle();
      final renderer = tester.widget<FlowChapterRenderer>(
        find.byType(FlowChapterRenderer),
      );
      renderer.onLinkSelected!(
        const FlowLinkTarget(chapterIndex: 0, anchor: 'old'),
      );
      renderer.onLinkSelected!(const FlowLinkTarget(chapterIndex: 1));
      final next = FlowTextIndex(session.document.chapters[1]);
      session.pending[1]!.complete(
        FlowLinkContent(
          locator: TextOffsetLocator(
            chapterIndex: 1,
            offset: 0,
            textRange: next.range(0, 0),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final first = FlowTextIndex(session.document.chapters[0]);
      session.pending[0]!.complete(
        FlowLinkContent(
          locator: TextOffsetLocator(
            chapterIndex: 0,
            offset: 0,
            textRange: first.range(0, 0),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<FlowChapterRenderer>(find.byType(FlowChapterRenderer).last)
            .chapter
            .index,
        1,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('follows an internal EPUB link rendered from XHTML', (
    tester,
  ) async {
    await tester.pumpWidget(
      _readerApp(
        const FlowDocument(
          publicationId: _publicationId,
          chapters: [
            FlowChapter(
              index: 0,
              title: 'First',
              text: '',
              transitionalHtml: '<p><a href="fbooks://chapter/1">Read the next chapter</a></p>',
            ),
            FlowChapter(index: 1, title: 'Second', text: 'Arrival'),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _showReaderControls(tester);

    await tester.tap(find.text('Read the next chapter'));
    await tester.pumpAndSettle();

    expect(find.text('Second'), findsOneWidget);
    expect(find.text('Arrival'), findsOneWidget);
  });

  testWidgets('renders EPUB XHTML images and tables', (tester) async {
    await tester.pumpWidget(
      _readerApp(
        FlowDocument(
          publicationId: _publicationId,
          chapters: [
            FlowChapter(
              index: 0,
              title: 'Illustrated data',
              text: '',
              transitionalHtml:
                  '<p><img src="data:image/gif;base64,R0lGODlhAQABAIAAAAAAAP///ywAAAAAAQABAAACAUwAOw==" /></p>'
                  '<table><tr><th>Year</th><th>Sales</th></tr>'
                  '<tr><td>2025</td><td>42</td></tr></table>',
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _showReaderControls(tester);

    expect(find.byType(Image), findsOneWidget);
    expect(find.text('Sales'), findsOneWidget);
  });

  for (final epub in [false, true]) {
    testWidgets(
      '${epub ? 'EPUB' : 'semantic'} formula entry preserves text and renders fenced matrices in tables',
      (tester) async {
        await _setWindowSize(tester, const Size(390, 844));
        final source =
            '<math><mfenced open="[" close="]"><mtable><mtr><mtd><mi>a</mi></mtd><mtd><mi>b</mi></mtd></mtr><mtr><mtd><mi>c</mi></mtd><mtd><mi>d</mi></mtd></mtr></mtable></mfenced></math>';
        final parsed = parseFlowHtml(
          '<p>Before${source}After</p><table><tr><td>Matrix</td><td>$source</td></tr></table>',
        );
        final formula = parseMathMlFormula(
          math_html.parse(source).querySelector('math')!,
        );
        final element = math_dom.Element.tag(flowFormulaTag)
          ..attributes.addAll(encodeFlowFormula(formula));
        await tester.pumpWidget(
          _readerApp(
            FlowDocument(
              publicationId: _publicationId,
              chapters: [
                FlowChapter(
                  index: 0,
                  title: 'Math',
                  text: 'BeforeAfterMatrix',
                  blocks: epub ? const [] : parsed.blocks,
                  transitionalHtml: epub
                      ? '<p>Before${element.outerHtml}After</p><table><tr><td>Matrix</td><td>${element.outerHtml}</td></tr></table>'
                      : null,
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(ReaderFormula), findsWidgets);
        for (final formula in find.byType(ReaderFormula).evaluate()) {
          final box = formula.findRenderObject()! as RenderBox;
          expect(box.size.width, greaterThan(1));
          expect(box.size.height, greaterThan(10));
        }
        expect(find.text('Formula unavailable'), findsNothing);
        expect(find.textContaining('Before', findRichText: true), findsWidgets);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'EPUB SVG images render through the HTML entry without losing nearby text',
    (tester) async {
      final data = base64Encode(utf8.encode(svgFixture));
      await tester.pumpWidget(
        _readerApp(
          FlowDocument(
            publicationId: _publicationId,
            chapters: [
              FlowChapter(
                index: 0,
                title: 'Vector',
                text: 'BeforeAfter',
                transitionalHtml:
                    '<p>Before</p><img src="data:image/svg+xml;base64,$data" data-fbooks-width="480" data-fbooks-height="240"><p>After</p>',
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(SvgPicture), findsWidgets);
      expect(find.textContaining('Before', findRichText: true), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'showing controls keeps the full viewport and leaves contents closed',
    (tester) async {
      await _setWindowSize(tester, const Size(1200, 820));
      await tester.pumpWidget(
        _readerApp(
          const FlowDocument(
            publicationId: _publicationId,
            chapters: [FlowChapter(index: 0, title: 'First', text: 'Read')],
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _showReaderControls(tester);

      expect(
        find.byKey(const Key('text-reader-desktop-controls')),
        findsOneWidget,
      );
      final footer = tester.getRect(
        find.byKey(const Key('text-reader-desktop-controls')),
      );
      expect(footer.left, 0);
      expect(footer.right, 1200);
      expect(footer.bottom, 820);
      expect(
        find.byKey(const Key('text-reader-desktop-table-of-contents')),
        findsNothing,
      );
      expect(
        tester.getSize(find.byKey(const Key('text-reader-content'))),
        Size(1200, 820),
      );
      expect(find.byTooltip('Reading settings').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('uses an inset dark panel for desktop settings', (tester) async {
    await _setWindowSize(tester, const Size(1200, 820));
    await tester.pumpWidget(
      _readerApp(
        const FlowDocument(
          publicationId: _publicationId,
          chapters: [FlowChapter(index: 0, title: 'First', text: 'Read')],
        ),
        preferences: const TextReadingPreferences(
          appearance: TextReadingAppearance.dark,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _showReaderControls(tester);

    await tester.tap(find.byTooltip('Reading settings').hitTestable());
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('text-reader-desktop-settings')),
      findsOneWidget,
    );
    expect(
      tester
          .getTopRight(find.byKey(const Key('text-reader-desktop-settings')))
          .dx,
      1176,
    );
    expect(
      tester
          .getTopLeft(find.byKey(const Key('text-reader-desktop-settings')))
          .dy,
      32,
    );
    final surface = tester.widget<Material>(
      find.byKey(const Key('text-reading-settings-surface')),
    );
    expect(surface.color, const Color(0xFF242424));
  });

  testWidgets('uses a phone sheet and a centered panel for medium windows', (
    tester,
  ) async {
    await _setWindowSize(tester, const Size(390, 844));
    await tester.pumpWidget(
      _readerApp(
        const FlowDocument(
          publicationId: _publicationId,
          chapters: [FlowChapter(index: 0, title: 'First', text: 'Read')],
        ),
        theme: ThemeData.dark(),
      ),
    );
    await tester.pumpAndSettle();
    await _showReaderControls(tester);

    await tester.tap(find.byTooltip('Reading settings').hitTestable());
    await tester.pumpAndSettle();

    expect(find.byType(BottomSheet), findsOneWidget);
    final heading = tester.widget<Text>(find.text('Reading background'));
    expect(heading.style!.color!.computeLuminance(), lessThan(.2));
    expect(find.byKey(const Key('text-reader-desktop-settings')), findsNothing);

    await tester.tap(find.byTooltip('Close settings'));
    await tester.pumpAndSettle();
    await _setWindowSize(tester, const Size(1024, 820));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('text-reader-desktop-table-of-contents')),
      findsNothing,
    );
    await tester.tap(find.byTooltip('Reading settings').hitTestable());
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    final mediumPanel = tester.getRect(
      find.byKey(const Key('text-reader-desktop-settings')),
    );
    expect(mediumPanel, const Rect.fromLTWH(192, 32, 640, 756));
    expect(
      tester
          .getSize(find.byKey(const Key('text-reading-settings-surface')))
          .width,
      lessThanOrEqualTo(640),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('uses a dark left-side panel for the desktop table of contents', (
    tester,
  ) async {
    await _setWindowSize(tester, const Size(1200, 820));
    await tester.pumpWidget(
      _readerApp(
        _documentWithTableOfContents,
        preferences: const TextReadingPreferences(
          appearance: TextReadingAppearance.dark,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _showReaderControls(tester);

    final panel = find.byKey(
      const Key('text-reader-desktop-table-of-contents'),
    );
    expect(panel, findsNothing);
    await tapReaderAction(tester, 'Table of contents');
    await tester.pumpAndSettle();
    expect(panel, findsOneWidget);
    expect(tester.getTopLeft(panel).dx, 24);
    final surface = tester.widget<Material>(
      find
          .descendant(
            of: find.byKey(const Key('text-reader-table-of-contents-surface')),
            matching: find.byType(Material),
          )
          .first,
    );
    expect(surface.color, const Color(0xFF242424));
    expect(tester.getSize(panel).width, 420);
    expect(find.byType(Dialog), findsNothing);

    await tester.tap(find.byTooltip('Close table of contents'));
    await tester.pumpAndSettle();
    expect(panel, findsNothing);
    await tapReaderAction(tester, 'Table of contents');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Second chapter'));
    await tester.pumpAndSettle();
    expect(find.text('Continue'), findsOneWidget);
    expect(panel, findsNothing);
  });

  for (final html in [false, true]) {
    testWidgets(
      '${html ? 'EPUB' : 'TXT'} page input follows real pagination and preserves its anchor on resize',
      (tester) async {
        await _setWindowSize(tester, const Size(1440, 1000));
        final repository = _ReadingProgressRepository();
        final text = List.generate(
          100,
          (index) =>
              'Paragraph $index. A long chapter remains readable when the window changes size.',
        ).join('\n');
        await tester.pumpWidget(
          _readerApp(
            FlowDocument(
              publicationId: _publicationId,
              chapters: [
                FlowChapter(
                  index: 0,
                  title: 'A long chapter',
                  text: text,
                  transitionalHtml: html
                      ? '<p>${text.replaceAll('\n', '</p><p>')}</p>'
                      : null,
                ),
              ],
            ),
            progressRepository: repository,
          ),
        );
        await tester.pumpAndSettle();
        await _showReaderControls(tester);
        final navigation = tester.widget<ReaderPageNavigation>(
          find.byType(ReaderPageNavigation),
        );
        expect(navigation.currentPage, 1);
        expect(navigation.pageCount, greaterThan(3));
        expect(
          tester
              .widget<Text>(find.byKey(const Key('text-reader-position')))
              .data,
          contains('Chapter 1 of 1'),
        );

        await tester.enterText(find.byKey(const Key('reader-page-input')), '3');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
        expect(_pageInput(tester).controller!.text, '3');
        await tester.pump(const Duration(milliseconds: 500));
        final anchor = repository.saved!.locator as TextOffsetLocator;
        expect(anchor.offset, greaterThan(0));

        await tester.enterText(
          find.byKey(const Key('reader-page-input')),
          '${navigation.pageCount + 1}',
        );
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
        expect(_pageInput(tester).controller!.text, '3');

        await _setWindowSize(tester, const Size(768, 1000));
        await tester.pumpAndSettle();
        await tester.pump(const Duration(milliseconds: 500));
        final resized = repository.saved!.locator as TextOffsetLocator;
        expect(resized.paragraphIndex, anchor.paragraphIndex);
        expect(resized.characterOffset, anchor.characterOffset);
        expect(
          find.byKey(const Key('text-reader-desktop-table-of-contents')),
          findsNothing,
        );
        expect(
          tester.getSize(find.byKey(const Key('flow-content-page'))).width,
          720,
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }

  for (final size in [
    const Size(390, 844),
    const Size(800, 1000),
    const Size(1200, 820),
  ]) {
    testWidgets(
      'text settings persist double pages and keep the choice across modes at $size',
      (tester) async {
        await _setWindowSize(tester, size);
        final preferences = _TextReadingPreferencesRepository(
          TextReadingPreferences.defaults,
        );
        await tester.pumpWidget(
          _readerApp(
            _documentWithTableOfContents,
            preferencesRepository: preferences,
          ),
        );
        await tester.pumpAndSettle();
        await _showReaderControls(tester);
        await tester.tap(find.byTooltip('Reading settings').hitTestable());
        await tester.pumpAndSettle();
        expectCommonReaderSettings(tester);
        await tester.tap(find.text('Double page'));
        await tester.pumpAndSettle();
        expect(preferences.preferences.doublePage, isTrue);
        await tester.tap(find.text('Vertical scroll').last);
        await tester.pumpAndSettle();
        final layout = tester.widget<SegmentedButton<bool>>(
          find.byKey(const Key('text-reading-page-layout')),
        );
        expect(layout.onSelectionChanged, isNull);
        expect(preferences.preferences.doublePage, isTrue);
        await tester.tap(find.text('Page curl').last);
        await tester.pumpAndSettle();
        await selectShaderRenderer(tester);
        expect(
          tester
              .widget<SegmentedButton<bool>>(
                find.byKey(const Key('text-reading-page-layout')),
              )
              .selected,
          {true},
        );

        await tester.tap(
          find.byType(DropdownButtonFormField<TextReadingAppearance>),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Gray').last);
        await tester.pumpAndSettle();
        expect(preferences.preferences.appearance, TextReadingAppearance.gray);
        await tester.tap(find.byTooltip('Close settings'));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Reading settings').hitTestable());
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<SegmentedButton<bool>>(
                find.byKey(const Key('text-reading-page-layout')),
              )
              .selected,
          {true},
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }

  for (final bookOnly in [false, true]) {
    testWidgets(
      'font drag commits the final value once after release (bookOnly=$bookOnly)',
      (tester) async {
        final global = _TextReadingPreferencesRepository(
          TextReadingPreferences.defaults,
        );
        final book = _BookPreferences()
          ..value = bookOnly ? TextReadingPreferences.defaults : null;
        final gate = Completer<void>();
        if (bookOnly) {
          book.saveGate = gate;
        } else {
          global.saveGate = gate;
        }
        final slider = await _openFontSizeSettings(tester, global, book);
        final rect = tester.getRect(slider);
        final initial = tester.widget<Slider>(slider);
        final thumb = Offset(
          rect.left +
              rect.width *
                  (initial.value - initial.min) /
                  (initial.max - initial.min),
          rect.center.dy,
        );
        final gesture = await tester.startGesture(thumb);
        await tester.pump();

        // 持久化不能在首次移动时禁用控件，否则会截断同一次拖动。
        expect(global.writes, isEmpty);
        expect(book.writes, isEmpty);
        await gesture.moveTo(thumb + const Offset(40, 0));
        await tester.pump();
        await gesture.moveTo(Offset(rect.right - 26, rect.center.dy));
        await tester.pump();
        final finalValue = tester.widget<Slider>(slider).value;
        expect(finalValue, greaterThan(18));
        expect(global.writes, isEmpty);
        expect(book.writes, isEmpty);

        await gesture.up();
        await tester.pump();
        final writes = bookOnly ? book.writes : global.writes;
        expect(writes.single.fontSize, finalValue);
        expect(bookOnly ? global.writes : book.writes, isEmpty);
        gate.complete();
        await tester.pumpAndSettle();
        expect(
          bookOnly ? book.value!.fontSize : global.preferences.fontSize,
          finalValue,
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
      variant: TargetPlatformVariant({
        TargetPlatform.android,
        TargetPlatform.iOS,
      }),
    );
  }

  testWidgets(
    'failed font drag commit restores the last saved book value',
    (tester) async {
      final global = _TextReadingPreferencesRepository(
        TextReadingPreferences.defaults,
      );
      final book = _BookPreferences()
        ..value = TextReadingPreferences.defaults
        ..fail = true;
      final slider = await _openFontSizeSettings(tester, global, book);
      final rect = tester.getRect(slider);
      final initial = tester.widget<Slider>(slider);
      final thumb = Offset(
        rect.left +
            rect.width *
                (initial.value - initial.min) /
                (initial.max - initial.min),
        rect.center.dy,
      );
      final gesture = await tester.startGesture(thumb);
      await tester.pump();
      await gesture.moveTo(thumb + const Offset(40, 0));
      await tester.pump();
      await gesture.moveTo(Offset(rect.right - 26, rect.center.dy));
      await tester.pump();
      expect(tester.widget<Slider>(slider).value, greaterThan(18));
      await gesture.up();
      await tester.pumpAndSettle();

      expect(book.writes, hasLength(1));
      expect(book.value!.fontSize, 18);
      expect(tester.widget<Slider>(slider).value, 18);
      expect(global.writes, isEmpty);
      expect(find.textContaining('preferences unavailable'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
    variant: TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );

  testWidgets('iOS font accessibility steps preserve labels and save one unit', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    try {
      final global = _TextReadingPreferencesRepository(
        TextReadingPreferences.defaults,
      );
      final book = _BookPreferences()..value = TextReadingPreferences.defaults;
      await _openFontSizeSettings(tester, global, book);

      SemanticsNode fontControl(String label) {
        final matches = <SemanticsNode>[];
        final candidates = <String>[];
        void visit(SemanticsNode node) {
          final data = node.getSemanticsData();
          if (data.flagsCollection.isSlider || data.label.contains(' pt')) {
            candidates.add(
              '${data.label} / ${data.value} / increase=${data.hasAction(SemanticsAction.increase)}',
            );
          }
          if (data.label == label &&
              data.hasAction(SemanticsAction.increase) &&
              data.hasAction(SemanticsAction.decrease)) {
            matches.add(node);
          }
          node.visitChildren((child) {
            visit(child);
            return true;
          });
        }

        visit(
          tester
              .binding
              .renderViews
              .single
              .owner!
              .semanticsOwner!
              .rootSemanticsNode!,
        );
        expect(matches, hasLength(1), reason: candidates.join('; '));
        expect(
          matches.single.getSemanticsData().flagsCollection.isSlider,
          isTrue,
        );
        return matches.single;
      }

      final owner = tester.binding.renderViews.single.owner!.semanticsOwner!;
      owner.performAction(fontControl('18 pt').id, SemanticsAction.increase);
      await tester.pumpAndSettle();
      expect(book.writes, hasLength(1));
      expect(book.value!.fontSize, closeTo(19, .001));
      owner.performAction(fontControl('19 pt').id, SemanticsAction.decrease);
      await tester.pumpAndSettle();
      expect(book.writes, hasLength(2));
      expect(book.value!.fontSize, closeTo(18, .001));
      expect(fontControl('18 pt').getSemanticsData().value, isNotEmpty);
      expect(global.writes, isEmpty);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    } finally {
      semantics.dispose();
    }
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets(
    'failed text layout saves restore the previous choice and allow retry',
    (tester) async {
      final preferences = _TextReadingPreferencesRepository(
        TextReadingPreferences.defaults,
      )..fail = true;
      await tester.pumpWidget(
        _readerApp(
          _documentWithTableOfContents,
          preferencesRepository: preferences,
        ),
      );
      await tester.pumpAndSettle();
      await _showReaderControls(tester);
      await tester.tap(find.byTooltip('Reading settings').hitTestable());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Double page'));
      await tester.pumpAndSettle();
      expect(preferences.preferences.doublePage, isFalse);
      expect(
        tester
            .widget<SegmentedButton<bool>>(
              find.byKey(const Key('text-reading-page-layout')),
            )
            .selected,
        {false},
      );
      preferences.fail = false;
      await tester.tap(find.text('Double page'));
      await tester.pumpAndSettle();
      expect(preferences.preferences.doublePage, isTrue);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'settings switch between every mode without discarding the text anchor',
    (tester) async {
      await _setWindowSize(tester, const Size(390, 844));
      final repository = _ReadingProgressRepository();
      final preferences = _TextReadingPreferencesRepository(
        TextReadingPreferences.defaults,
      );
      await tester.pumpWidget(
        _readerApp(
          FlowDocument(
            publicationId: _publicationId,
            chapters: [
              FlowChapter(
                index: 0,
                title: 'Long chapter',
                text: List.generate(
                  100,
                  (index) =>
                      'Paragraph $index. Keep the reader at this text anchor.',
                ).join('\n'),
              ),
            ],
          ),
          progressRepository: repository,
          preferencesRepository: preferences,
        ),
      );
      await tester.pumpAndSettle();
      await _showReaderControls(tester);
      await tester.tap(find.byTooltip('Next page'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 500));
      final anchor = repository.saved!.locator as TextOffsetLocator;

      await tester.tap(find.byTooltip('Reading settings').hitTestable());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Vertical scroll').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Close settings'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 500));

      expect(preferences.preferences.mode, TextReadingMode.scroll);
      expect(
        preferences.preferences.fontSize,
        TextReadingPreferences.defaults.fontSize,
      );
      expect(
        preferences.preferences.horizontalPadding,
        TextReadingPreferences.defaults.horizontalPadding,
      );
      expect(find.byType(ReaderPageNavigation), findsNothing);
      expect(find.byTooltip('Next chapter'), findsOneWidget);
      final resumed = repository.saved!.locator as TextOffsetLocator;
      expect(resumed.paragraphIndex, anchor.paragraphIndex);
      expect(resumed.characterOffset, anchor.characterOffset);
      for (final (label, mode) in [
        ('Horizontal scroll', TextReadingMode.horizontal),
        ('Page curl', TextReadingMode.paged),
      ]) {
        await tester.tap(find.byTooltip('Reading settings').hitTestable());
        await tester.pumpAndSettle();
        await tester.tap(find.text(label).last);
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Close settings'));
        await tester.pumpAndSettle();
        await tester.pump(const Duration(milliseconds: 500));
        expect(preferences.preferences.mode, mode);
        final viewport = tester.widget<PageCurlViewport>(
          find.byType(PageCurlViewport),
        );
        expect(viewport.slide, mode == TextReadingMode.horizontal);
        final restored = repository.saved!.locator as TextOffsetLocator;
        expect(restored.paragraphIndex, anchor.paragraphIndex);
        expect(restored.characterOffset, anchor.characterOffset);
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'uses the shared bottom sheet for the compact table of contents',
    (tester) async {
      await _setWindowSize(tester, const Size(390, 844));
      await tester.pumpWidget(_readerApp(_documentWithTableOfContents));
      await tester.pumpAndSettle();
      await _showReaderControls(tester);

      await tapReaderAction(tester, 'Table of contents');
      await tester.pumpAndSettle();

      final surface = find.byKey(
        const Key('text-reader-table-of-contents-surface'),
      );
      expect(find.byType(Dialog), findsNothing);
      expect(find.byType(BottomSheet), findsOneWidget);
      expect(tester.getSize(surface).width, 390);
      expect(tester.getSize(surface).height, closeTo(844 * .8, 1));
    },
  );
}

Future<void> _setWindowSize(WidgetTester tester, Size size) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  await tester.binding.setSurfaceSize(size);
  addTearDown(() async {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    await tester.binding.setSurfaceSize(null);
  });
}

TextField _pageInput(WidgetTester tester) =>
    tester.widget<TextField>(find.byKey(const Key('reader-page-input')));

const _publicationId = 'linked-book';

const _publication = Publication(
  id: _publicationId,
  source: LibrarySource(
    id: 'local-library',
    kind: LibrarySourceKind.local,
    name: 'Local library',
  ),
  title: 'Linked book',
  format: PublicationFormat.epub,
);

const _documentWithTableOfContents = FlowDocument(
  publicationId: _publicationId,
  chapters: [
    FlowChapter(index: 0, title: 'First', text: 'Read'),
    FlowChapter(index: 1, title: 'Second', text: 'Continue'),
  ],
  tableOfContents: [
    FlowTableOfContentsEntry(title: 'First chapter', chapterIndex: 0),
    FlowTableOfContentsEntry(title: 'Second chapter', chapterIndex: 1),
  ],
);

Widget _readerApp(
  FlowDocument document, {
  Publication publication = _publication,
  TextReadingPreferences preferences = TextReadingPreferences.defaults,
  _ReadingProgressRepository? progressRepository,
  _TextReadingPreferencesRepository? preferencesRepository,
  ValueChanged<int>? onLoadChapter,
  ThemeData? theme,
  Key? readerKey,
  FlowReadingSessionFactory? sessionFactory,
  ReadingAnnotationRepository? annotationRepository,
  List<ReadingBookmark>? bookmarks,
  TextReadingOverrideRepository? overrideRepository,
  SpeechController? speechController,
  MediaOverlayController? overlayController,
}) => ProviderScope(
  overrides: [
    if (bookmarks != null)
      readingBookmarksProvider(document.publicationId).overrideWith(
        (ref) async => bookmarks,
      ),
    localDatabaseProvider.overrideWith((ref) {
      final database = LocalDatabase.forTesting(NativeDatabase.memory());
      ref.onDispose(() => unawaited(database.close()));
      return database;
    }),
    if (overlayController != null)
      mediaOverlayControllerProvider.overrideWithValue(overlayController)
    else
      mediaOverlayPlaybackProvider.overrideWith(
        (ref) => Stream.value(const MediaOverlayPlayback()),
      ),
    if (speechController != null)
      speechControllerProvider.overrideWithValue(speechController),
    readingStatisticsRepositoryProvider.overrideWith((ref) {
      final repository = MemoryReadingStatistics();
      ref.onDispose(repository.close);
      return repository;
    }),
    readingStatisticsPreferencesRepositoryProvider.overrideWithValue(
      MemoryReadingStatisticsPreferences(),
    ),
    if (overrideRepository != null)
      textReadingOverrideRepositoryProvider.overrideWithValue(
        overrideRepository,
      ),
    readerFontsProvider.overrideWith(
      (ref) async => const [
        ReaderFont(id: '', name: '', family: null),
        ReaderFont(id: 'serif', name: '', family: 'Times'),
        ReaderFont(id: 'cjk', name: 'CJK', family: 'CJK'),
      ],
    ),
    readingAnnotationRepositoryProvider.overrideWithValue(
      annotationRepository ?? MemoryReadingAnnotations(),
    ),
    publicationRepositoryProvider.overrideWithValue(
      _PublicationRepository(publication),
    ),
    flowReadingSessionFactoryProvider.overrideWithValue(
      sessionFactory ??
          _FlowReadingSessionFactory(document, onLoadChapter: onLoadChapter),
    ),
    readingProgressRepositoryProvider.overrideWithValue(
      progressRepository ?? _ReadingProgressRepository(),
    ),
    textReadingPreferencesRepositoryProvider.overrideWithValue(
      preferencesRepository ?? _TextReadingPreferencesRepository(preferences),
    ),
  ],
  child: MaterialApp(
    theme: theme,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: FlowReaderPage(
      key: readerKey,
      publicationId: _publicationId,
      title: 'Linked book',
    ),
  ),
);

class _PublicationRepository implements PublicationRepository {
  const _PublicationRepository(this.publication);

  final Publication publication;

  @override
  Future<void> delete(PublicationId id) => throw UnimplementedError();

  @override
  Future<Publication?> findById(PublicationId id) async => publication;

  @override
  Future<Publication?> findByAssetLocation(Uri location) =>
      throw UnimplementedError();

  @override
  Future<List<Publication>> listPublications() async => [publication];

  @override
  Future<void> save(Publication publication) => throw UnimplementedError();

  @override
  Stream<List<Publication>> watchPublications() => Stream.value([publication]);
}

class _FlowReadingSessionFactory implements FlowReadingSessionFactory {
  const _FlowReadingSessionFactory(this.document, {this.onLoadChapter});

  final ValueChanged<int>? onLoadChapter;

  final FlowDocument document;

  @override
  Future<FlowReadingSession> open(Publication publication) async =>
      _EvidenceSession(document, onLoadChapter: onLoadChapter);
}

class _FlowReadingSession implements FlowReadingSession {
  const _FlowReadingSession(this.document, {this.onLoadChapter});

  final ValueChanged<int>? onLoadChapter;

  @override
  final FlowDocument document;

  @override
  Future<FlowChapter> loadChapter(int index) async {
    onLoadChapter?.call(index);
    return document.chapters[index];
  }

  @override
  Future<void> close() async {}
}

class _SpreadSession extends _FlowReadingSession
    implements FlowFixedSpreadSource {
  _SpreadSession(super.document);
  @override
  Future<FixedSpreadPartner?> fixedSpreadPartner(int index) async =>
      index < 2 ? (index: 1 - index, onLeft: index == 1) : null;
}

class _EvidenceSession extends _FlowReadingSession
    implements FlowAnnotationEvidenceReadingSession {
  _EvidenceSession(
    super.document, {
    super.onLoadChapter,
    this.scope = 'fixed-text-snapshot',
  });
  final String scope;
  bool closed = false;
  int identityReads = 0;
  late final _identity = AnnotationSourceIdentity(
    scope: scope,
    sha256: sha256
        .convert(
          utf8.encode(
            jsonEncode([
              for (final chapter in document.chapters)
                [chapter.sourceKey, chapter.text],
            ]),
          ),
        )
        .toString(),
  );
  @override
  AnnotationSourceIdentity? get annotationSourceIdentity {
    identityReads++;
    return closed ? null : _identity;
  }

  @override
  Future<void> close() async => closed = true;
}

class _ReadingProgressRepository implements ReadingProgressRepository {
  _ReadingProgressRepository({this.pending, this.failWrites = false});
  final Future<ReadingProgress?>? pending;
  bool failWrites;
  int saveCalls = 0;
  ReadingProgress? saved;
  @override
  Future<ReadingProgress?> load(PublicationId publicationId) async =>
      pending == null ? null : await pending;

  @override
  Future<void> save(ReadingProgress progress) async {
    saveCalls++;
    if (failWrites) throw StateError('Storage unavailable');
    saved = progress;
  }
}

class _TextReadingPreferencesRepository
    implements TextReadingPreferencesRepository {
  _TextReadingPreferencesRepository(this.preferences);

  TextReadingPreferences preferences;
  bool fail = false;
  Completer<void>? saveGate;
  final writes = <TextReadingPreferences>[];

  @override
  Future<TextReadingPreferences> load() async => preferences;

  @override
  Future<void> save(TextReadingPreferences preferences) async {
    writes.add(preferences);
    if (saveGate case final gate?) await gate.future;
    if (fail) throw StateError('Preferences unavailable');
    this.preferences = preferences;
  }
}

Future<void> _showReaderControls(WidgetTester tester) async {
  if (find.byTooltip('Reading settings').hitTestable().evaluate().isEmpty) {
    await tester.tapAt(
      tester.getCenter(find.byKey(const Key('text-reader-stage-gesture'))),
    );
    await tester.pump(kDoubleTapTimeout);
    await tester.pumpAndSettle();
  }
}

Future<Finder> _openFontSizeSettings(
  WidgetTester tester,
  _TextReadingPreferencesRepository global,
  _BookPreferences book,
) async {
  await _setWindowSize(tester, const Size(390, 844));
  await tester.pumpWidget(
    _readerApp(
      _documentWithTableOfContents,
      preferencesRepository: global,
      overrideRepository: book,
    ),
  );
  await tester.pumpAndSettle();
  await _showReaderControls(tester);
  await tester.tap(find.byTooltip('Reading settings').hitTestable());
  await tester.pumpAndSettle();
  final slider = find.byWidgetPredicate(
    (widget) => widget is Slider && widget.min == 14 && widget.max == 28,
  );
  await tester.ensureVisible(slider);
  await tester.pumpAndSettle();
  return slider;
}

class _ReloadingProgressRepository extends _ReadingProgressRepository {
  Future<ReadingProgress?>? refresh;
  @override
  Future<ReadingProgress?> load(PublicationId publicationId) =>
      refresh ??
      Future.value(
        ReadingProgress(
          publicationId: publicationId,
          locator: const TextOffsetLocator(chapterIndex: 0, offset: 0),
          updatedAt: DateTime(2026),
        ),
      );
}

class _ReloadableChapterSession implements FlowReadingSession {
  Completer<FlowChapter>? pending;
  @override
  final document = FlowDocument(
    publicationId: _publicationId,
    chapters: [
      for (var i = 0; i < 5; i++)
        FlowChapter(
          index: i,
          title: 'Chapter $i',
          text: '',
          sourceKey: 'body:$i',
        ),
    ],
  );
  @override
  Future<FlowChapter> loadChapter(int index) async {
    if (index == 0 && pending != null) return pending!.future;
    return FlowChapter(
      index: index,
      title: 'Chapter $index',
      text: 'Body $index',
      sourceKey: 'body:$index',
    );
  }

  @override
  Future<void> close() async {}
}

class _WindowEvidenceSession extends _EvidenceSession
    implements FlowChapterWindowReader {
  _WindowEvidenceSession(super.document) : super(scope: 'original-file');

  int wholeReads = 0;
  late final pieces = partitionFlowChapter(
    FlowChapter(
      index: 0,
      title: 'Map',
      text: '地图\n港口',
      sourceKey: 'epub:map.xhtml#',
      hasMixedImages: true,
      requiresSpatialLayout: document.chapters.first.requiresSpatialLayout,
      blocks: const [
        FlowBlock.text([FlowInline(text: '地图')]),
        FlowBlock.text([FlowInline(text: '港口')]),
      ],
    ),
    targetCharacters: 2,
  );

  @override
  FlowChapterWindowIndex? chapterWindows(int chapter) => pieces.first.index;

  @override
  Future<FlowChapterWindow> loadWindow(int chapter, int window) async =>
      pieces[window];

  @override
  Future<FlowChapter> loadChapter(int index) {
    wholeReads++;
    return super.loadChapter(index);
  }
}

class _UnavailableKf8Session extends _EvidenceSession implements Kf8PreviewSession {
  _UnavailableKf8Session(super.document) : super(scope: 'original-file');

  final requested = <int>[];
  @override
  bool get canPreviewKf8 => true;

  @override
  Future<Kf8Preview> openKf8(int index, bool Function() cancelled) async {
    requested.add(index);
    throw const FormatException('Missing chapter');
  }
}

class _FixedSessionFactory implements FlowReadingSessionFactory {
  const _FixedSessionFactory(this.session);
  final FlowReadingSession session;
  @override
  Future<FlowReadingSession> open(Publication publication) async => session;
}

class _PreparedCompatibilitySession extends _FlowReadingSession
    implements FlowCompatibilityReadingSession {
  _PreparedCompatibilitySession(this.selected, List<FlowChapter> chapters)
    : super(
        FlowDocument(
          publicationId: selected.document.publicationId,
          chapters: chapters,
          tableOfContents: selected.document.tableOfContents,
          pageDirection: selected.document.pageDirection,
        ),
      );
  final FlowReadingSession selected;
  @override
  FlowCompatibilityReason? get compatibilityReason =>
      (selected as FlowCompatibilityReadingSession).compatibilityReason;
  @override
  Future<void> close() => selected.close();
}

class _TrackingLinkSession
    implements FlowReadingSession, FlowLinkReadingSession {
  _TrackingLinkSession(this.session, this.chapters);
  final List<FlowChapter> chapters;
  final FlowReadingSession session;
  Future<FlowLinkContent?>? resolving;
  @override
  FlowDocument get document => session.document;
  @override
  Future<FlowChapter> loadChapter(int index) async => chapters[index];
  @override
  Future<void> close() => session.close();
  @override
  Future<FlowLinkContent?> loadLinkContent(FlowLinkTarget target) =>
      resolving = (session as FlowLinkReadingSession).loadLinkContent(target);
}

class _ControlledLinkSession
    implements FlowReadingSession, FlowLinkReadingSession {
  final pending = <int, Completer<FlowLinkContent?>>{};
  final targets = <FlowLinkTarget>[];
  @override
  final document = const FlowDocument(
    publicationId: _publicationId,
    tableOfContents: [
      FlowTableOfContentsEntry(
        title: 'Middle of first',
        chapterIndex: 0,
        anchor: 'middle',
      ),
    ],
    chapters: [
      FlowChapter(
        index: 0,
        sourceKey: 'first',
        title: 'First',
        text: 'Original',
      ),
      FlowChapter(
        index: 1,
        sourceKey: 'second',
        title: 'Second',
        text: 'Destination',
      ),
    ],
  );
  @override
  Future<FlowChapter> loadChapter(int index) async => document.chapters[index];
  @override
  Future<FlowLinkContent?> loadLinkContent(FlowLinkTarget target) {
    targets.add(target);
    return (pending[target.chapterIndex] = Completer<FlowLinkContent?>())
        .future;
  }

  @override
  Future<void> close() async {}
}

class _BookPreferences implements TextReadingOverrideRepository {
  TextReadingPreferences? value;
  bool fail = false;
  Completer<void>? saveGate;
  final writes = <TextReadingPreferences>[];
  @override
  Future<TextReadingPreferences?> load(String publicationId) async => value;
  @override
  Future<void> save(
    String publicationId,
    TextReadingPreferences preferences,
  ) async {
    writes.add(preferences);
    if (saveGate case final gate?) await gate.future;
    if (fail) throw StateError('preferences unavailable');
    value = preferences;
  }

  @override
  Future<void> clear(String publicationId) async {
    if (fail) throw StateError('preferences unavailable');
    value = null;
  }
}

class _OverlaySessionFactory implements FlowReadingSessionFactory {
  const _OverlaySessionFactory(this.document, this.plan);
  final FlowDocument document;
  final MediaOverlayPlan plan;
  @override
  Future<FlowReadingSession> open(Publication publication) async =>
      _OverlaySession(document, plan);
}

class _OverlaySession extends _EvidenceSession
    implements FlowMediaOverlayReadingSession {
  _OverlaySession(super.document, this.plan) : super(scope: 'original-file');
  final MediaOverlayPlan plan;
  @override
  Future<bool> isMediaOverlayCurrent() async => true;
  @override
  bool get hasMediaOverlay => true;
  @override
  Future<MediaOverlayPlan?> loadMediaOverlay() async => plan;
  @override
  Future<Uri> prepareOverlayAudio(String resource, Uri cacheRoot) async =>
      Uri.file('/tmp/book.m4a');
}
