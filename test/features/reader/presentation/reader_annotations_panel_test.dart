import 'package:fbooks/app/providers.dart';
import 'package:fbooks/domain/reading/reading_annotation.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/features/reader/presentation/reader_annotations_panel.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/memory_reading_annotations.dart';

ReadingAnnotation _annotation() => ReadingAnnotation(
  id: 'mark',
  publicationId: 'book',
  locator: TextOffsetLocator(
    chapterIndex: 0,
    offset: 0,
    textRange: TextRange(chapterKey: 'body', revision: 'r1', start: 2, end: 6),
  ),
  quote: 'Quoted text',
  color: AnnotationColor.yellow,
  note: 'Original note',
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

void main() {
  for (final width in [390.0, 800.0, 1280.0]) {
    testWidgets('annotation editing, color, jump and deletion at $width', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repository = MemoryReadingAnnotations()..items.add(_annotation());
      ReadingLocator? selected;
      await tester.pumpWidget(
        _app(repository, (locator) => selected = locator),
      );
      await tester.tap(find.byTooltip('Annotations'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Edit'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('annotation-color-blue')));
      await tester.enterText(
        find.byKey(const Key('annotation-note')),
        'Edited\nMultiline',
      );
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(repository.items.single.color, AnnotationColor.blue);
      expect(repository.items.single.note, 'Edited\nMultiline');
      await tester.tap(find.text('Quoted text'));
      await tester.pumpAndSettle();
      expect((selected as TextOffsetLocator).textRange!.start, 2);
      await tester.tap(find.byTooltip('Annotations'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Edit'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(find.text('No annotations yet'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('note save failure preserves changes for retry', (tester) async {
    final repository = MemoryReadingAnnotations()
      ..items.add(_annotation())
      ..failWrite = true;
    await tester.pumpWidget(_app(repository, (_) {}));
    await tester.tap(find.byTooltip('Annotations'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('annotation-note')),
      'Keep changes',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(
      find.text('Could not save the annotation. Please retry.'),
      findsOneWidget,
    );
    expect(repository.items.single.note, 'Original note');
    repository.failWrite = false;
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(repository.items.single.note, 'Keep changes');
    expect(find.byType(AnnotationEditorDialog), findsNothing);
  });
}

Widget _app(
  MemoryReadingAnnotations repository,
  ValueChanged<ReadingLocator> onSelected,
) => ProviderScope(
  overrides: [
    readingAnnotationRepositoryProvider.overrideWithValue(repository),
  ],
  child: MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      body: ReaderAnnotationsButton(
        publicationId: 'book',
        onSelected: onSelected,
      ),
    ),
  ),
);
