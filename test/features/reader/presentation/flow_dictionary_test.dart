import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/features/reader/presentation/flow_text_selection.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/cupertino.dart'
    show CupertinoTextSelectionToolbarButton;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const channel = MethodChannel('fbooks/dictionary');
  final calls = <MethodCall>[];

  Future<void> select(
    WidgetTester tester,
    String word, {
    bool resolved = true,
    Object? response,
  }) async {
    calls.clear();
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      calls.add(call);
      if (response is PlatformException) throw response;
      return response;
    });
    final index = FlowTextIndex(
      FlowChapter(index: 0, title: 'Private', text: word),
    );
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: FlowTextSelection(
            resolveRange: (start, end, text) => resolved
                ? index.selectionRange([index.sourceText], start, end, text)
                : null,
            selectionText: index.textFor,
            onAnnotate: (_, _) => fail('Lookup must not create an annotation'),
            child: Text(word),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final area = tester.state<SelectionAreaState>(find.byType(SelectionArea));
    area.selectableRegion.selectAll(SelectionChangedCause.toolbar);
    await tester.pump();
    await tester.pumpAndSettle();
    expect(calls, isEmpty);
  }

  final mac = TargetPlatformVariant.only(TargetPlatform.macOS);
  testWidgets('only an explicit lookup sends the selected phrase', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await select(tester, 'ice cream', response: 'A frozen dessert');
    await tester.tap(find.text('Look Up'));
    await tester.pumpAndSettle();
    expect(calls.single.method, 'lookup');
    expect(calls.single.arguments, 'ice cream');
    expect(find.text('A frozen dessert'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('ice cream'), findsOneWidget);
  }, variant: mac);

  for (final width in [390.0, 800.0]) {
    testWidgets('iOS presents one native definition at width=$width', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(Size(width, 840));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await select(tester, '阅读', response: true);
      // 窄屏的系统菜单会把后面的操作放在下一页。
      final pages = <String>{};
      while (find.text('Look Up').evaluate().isEmpty) {
        final labels = tester
            .widgetList<Text>(find.byType(Text))
            .map((t) => t.data)
            .join();
        expect(
          pages.add(labels),
          isTrue,
          reason: 'Menu did not advance: $labels',
        );
        final buttons = find
            .byType(CupertinoTextSelectionToolbarButton)
            .hitTestable();
        final rightmost = buttons
            .evaluate()
            .map((e) => tester.getCenter(find.byWidget(e.widget)))
            .reduce((a, b) => a.dx > b.dx ? a : b);
        await tester.tapAt(rightmost);
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('Look Up'));
      await tester.pumpAndSettle();
      expect(calls.single.arguments, '阅读');
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byType(SnackBar), findsNothing);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  }

  for (final (word, resolved, response, expected) in [
    ('word', false, null, 'This selection cannot be mapped'),
    ('a' * 65, true, null, 'Select a word or phrase'),
    ('unknown', true, null, 'No definition found'),
    (
      'word',
      true,
      PlatformException(code: 'unavailable'),
      'The system dictionary is unavailable',
    ),
  ]) {
    testWidgets('lookup recovers with $expected', (tester) async {
      await select(tester, word, resolved: resolved, response: response);
      await tester.tap(find.text('Look Up'));
      await tester.pumpAndSettle();
      expect(calls, hasLength(resolved && word.length <= 64 ? 1 : 0));
      expect(find.textContaining(expected), findsOneWidget);
    }, variant: mac);
  }

  testWidgets('unsupported platforms keep selection without lookup', (
    tester,
  ) async {
    await select(tester, 'word');
    expect(find.text('Look Up'), findsNothing);
    expect(find.text('Highlight'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));
}
