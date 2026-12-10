import 'package:fbooks/application/reader/annotation_resolver.dart';
import 'package:fbooks/data/persistence/annotation_anchor_proof_codec.dart';
import 'package:fbooks/domain/reading/annotation_anchor_proof.dart';
import 'package:fbooks/application/reader/reading_annotation_export.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_repository.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/domain/reading/reading_annotation.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/features/reader/presentation/reader_annotations_panel.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/memory_reading_annotations.dart';

ReadingAnnotation _annotation({bool legacy = false}) => ReadingAnnotation(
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
  anchorProof: legacy
      ? null
      : const JsonAnnotationAnchorProofCodec().encode(
          AnnotationAnchorProof(
            publicationId: 'book',
            source: _inputIdentity,
            parts: [
              AnnotationAnchorPart(
                locator: TextOffsetLocator(
                  chapterIndex: 0,
                  offset: 0,
                  textRange: TextRange(
                    chapterKey: 'body',
                    revision: 'r1',
                    start: 2,
                    end: 6,
                  ),
                ),
                quote: 'Quoted text',
              ),
            ],
          ),
        ),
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

  for (final width in [390.0, 800.0, 1280.0]) {
    for (final legacy in [true, false]) {
      testWidgets(
        'unsafe annotation stays editable and exportable without jumping width=$width legacy=$legacy',
        (tester) async {
          tester.view.physicalSize = Size(width, 900);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final original = _annotation(legacy: legacy);
          final repository = MemoryReadingAnnotations()..items.add(original);
          final writer = _Writer();
          ReadingLocator? selected;
          await tester.pumpWidget(
            _app(
              repository,
              (value) => selected = value,
              writer: writer,
              input: _Input(changed: !legacy),
            ),
          );
          await tester.tap(find.byTooltip('Annotations'));
          await tester.pumpAndSettle();
          expect(
            find.text(legacy ? 'Pending confirmation' : 'Unable to locate'),
            findsOneWidget,
          );
          await tester.tap(find.text('Quoted text'));
          await tester.pumpAndSettle();
          expect(selected, isNull);
          expect(find.byType(AnnotationEditorDialog), findsOneWidget);
          await tester.enterText(
            find.byKey(const Key('annotation-note')),
            'Retained note',
          );
          await tester.tap(find.text('Save'));
          await tester.pumpAndSettle();
          expect(repository.items.single.anchorProof, original.anchorProof);
          expect(repository.items.single.quote, original.quote);
          await tester.tap(find.byTooltip('Export filtered annotations'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('JSON'));
          await tester.pumpAndSettle();
          expect(writer.items!.single.note, 'Retained note');
          expect(
            writer.resolutions[original.id]!.state,
            legacy
                ? AnnotationResolutionState.pendingConfirmation
                : AnnotationResolutionState.unlocatable,
          );
          expect(selected, isNull);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
  testWidgets(
    'filters and export use the same current subset including empty results',
    (tester) async {
      final repository = MemoryReadingAnnotations()..items.add(_annotation());
      repository.items.add(
        ReadingAnnotation(
          id: 'other',
          publicationId: 'book',
          locator: _annotation().locator,
          quote: 'Other passage',
          color: AnnotationColor.blue,
          note: '',
          createdAt: DateTime(2026),
          updatedAt: DateTime(2026),
        ),
      );
      final writer = _Writer();
      await tester.pumpWidget(_app(repository, (_) {}, writer: writer));
      await tester.tap(find.byTooltip('Annotations'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('annotation-color-filter')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Blue').last);
      await tester.pumpAndSettle();
      expect(find.text('Other passage'), findsOneWidget);
      expect(find.text('Quoted text'), findsNothing);
      await tester.tap(find.byKey(const Key('annotation-notes-filter')));
      await tester.pumpAndSettle();
      expect(find.text('No annotations match these filters'), findsOneWidget);
      await tester.tap(find.byTooltip('Export filtered annotations'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('JSON'));
      await tester.pumpAndSettle();
      expect(writer.items, isEmpty);
      expect(find.text('Annotations exported'), findsOneWidget);
      await tester.tap(find.byKey(const Key('annotation-notes-filter')));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Export filtered annotations'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Markdown'));
      await tester.pumpAndSettle();
      expect(writer.items!.single.id, 'other');
      expect(writer.format, AnnotationExportFormat.markdown);
      expect(repository.items, hasLength(2));
    },
  );

  testWidgets('cancelled export is silent and failed export can retry', (
    tester,
  ) async {
    final repository = MemoryReadingAnnotations()..items.add(_annotation());
    final writer = _Writer()..result = false;
    await tester.pumpWidget(_app(repository, (_) {}, writer: writer));
    await tester.tap(find.byTooltip('Annotations'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Export filtered annotations'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('JSON'));
    await tester.pumpAndSettle();
    expect(find.text('Annotations exported'), findsNothing);
    expect(
      find.text('Could not export annotations. Please retry.'),
      findsNothing,
    );
    writer.fail = true;
    await tester.tap(find.byTooltip('Export filtered annotations'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Markdown'));
    await tester.pumpAndSettle();
    expect(
      find.text('Could not export annotations. Please retry.'),
      findsOneWidget,
    );
    writer.fail = false;
    writer.result = true;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(writer.calls, 3);
    expect(find.text('Annotations exported'), findsOneWidget);
    expect(repository.items, hasLength(1));
  });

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
  ValueChanged<ReadingLocator> onSelected, {
  AnnotationExportWriter? writer,
  _Input? input,
}) => ProviderScope(
  overrides: [
    publicationRepositoryProvider.overrideWithValue(_Publications()),
    if (writer != null)
      annotationExportWriterProvider.overrideWithValue(writer),
    readingAnnotationRepositoryProvider.overrideWithValue(repository),
  ],
  child: MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      body: ReaderAnnotationsButton(
        publicationId: 'book',
        onSelected: onSelected,
        resolver: AnnotationResolver(
          reader: input ?? _Input(),
          codec: const JsonAnnotationAnchorProofCodec(),
        ),
      ),
    ),
  ),
);

class _Publications extends Fake implements PublicationRepository {
  @override
  Future<Publication?> findById(String id) async => Publication(
    id: id,
    source: const LibrarySource(
      id: 'local',
      kind: LibrarySourceKind.local,
      name: 'Local',
    ),
    title: 'Book',
    format: PublicationFormat.text,
  );
}

class _Writer implements AnnotationExportWriter {
  List<ReadingAnnotation>? items;
  AnnotationExportFormat? format;
  int calls = 0;
  bool result = true;
  bool fail = false;
  Map<String, AnnotationResolution> resolutions = const {};
  @override
  Future<bool> save(
    Publication publication,
    List<ReadingAnnotation> annotations,
    AnnotationExportFormat format, {
    Map<String, AnnotationResolution> resolutions = const {},
  }) async {
    calls++;
    this.resolutions = resolutions;
    if (fail) throw StateError('write');
    items = annotations;
    this.format = format;
    return result;
  }
}

final _inputIdentity = AnnotationSourceIdentity(
  scope: 'original-file',
  sha256: List.filled(64, 'a').join(),
);

class _Input implements AnnotationEvidenceReader {
  _Input({this.changed = false});
  final bool changed;
  @override
  String get publicationId => 'book';
  @override
  Future<AnnotationSourceIdentity?> sourceIdentity() async => changed
      ? AnnotationSourceIdentity(
          scope: 'original-file',
          sha256: List.filled(64, 'b').join(),
        )
      : _inputIdentity;
  @override
  Future<String?> readQuote(ReadingLocator locator) async => 'Quoted text';
}
