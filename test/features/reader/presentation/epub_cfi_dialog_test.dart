import 'dart:async';

import 'package:fbooks/application/reader/epub_cfi_mapping.dart';
import 'package:fbooks/domain/reading/annotation_anchor_proof.dart';
import 'package:fbooks/domain/reading/epub_cfi_mapping.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/features/reader/presentation/epub_cfi_dialog.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

final _source = AnnotationSourceIdentity(
  scope: 'original-file',
  sha256: List.filled(64, 'a').join(),
);
final _result = EpubCfiMapping(
  source: _source,
  locator: const TextOffsetLocator(chapterIndex: 0, offset: 0),
  cfis: ['cfi'],
  quote: 'Verified passage',
  previewText: 'Verified passage',
);

class _Mapping implements EpubCfiMappingSession {
  Completer<EpubCfiMapping>? pending;
  int calls = 0;
  bool closed = false;
  AnnotationSourceIdentity? confirmedSource;
  String? confirmedQuote;
  @override
  Future<EpubCfiMapping> resolve(
    String cfi, {
    AnnotationSourceIdentity? expectedSource,
    String? expectedQuote,
    bool Function()? isCancelled,
  }) async {
    calls++;
    confirmedSource = expectedSource;
    confirmedQuote = expectedQuote;
    return pending == null ? _result : await pending!.future;
  }

  @override
  Future<EpubCfiMapping> encode(
    ReadingLocator locator, {
    AnnotationSourceIdentity? expectedSource,
    String? expectedQuote,
    bool Function()? isCancelled,
  }) => throw UnimplementedError();
  @override
  Future<void> close() async {
    closed = true;
  }
}

void main() {
  Future<void> open(
    WidgetTester tester,
    _Mapping mapper,
    ValueChanged<ReadingLocator?> selected,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('zh'),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              child: const Text('open'),
              onPressed: () async {
                selected(
                  await showDialog<ReadingLocator>(
                    context: context,
                    builder: (_) => EpubCfiDialog(open: () async => mapper),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'epubcfi(/6/2!/4/1:0)');
    await tester.pump();
    await tester.tap(find.text('验证并预览'));
    await tester.pump();
  }

  for (final size in [
    const Size(390, 844),
    const Size(820, 1180),
    const Size(1440, 900),
  ]) {
    testWidgets('预览不跳转、确认再次核对身份和引文 $size', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final mapper = _Mapping();
      ReadingLocator? selected;
      await open(tester, mapper, (value) => selected = value);
      await tester.pumpAndSettle();
      expect(find.text('Verified passage'), findsOneWidget);
      expect(selected, isNull);
      await tester.tap(find.text('跳转到此处'));
      await tester.pumpAndSettle();
      expect(selected, same(_result.locator));
      expect(mapper.calls, 2);
      expect(mapper.confirmedSource, same(_source));
      expect(mapper.confirmedQuote, 'Verified passage');
      expect(mapper.closed, isTrue);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('输入改变后丢弃晚到预览，取消释放句柄且不跳转', (tester) async {
    final mapper = _Mapping()..pending = Completer<EpubCfiMapping>();
    ReadingLocator? selected;
    await open(tester, mapper, (value) => selected = value);
    await tester.enterText(find.byType(TextField), 'changed');
    mapper.pending!.complete(_result);
    await tester.pumpAndSettle();
    expect(find.text('Verified passage'), findsNothing);
    expect(find.text('跳转到此处'), findsNothing);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(selected, isNull);
    expect(mapper.closed, isTrue);
  });
}
