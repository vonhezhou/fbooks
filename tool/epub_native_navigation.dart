// 独立 EPUB 验收宿主的原生搜索／书签协议；只读 UI 与仓储，不替代交互回调。
import 'dart:convert';
import 'dart:io';

import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/persistence/reading_locator_codec.dart';
import 'package:fbooks/domain/reading/reading_bookmark.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/features/reader/presentation/flow_reader_page.dart';
import 'package:fbooks/features/reader/presentation/reader_search_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

Future<Map<String, Object?>> probeNativeEpubNavigation({
  required Directory root,
  required bool cold,
  required ProviderContainer container,
  required String publicationId,
  required ScrollableState scroll,
  required FlowTextIndex textIndex,
  required List<Element> Function() elements,
}) async {
  void check(bool value, String label) {
    if (!value) throw StateError(label);
  }

  String encode(ReadingLocator locator) =>
      ReadingLocatorCodec.encode(locator).value;
  final bookmarks = container.read(readingBookmarkRepositoryProvider);
  final progress = container.read(readingProgressRepositoryProvider);
  final expected = File('${root.path}/navigation-expected.json');
  const name = 'Native EPUB bookmark';
  Map<String, Object?> identity(ReadingBookmark bookmark) => {
    'id': bookmark.id,
    'name': bookmark.name,
    'locator': jsonDecode(encode(bookmark.locator)),
    'createdAt': bookmark.createdAt.toIso8601String(),
  };
  final observations = <Map<String, Object?>>[];
  final requestedPositions = <String>{};
  ReadingLocator? firstHit;
  var emptyResultsObserved = false;

  Future<void> request(String phase) async {
    final ack = File('${root.path}/navigation-done-$phase');
    if (ack.existsSync()) ack.deleteSync();
    final context = scroll.context;
    check(context.mounted, 'Native navigation viewport mounted');
    if (!context.mounted) return;
    final box = context.findRenderObject()! as RenderBox;
    final center = box.localToGlobal(box.size.center(Offset.zero));
    await File('${root.path}/navigation-request.json').writeAsString(
      jsonEncode({
        'pid': pid,
        'phase': phase,
        'x': center.dx,
        'y': center.dy,
        'devicePixelRatio': View.of(context).devicePixelRatio,
        'query': phase == 'search-empty' ? 'FbooksNoMatch20261123' : 'lakeman',
        'bookmarkName': name,
      }),
      flush: true,
    );
    String? previous;
    final deadline = DateTime.now().add(const Duration(seconds: 30));
    do {
      final state = <String, Object?>{'pid': pid, 'phase': phase};
      for (final element in elements()) {
        final widget = element.widget;
        if (widget is ReaderSearchPanel) {
          final controller = widget.controller;
          state.addAll({
            'query': controller.query,
            'searching': controller.searching,
            'failed': controller.failed,
            'hits': controller.hits.length,
            'scannedSections': controller.scannedSections,
          });
          if (controller.query == 'FbooksNoMatch20261123' &&
              !controller.searching &&
              !controller.failed &&
              controller.hits.isEmpty) {
            emptyResultsObserved = true;
          }
          if (controller.query == 'lakeman' && controller.hits.isNotEmpty) {
            firstHit = controller.hits.first.locator;
            state['firstHit'] = jsonDecode(encode(firstHit!));
          }
        }
        if (widget.key == const Key('reader-search-hit-0')) {
          final target = element.findRenderObject();
          if (target is RenderBox && target.hasSize) {
            final point = target.localToGlobal(target.size.center(Offset.zero));
            state['firstHitTarget'] = {'x': point.dx, 'y': point.dy};
          }
        }
        if (widget is FlowChapterRenderer && !widget.previewOnly) {
          requestedPositions.add(encode(widget.initialPosition));
        }
      }
      final value = jsonEncode(state);
      if (value != previous) {
        previous = value;
        observations.add(state);
        File('${root.path}/navigation-observations.json')
            .writeAsStringSync(jsonEncode(observations));
      }
      File('${root.path}/navigation-state.json').writeAsStringSync(value);
      if (ack.existsSync()) break;
      check(
        DateTime.now().isBefore(deadline),
        'Native navigation deadline: $phase',
      );
      await Future<void>.delayed(const Duration(milliseconds: 25));
    } while (true);
  }

  Future<ReadingLocator> stableProgress() async {
    String? last;
    DateTime? since;
    final deadline = DateTime.now().add(const Duration(seconds: 30));
    do {
      final current = (await progress.load(publicationId))!.locator;
      final value = encode(current);
      final now = DateTime.now();
      if (value != last || scroll.position.isScrollingNotifier.value) {
        last = value;
        since = now;
      }
      if (since != null &&
          now.difference(since) >= const Duration(milliseconds: 500)) {
        return current;
      }
      check(now.isBefore(deadline), 'Native navigation progress settles');
      await Future<void>.delayed(const Duration(milliseconds: 25));
    } while (true);
  }

  if (cold) {
    await request('search-empty');
    check(
      emptyResultsObserved,
      'Native no-result search completes without error',
    );
    await request('search-hit');
    check(
      firstHit is TextOffsetLocator,
      'Native search observes actual first hit',
    );
    final hit = firstHit! as TextOffsetLocator;
    check(
      hit.textRange != null &&
          textIndex.validate(hit.textRange!) == TextRangeStatus.resolved &&
          textIndex.textFor(hit.textRange!)!.toLowerCase() == 'lakeman',
      'Native search hit maps exact canonical quote',
    );
    check(
      requestedPositions.contains(encode(hit)),
      'Actual search click reaches formal renderer',
    );
    await stableProgress();
    await request('bookmark-cancel');
    check(
      (await bookmarks.list(publicationId)).length == 1,
      'Cancelled native bookmark is not persisted',
    );
    await request('bookmark-save');
    final all = await bookmarks.list(publicationId);
    check(all.length == 2, 'Native UI adds exactly one bookmark');
    final saved = all.singleWhere((item) => item.name == name);
    final original = all.singleWhere((item) => item.id == 'before-restart');
    final savedLocator = saved.locator as TextOffsetLocator;
    check(
      savedLocator.textRange != null &&
          textIndex.validate(savedLocator.textRange!) ==
              TextRangeStatus.resolved &&
          savedLocator.textRange!.start > 0,
      'Native bookmark stores stable nonzero range',
    );
    requestedPositions.clear();
    await request('bookmark-old-jump');
    check(
      requestedPositions.contains(encode(original.locator)),
      'Native original bookmark click reaches renderer',
    );
    requestedPositions.clear();
    await request('bookmark-new-jump');
    check(
      requestedPositions.contains(encode(saved.locator)),
      'Native saved bookmark click reaches renderer',
    );
    final finalProgress = await stableProgress();
    final result = <String, Object?>{
      'searchNoResults': true,
      'searchFirstHit': jsonDecode(encode(hit)),
      'bookmarkCancellation': true,
      'bookmark': identity(saved),
      'bookmarkOldAndNewJump': true,
      'finalProgress': jsonDecode(encode(finalProgress)),
    };
    await expected.writeAsString(jsonEncode(result));
    return result;
  }
  final stored =
      jsonDecode(await expected.readAsString()) as Map<String, dynamic>;
  final all = await bookmarks.list(publicationId);
  check(all.length == 2, 'Both bookmarks survive new process');
  check(
    jsonEncode(identity(all.singleWhere((item) => item.name == name))) ==
        jsonEncode(stored['bookmark']),
    'Native bookmark restores every persisted field',
  );
  return {'bookmarkRestored': true, 'bookmark': stored['bookmark']};
}
