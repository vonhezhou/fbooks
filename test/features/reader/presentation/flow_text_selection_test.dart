import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:fbooks/features/reader/presentation/reader_chrome.dart';
import 'package:flutter/rendering.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/features/reader/presentation/flow_text_selection.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('modifier clicks consume reading taps even on empty text space', (
    tester,
  ) async {
    var turns = 0;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: ReaderTapRegion(
            onTap: () {},
            onNext: () => turns++,
            child: FlowTextSelection(
              resolveRange: (_, _, _) => null,
              onAnnotate: (_, _) {},
              child: const SizedBox.expand(child: Text('Selectable text')),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    final pointer = await tester.startGesture(
      const Offset(720, 200),
      kind: PointerDeviceKind.mouse,
    );
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await pointer.up();
    await tester.pump(kDoubleTapTimeout);
    await tester.pumpAndSettle();
    expect(turns, 0);
    await tester.tapAt(const Offset(720, 200), kind: PointerDeviceKind.mouse);
    await tester.pump(kDoubleTapTimeout);
    await tester.pumpAndSettle();
    expect(turns, 1);
    final listener = tester.widget<SelectionListener>(
      find.byType(SelectionListener),
    );
    final range = listener.selectionNotifier.selection.range;
    expect(range?.startOffset, range?.endOffset);
  });

  testWidgets(
    'real selection after leading inline indents maps the second repeated word',
    (tester) async {
      final index = FlowTextIndex(
        const FlowChapter(index: 0, title: '', text: 'Same. Same.'),
      );
      const rendered = ['\ufffcSame. ', '\ufffcSame.'];
      TextRange? selected;
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: FlowTextSelection(
              resolveRange: (start, end, text) =>
                  index.selectionRange(rendered, start, end, text),
              onAnnotate: (range, _) => selected = range,
              child: Column(
                children: [
                  for (final value in ['Same. ', 'Same.'])
                    Text.rich(
                      TextSpan(
                        children: [
                          const WidgetSpan(
                            child: SelectionContainer.disabled(
                              child: SizedBox(width: 36, height: 0),
                            ),
                          ),
                          TextSpan(text: value),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final paragraph = tester.renderObject<RenderParagraph>(
        find.byType(RichText).last,
      );
      final box = paragraph
          .getBoxesForSelection(
            const TextSelection(baseOffset: 1, extentOffset: 5),
          )
          .single;
      await tester.tapAt(
        paragraph.localToGlobal(box.toRect().center),
        kind: PointerDeviceKind.mouse,
        buttons: kSecondaryMouseButton,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Highlight'));
      await tester.pumpAndSettle();
      expect(selected!.start, 5);
      expect(index.textFor(selected!), 'Same');
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets('selection menu keeps copy and creates a stable highlight', (
    tester,
  ) async {
    const text = 'Same text. Same text.';
    final index = FlowTextIndex(
      const FlowChapter(index: 0, title: '', text: text),
    );
    TextRange? selected;
    bool? note;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: FlowTextSelection(
            resolveRange: (start, end, text) =>
                index.selectionRange([index.sourceText], start, end, text),
            onAnnotate: (range, withNote) {
              selected = range;
              note = withNote;
            },
            child: const Text(text),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final area = tester.state<SelectionAreaState>(find.byType(SelectionArea));
    area.selectableRegion.selectAll(SelectionChangedCause.toolbar);
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.text('Copy'), findsOneWidget);
    await tester.tap(find.text('Highlight'));
    await tester.pumpAndSettle();
    expect(index.textFor(selected!), text);
    expect(note, isFalse);
  });

  testWidgets('mouse selection maps the second occurrence of repeated text', (
    tester,
  ) async {
    const text = 'Same text. Same text.';
    final index = FlowTextIndex(
      const FlowChapter(index: 0, title: '', text: text),
    );
    TextRange? selected;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: FlowTextSelection(
            resolveRange: (start, end, value) =>
                index.selectionRange([text], start, end, value),
            onAnnotate: (range, _) => selected = range,
            child: const Text(text),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final paragraph = tester.renderObject<RenderParagraph>(
      find.byType(RichText).first,
    );
    final box = paragraph
        .getBoxesForSelection(
          const TextSelection(baseOffset: 11, extentOffset: 15),
        )
        .single;
    await tester.tapAt(
      paragraph.localToGlobal(box.toRect().center),
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryMouseButton,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Highlight'));
    await tester.pumpAndSettle();
    expect(selected!.start, 9);
    expect(index.textFor(selected!), 'Same');
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets(
    'unmapped selection reports a failure and creates no annotation',
    (tester) async {
      var created = false;
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: FlowTextSelection(
              resolveRange: (_, _, _) => null,
              onAnnotate: (_, _) => created = true,
              child: const Text('Unmapped'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final area = tester.state<SelectionAreaState>(find.byType(SelectionArea));
      area.selectableRegion.selectAll(SelectionChangedCause.toolbar);
      await tester.pump();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add note'));
      await tester.pumpAndSettle();
      expect(created, isFalse);
      expect(
        find.text('This selection cannot be mapped to a stable text range.'),
        findsOneWidget,
      );
    },
  );
}
