import 'dart:async';
import 'dart:convert';

import 'package:fbooks/application/reader/epub_original.dart';
import 'package:fbooks/features/reader/presentation/epub_original_images.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _Images implements EpubChapterImages {
  final pending = Completer<OriginalResource?>();
  final requests = <int>[];

  @override
  int get imageCount => 3;

  @override
  Future<OriginalResource?> readImage(int index) async {
    requests.add(index);
    if (index == 0) return pending.future;
    if (index == 1) return null;
    return (
      mimeType: 'image/svg+xml',
      bytes: utf8.encode(
        '<svg xmlns="http://www.w3.org/2000/svg" width="50" height="50"><circle cx="25" cy="25" r="20"/></svg>',
      ),
    );
  }
}

void main() {
  testWidgets('慢图不覆盖后选图片，缺图可翻页，复位和调整窗口不重复读取', (tester) async {
    final images = _Images();
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(320, 568));
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: EpubOriginalImages(source: images, index: 0),
      ),
    );
    await tester.pump();
    await tester.tap(find.byTooltip('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Unavailable'), findsOneWidget);
    await tester.tap(find.byTooltip('Next'));
    await tester.pumpAndSettle();
    images.pending.complete(null);
    await tester.pumpAndSettle();
    expect(find.text('3 / 3'), findsOneWidget);
    expect(find.byType(InteractiveViewer), findsOneWidget);
    await tester.tap(find.byTooltip('Reset zoom'));
    await tester.pumpAndSettle();
    for (final size in [const Size(768, 1024), const Size(1200, 800)]) {
      await tester.binding.setSurfaceSize(size);
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(InteractiveViewer)).width, size.width);
    }
    expect(images.requests, [0, 1, 2]);
    await tester.tap(find.byTooltip('Previous'));
    await tester.pumpAndSettle();
    expect(find.text('Unavailable'), findsOneWidget);
  });
}
