import 'dart:math' as math;

import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/domain/reading/flow_chapter_window.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/features/reader/presentation/flow_content_viewport.dart';
import 'package:fbooks/features/reader/presentation/flow_reader_page.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'epub_open_performance_metrics.dart';
import 'epub_paint_visibility.dart';
import 'epub_raster_image_readiness.dart';

List<Element> _elements(Element root) {
  final result = <Element>[];
  void visit(Element element) {
    result.add(element);
    element.visitChildElements(visit);
  }

  visit(root);
  return result;
}

/// 从实际索引、可见字形和全局命中树证明一次正文就绪，禁止搜索引文猜位置。
EpubReadableFrame? observeEpubReadableFrame({
  required Element root,
  required String publicationId,
  required TextRange expectedSource,
  required int frameNumber,
  required int observedMonotonicUs,
  bool requireRasterImages = false,
  void Function(Map<String, Object?>)? onReadableSettings,
  void Function(String reason)? onUnavailable,
  void Function(Map<String, Object?>)? onDiagnostic,
}) {
  final diagnostic = <String, Object?>{};
  EpubReadableFrame? unavailable(String reason) {
    onDiagnostic?.call(diagnostic);
    onUnavailable?.call(reason);
    return null;
  }

  final renderers = <Element>[];
  for (final element in _elements(root)) {
    final widget = element.widget;
    if (widget is! FlowChapterRenderer || widget.previewOnly) continue;
    String? owner;
    element.visitAncestorElements((parent) {
      if (parent.widget case FlowBookSelectionView(:final session)) {
        owner = session.document.publicationId;
        return false;
      }
      if (parent.widget case FlowReaderPage(publicationId: final id)) {
        owner = id;
        return false;
      }
      return true;
    });
    if (owner == publicationId) renderers.add(element);
  }
  if (renderers.length != 1) {
    return unavailable('renderer-count:${renderers.length}');
  }
  final element = renderers.single;
  final renderer = element.widget as FlowChapterRenderer;
  final parts = renderer.contentParts ?? [renderer.chapter];
  // 开书阶段尚未建立跨章选区；不能把已扩展的临时正文带当作新开书证明。
  if (parts.length != 1) return unavailable('content-parts:${parts.length}');
  final content = parts.single;
  final sourceKey = content.sourceKey ?? 'chapter:${content.index}';
  final index = renderer.windowTextIndex ?? FlowTextIndex(content);
  FlowTextIndex sourceIndex;
  if (index.chapterKey == sourceKey) {
    sourceIndex = index;
  } else {
    FlowChapterWindowIndex? directory;
    element.visitAncestorElements((parent) {
      if (parent.widget case FlowBookSelectionView(:final session)) {
        if (session is FlowChapterWindowReader) {
          directory = (session as FlowChapterWindowReader).chapterWindows(
            content.index,
          );
        }
        return false;
      }
      return true;
    });
    final windows = directory;
    if (windows == null) {
      sourceIndex = FlowTextIndex(content);
    } else {
      if (windows.chapterKey != sourceKey) {
        return unavailable('source-window-key');
      }
      sourceIndex = FlowTextIndex.window(
        content: content,
        chapterKey: sourceKey,
        revision: windows.revision,
        start: index.start,
        chapterLength: windows.characterCount,
      );
    }
  }
  final target = math.min(expectedSource.start, sourceIndex.chapterLength - 1);
  if (sourceIndex.validate(expectedSource) != TextRangeStatus.resolved ||
      target < index.start ||
      target >= index.end ||
      renderer.snapshotController?.currentPageIndex == null) {
    return unavailable('source-range-or-page-unresolved');
  }
  final descendants = _elements(element);
  final imageReadiness = requireRasterImages
      ? observeEpubRasterImages(element)
      : null;
  if (imageReadiness != null) {
    diagnostic['rasterImageReadiness'] = imageReadiness;
    if (imageReadiness['rasterImages'] == 0 ||
        imageReadiness['pendingRasterImages'] != 0) {
      return unavailable('raster-images-not-decoded');
    }
  }

  if (descendants.any(
    (child) => child.widget.key == const Key('flow-position-unavailable'),
  )) {
    return unavailable('position-unavailable-banner');
  }
  final viewports = descendants
      .where((child) => child.widget is FlowContentViewport)
      .toList();
  if (viewports.length != 1) {
    return unavailable('viewport-count:${viewports.length}');
  }
  final viewport = viewports.single.findRenderObject();
  if (viewport is! RenderBox || !viewport.hasSize) {
    return unavailable('viewport-not-laid-out');
  }
  final bounds = viewport.localToGlobal(Offset.zero) & viewport.size;
  List<double> rectValues(Rect rect) => [
    rect.left,
    rect.top,
    rect.right,
    rect.bottom,
  ];
  diagnostic.addAll({
    'expectedStart': expectedSource.start,
    'target': target,
    'windowStart': index.start,
    'windowEnd': index.end,
    'viewport': rectValues(bounds),
  });
  final contentRoot = viewport;
  final candidates = <RenderRepaintBoundary>[];
  void boundaries(RenderObject object) {
    if (object is RenderRepaintBoundary && object.hasSize) {
      candidates.add(object);
    }
    object.visitChildren(boundaries);
  }

  boundaries(contentRoot);
  for (final boundary in candidates) {
    final paragraphs = <RenderParagraph>[];
    void collect(RenderObject object) {
      if (object is RenderParagraph &&
          object.hasSize &&
          object.registrar != null &&
          FlowTextIndex.normalize(object.text.toPlainText()).isNotEmpty) {
        paragraphs.add(object);
      }
      object.visitChildren(collect);
    }

    collect(boundary);
    if (paragraphs.isEmpty) continue;
    final offsets = index.mapParagraphs([
      for (final paragraph in paragraphs) paragraph.text.toPlainText(),
    ]);
    diagnostic['paragraphCount'] = paragraphs.length;
    diagnostic['mappedParagraphCount'] = offsets.whereType<int>().length;
    for (var i = 0; i < paragraphs.length; i++) {
      final from = offsets[i];
      if (from == null) continue;
      final paragraph = paragraphs[i];
      final text = paragraph.text.toPlainText();
      if (target < from ||
          target >= from + FlowTextIndex.normalize(text).length) {
        continue;
      }
      final raw = FlowTextIndex.paragraphOffset(text, target - from);
      diagnostic.addAll({
        'targetParagraph': i,
        'paragraphSourceStart': from,
        'rawOffset': raw,
        'rawLength': text.length,
        'targetIsWhitespace':
            raw < text.length && text.substring(raw, raw + 1).trim().isEmpty,
        'paragraphBounds': rectValues(
          paragraph.localToGlobal(Offset.zero) & paragraph.size,
        ),
        'targetBoxes': <Map<String, Object?>>[],
      });
      final cluster = CharacterRange.at(text, raw, raw + 1);
      for (final box in paragraph.getBoxesForSelection(
        TextSelection(
          baseOffset: cluster.stringBeforeLength,
          extentOffset: cluster.stringBeforeLength + cluster.current.length,
        ),
      )) {
        final fullGlyph = MatrixUtils.transformRect(
          paragraph.getTransformTo(null),
          box.toRect(),
        );
        final glyph = visibleEpubPaintBounds(paragraph, fullGlyph, viewport);
        final boxDiagnostic = <String, Object?>{
          'bounds': rectValues(fullGlyph),
          'visible': !glyph.isEmpty,
        };
        (diagnostic['targetBoxes'] as List).add(boxDiagnostic);
        if (glyph.isEmpty) continue;
        final hits = HitTestResult();
        RendererBinding.instance.hitTestInView(
          hits,
          glyph.center,
          View.of(element).viewId,
        );
        final hit = hits.path.any(
          (entry) => identical(entry.target, paragraph),
        );
        boxDiagnostic['hit'] = hit;
        if (!hit) {
          continue;
        }
        final registered = descendants
            .map((child) => child.widget)
            .whereType<SelectionContainer>()
            .where((container) => container.child is Listener)
            .any((container) => container.delegate?.value.hasContent == true);
        final preferences = renderer.preferences;
        onReadableSettings?.call({
          'rasterImageReadiness': ?imageReadiness,
          'mode': preferences.mode.name,
          'doublePage': preferences.doublePage,
          'direction': preferences.direction.name,
          'fontSize': preferences.fontSize,
          'fontId': preferences.fontId,
          'fallbackFontId': preferences.fallbackFontId,
          'lineHeight': preferences.lineHeight,
          'horizontalPadding': preferences.horizontalPadding,
          'topPadding': preferences.topPadding,
          'bottomPadding': preferences.bottomPadding,
          'paragraphSpacing': preferences.paragraphSpacing,
          'firstLineIndent': preferences.firstLineIndent,
          'letterSpacing': preferences.letterSpacing,
          'alignment': preferences.alignment.name,
          'appearance': preferences.appearance.name,
          'renderer': renderer.renderer.name,
          'viewportWidth': viewport.size.width,
          'viewportHeight': viewport.size.height,
          'devicePixelRatio': View.of(element).devicePixelRatio,
          'refreshRateHz': View.of(element).display.refreshRate,
          'textScaleAtOne': MediaQuery.textScalerOf(element).scale(1),
          'sourceChapterLength': sourceIndex.chapterLength,
          'windowStart': sourceIndex.start,
          'windowEnd': sourceIndex.end,
        });
        return (
          frameNumber: frameNumber,
          observedMonotonicUs: observedMonotonicUs,
          publicationId: publicationId,
          sourceChapterLength: sourceIndex.chapterLength,
          visibleSourceRange: TextRange(
            chapterKey: sourceIndex.chapterKey,
            revision: sourceIndex.revision,
            start: target,
            end: target + 1,
          ),
          positionResolved: true,
          sourceGlyphHit: true,
          selectionRegistered: registered,
          navigationReady: true,
        );
      }
    }
  }
  return unavailable('source-glyph-not-visible-or-hit');
}
