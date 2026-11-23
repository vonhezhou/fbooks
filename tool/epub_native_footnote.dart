// 仅在隔离宿主中只读定位真实脚注字形；所有打开、关闭和跳转由主机原生触摸完成。
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/persistence/reading_locator_codec.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/flow_link.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/features/reader/presentation/flow_footnote_dialog.dart';
import 'package:fbooks/features/reader/presentation/flow_reader_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_riverpod/flutter_riverpod.dart';

Future<Map<String, Object?>> probeNativeEpubFootnote({
  required Directory root,
  required bool cold,
  required ProviderContainer container,
  required String publicationId,
  required ScrollableState scroll,
  required FlowChapter chapter,
  required List<Element> Function() elements,
}) async {
  void check(bool value, String label) {
    if (!value) throw StateError(label);
  }

  String encode(ReadingLocator locator) =>
      ReadingLocatorCodec.encode(locator).value;
  final expectedFile = File('${root.path}/footnote-expected.json');
  if (!cold) {
    final stored =
        jsonDecode(await expectedFile.readAsString()) as Map<String, dynamic>;
    return {'progressRestored': true, 'target': stored['target']};
  }
  final progress = container.read(readingProgressRepositoryProvider);
  final origin = (await progress.load(publicationId))!.locator;
  final context = scroll.context;
  check(context.mounted, 'Footnote viewport mounted');
  if (!context.mounted) return {};
  final box = context.findRenderObject()! as RenderBox;
  final viewport = box.localToGlobal(Offset.zero) & box.size;
  Iterable<FlowBlock> leaves(List<FlowBlock> blocks) sync* {
    for (final block in blocks) {
      if (block.inlines.isNotEmpty) yield block;
      yield* leaves(block.children);
    }
  }

  ({Offset point, FlowLinkTarget target})? selected;
  for (final element in elements().whereType<RenderObjectElement>()) {
    final paragraph = element.renderObject;
    if (paragraph is! RenderParagraph ||
        !paragraph.hasSize ||
        !(paragraph.localToGlobal(Offset.zero) & paragraph.size).overlaps(
          viewport,
        )) {
      continue;
    }
    final text = FlowTextIndex.normalize(paragraph.text.toPlainText());
    final blocks = leaves(chapter.blocks)
        .where((block) => FlowTextIndex.normalize(block.text) == text)
        .toList();
    if (blocks.length != 1) continue;
    final targets = blocks.single.inlines
        .where(
          (inline) =>
              inline.linkTarget?.isFootnote == true && inline.text == '*',
        )
        .toList();
    if (targets.isEmpty) continue;
    var offset = 0;
    var linkIndex = 0;
    void visit(InlineSpan span) {
      if (span is TextSpan) {
        final value = span.text ?? '';
        if (span.recognizer != null && value == '*') {
          if (linkIndex < targets.length) {
            final bounds = paragraph.getBoxesForSelection(
              TextSelection(baseOffset: offset, extentOffset: offset + 1),
            );
            if (bounds.isNotEmpty) {
              final point = paragraph.localToGlobal(
                bounds.first.toRect().center,
              );
              if (viewport.contains(point)) {
                selected ??= (
                  point: point,
                  target: targets[linkIndex].linkTarget!,
                );
              }
            }
          }
          linkIndex++;
        }
        offset += value.length;
        for (final child in span.children ?? <InlineSpan>[]) {
          visit(child);
        }
      } else if (span is PlaceholderSpan) {
        offset++;
      }
    }

    visit(paragraph.text);
    if (selected != null) break;
  }
  check(selected != null, 'Visible EPUB footnote reference glyph');
  final reference = selected!;
  final session = await container.read(
    flowReadingSessionProvider(publicationId).future,
  );
  check(
    session is FlowLinkReadingSession,
    'Formal session resolves footnote content',
  );
  final content = await (session as FlowLinkReadingSession).loadLinkContent(
    reference.target,
  );
  check(
    content?.footnote != null,
    'Selected reference resolves exact footnote',
  );
  final expected = content!;
  final expectedNote = expected.footnote!;
  final rendererPositions = <String>{};
  var dialogObserved = false;
  final observations = <Map<String, Object?>>[];
  Future<void> request(String phase) async {
    final ack = File('${root.path}/footnote-done-$phase');
    if (ack.existsSync()) ack.deleteSync();
    await File('${root.path}/footnote-request.json').writeAsString(
      jsonEncode({
        'pid': pid,
        'phase': phase,
        'x': reference.point.dx,
        'y': reference.point.dy,
        'viewportX': viewport.center.dx,
        'viewportY': viewport.center.dy,
        'devicePixelRatio': View.of(context).devicePixelRatio,
        'anchor': reference.target.anchor,
      }),
      flush: true,
    );
    final deadline = DateTime.now().add(const Duration(seconds: 30));
    String? previous;
    do {
      var open = false;
      for (final element in elements()) {
        final widget = element.widget;
        if (widget is FlowFootnoteDialog) {
          open = true;
          check(
            widget.footnote.text == expectedNote.text,
            'Actual native reference opens exact footnote text',
          );
          check(
            widget.footnote.links.length == expectedNote.links.length,
            'Footnote links remain complete',
          );
          dialogObserved = true;
        }
        if (widget is FlowChapterRenderer && !widget.previewOnly) {
          rendererPositions.add(encode(widget.initialPosition));
        }
      }
      final state = {
        'pid': pid,
        'phase': phase,
        'dialogOpen': open,
        'rendererAtTarget': rendererPositions.contains(
          encode(expected.locator),
        ),
        'rendererAtOrigin': rendererPositions.contains(encode(origin)),
      };
      final value = jsonEncode(state);
      File('${root.path}/footnote-state.json').writeAsStringSync(value);
      if (value != previous) {
        previous = value;
        observations.add(state);
        File('${root.path}/footnote-observations.json')
            .writeAsStringSync(jsonEncode(observations));
      }
      if (ack.existsSync()) break;
      check(
        DateTime.now().isBefore(deadline),
        'Native footnote deadline: $phase',
      );
      await Future<void>.delayed(const Duration(milliseconds: 25));
    } while (true);
  }

  await request('close');
  check(dialogObserved, 'Native close test opened footnote');
  check(
    encode((await progress.load(publicationId))!.locator) == encode(origin),
    'Closing footnote preserves complete reading locator',
  );
  dialogObserved = false;
  rendererPositions.clear();
  await request('show-in-text');
  check(
    dialogObserved && rendererPositions.contains(encode(expected.locator)),
    'Show in text reaches exact footnote anchor',
  );
  rendererPositions.clear();
  await request('return');
  check(
    rendererPositions.contains(encode(origin)),
    'Native return-to-reference reaches original locator',
  );
  // 防抖写入完成后记录最终实际像素位置，重开仍逐字段比较完整编码。
  await Future<void>.delayed(const Duration(milliseconds: 500));
  final finalProgress = (await progress.load(publicationId))!.locator;
  final before = Map<String, dynamic>.from(jsonDecode(encode(origin)) as Map)
    ..remove('offset');
  final after = Map<String, dynamic>.from(
    jsonDecode(encode(finalProgress)) as Map,
  )..remove('offset');
  check(
    jsonEncode(before) == jsonEncode(after),
    'Return preserves exact canonical reading origin',
  );
  final result = <String, Object?>{
    'target': {
      'chapter': reference.target.chapterIndex,
      'anchor': reference.target.anchor,
    },
    'textSha256': sha256.convert(utf8.encode(expectedNote.text)).toString(),
    'textCharacters': expectedNote.text.length,
    'closePreservesLocator': true,
    'showInText': true,
    'returnToReference': true,
    'origin': jsonDecode(encode(origin)),
    'finalProgress': jsonDecode(encode(finalProgress)),
  };
  await expectedFile.writeAsString(jsonEncode(result));
  return result;
}
