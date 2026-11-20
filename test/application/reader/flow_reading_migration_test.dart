import 'package:fbooks/application/reader/flow_reading_migration.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/reading_annotation.dart';
import 'package:fbooks/domain/reading/reading_bookmark.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/reading_progress.dart';
import 'package:flutter_test/flutter_test.dart';

FlowDocument document(List<(String, String)> chapters) => FlowDocument(
  publicationId: 'book',
  chapters: [
    for (final (index, entry) in chapters.indexed)
      FlowChapter(
        index: index,
        title: entry.$1,
        sourceKey: entry.$1,
        text: entry.$2,
      ),
  ],
);

void main() {
  final legacy = document([
    ('a', 'First passage 中文😀'),
    ('b', 'Second passage'),
  ]);
  final target = document([
    ('b', 'Second\npassage'),
    ('a', 'First\u00a0passage 中文😀'),
  ]);
  final first = FlowTextIndex(legacy.chapters.first);
  final date = DateTime.utc(2020, 1, 2);
  final locator = TextOffsetLocator(
    chapterIndex: 0,
    offset: 120,
    paragraphIndex: 3,
    characterOffset: 2,
    chapterId: 'a',
    textRange: first.range(0, 5),
  );
  final progress = ReadingProgress(
    publicationId: 'book',
    locator: locator,
    updatedAt: date,
    progression: 0.25,
  );
  ReadingAnnotation annotation({String quote = 'First'}) => ReadingAnnotation(
    id: 'annotation',
    publicationId: 'book',
    locator: locator,
    quote: quote,
    color: AnnotationColor.pink,
    note: 'User note',
    createdAt: date,
    updatedAt: date.add(const Duration(days: 2)),
  );

  test('stable ranges survive chapter reorder while all user metadata and originals stay intact', () {
    final before = annotation();
    final bookmark = ReadingBookmark(
      id: 'bookmark',
      publicationId: 'book',
      name: 'User bookmark',
      locator: locator,
      createdAt: date,
    );
    final mapped = FlowReadingMigrationPlan(
      legacy: legacy,
      target: target,
    ).mapData(progress: progress, bookmarks: [bookmark], annotations: [before]);
    expect(mapped.canApply, isTrue);
    final position = mapped.progress!.locator as TextOffsetLocator;
    expect(position.chapterIndex, 1);
    expect(position.offset, 0);
    expect(position.paragraphIndex, isNull);
    expect(
      FlowTextIndex(target.chapters[1]).textFor(position.textRange!),
      'First',
    );
    expect(mapped.progress!.updatedAt, date);
    expect(mapped.progress!.progression, 0.25);
    expect(mapped.bookmarks.single.name, bookmark.name);
    expect(mapped.bookmarks.single.createdAt, date);
    expect(mapped.annotations.single.quote, before.quote);
    expect(mapped.annotations.single.note, before.note);
    expect(mapped.annotations.single.color, before.color);
    expect(mapped.annotations.single.updatedAt, before.updatedAt);
    expect((before.locator as TextOffsetLocator).chapterIndex, 0);
    expect((progress.locator as TextOffsetLocator).offset, 120);
  });

  test('explicit source aliases retain UTF16 ranges without searching repeated text', () {
    final before = document([
      ('epub:OPS/a.xhtml#start', '中文😀 repeated repeated'),
    ]);
    final after = document([('epub:OPS/a.xhtml#', '中文 😀\nrepeated repeated')]);
    final index = FlowTextIndex(before.chapters.single);
    final start = index.text.lastIndexOf('repeated');
    final input = TextOffsetLocator(
      chapterIndex: 0,
      offset: 0,
      chapterId: index.chapterKey,
      textRange: index.range(start, start + 'repeated'.length),
    );
    final mapped = FlowReadingMigrationPlan(
      legacy: before,
      target: after,
      chapterAliases: {'epub:OPS/a.xhtml#start': 'epub:OPS/a.xhtml#'},
    ).mapLocator(input).replacement!;
    expect(mapped.textRange!.start, start);
    expect(mapped.textRange!.chapterKey, 'epub:OPS/a.xhtml#');
    expect(
      FlowTextIndex(after.chapters.single).textFor(mapped.textRange!),
      'repeated',
    );
    final reopened = FlowReadingMigrationPlan(
      legacy: before,
      target: after,
      chapterAliases: {'epub:OPS/a.xhtml#start': 'epub:OPS/a.xhtml#'},
    ).mapLocator(mapped);
    expect(reopened.issue, isNull);
    expect(
      reopened.replacement!.textRange!.chapterKey,
      mapped.textRange!.chapterKey,
    );
    expect(reopened.replacement!.textRange!.start, start);
  });

  test(
    'one changed chapter prevents partial migration of all saved reading data',
    () {
      final before = annotation();
      final changed = document([
        ('a', 'First passage changed'),
        ('b', 'Second passage'),
      ]);
      final mapped = FlowReadingMigrationPlan(
        legacy: legacy,
        target: changed,
      ).mapData(progress: progress, annotations: [before]);
      expect(mapped.canApply, isFalse);
      expect(
        mapped.issues.any(
          (issue) => issue.kind == FlowMigrationIssueKind.changedCanonicalText,
        ),
        isTrue,
      );
      expect(identical(mapped.progress, progress), isTrue);
      expect(identical(mapped.annotations.single, before), isTrue);
    },
  );

  final invalid = <(String, ReadingLocator, FlowMigrationIssueKind)>[
    (
      'pixel offset',
      const TextOffsetLocator(chapterIndex: 0, offset: 20),
      FlowMigrationIssueKind.unsupportedLocator,
    ),
    (
      'paragraph offset',
      const TextOffsetLocator(
        chapterIndex: 0,
        offset: 0,
        paragraphIndex: 0,
        characterOffset: 2,
      ),
      FlowMigrationIssueKind.unsupportedLocator,
    ),
    (
      'unknown locator',
      const EpubCfiLocator('/6/2'),
      FlowMigrationIssueKind.unsupportedLocator,
    ),
    (
      'conflicting identities',
      TextOffsetLocator(
        chapterIndex: 0,
        offset: 0,
        chapterId: 'b',
        textRange: first.range(0, 5),
      ),
      FlowMigrationIssueKind.conflictingChapterIdentity,
    ),
    (
      'unsupported version',
      TextOffsetLocator(
        chapterIndex: 0,
        offset: 0,
        textRange: TextRange(
          chapterKey: 'a',
          revision: first.revision,
          start: 0,
          end: 5,
          version: 2,
        ),
      ),
      FlowMigrationIssueKind.unsupportedRangeVersion,
    ),
    (
      'old revision',
      TextOffsetLocator(
        chapterIndex: 0,
        offset: 0,
        textRange: TextRange(
          chapterKey: 'a',
          revision: 'old',
          start: 0,
          end: 5,
        ),
      ),
      FlowMigrationIssueKind.invalidRange,
    ),
    (
      'out of bounds',
      TextOffsetLocator(
        chapterIndex: 0,
        offset: 0,
        textRange: TextRange(
          chapterKey: 'a',
          revision: first.revision,
          start: 0,
          end: first.text.length + 1,
        ),
      ),
      FlowMigrationIssueKind.invalidRange,
    ),
  ];
  for (final (name, input, issue) in invalid) {
    test('$name preserves the complete original batch', () {
      final original = ReadingProgress(
        publicationId: 'book',
        locator: input,
        updatedAt: date,
      );
      final before = annotation();
      final result = FlowReadingMigrationPlan(
        legacy: legacy,
        target: target,
      ).mapData(progress: original, annotations: [before]);
      expect(result.canApply, isFalse);
      expect(result.issues.any((failure) => failure.kind == issue), isTrue);
      expect(identical(result.progress, original), isTrue);
      expect(identical(result.annotations.single, before), isTrue);
    });
  }

  test('quote mismatch and a foreign publication preserve notes and progress verbatim', () {
    final before = annotation(quote: 'Wrong quote');
    final result = FlowReadingMigrationPlan(
      legacy: legacy,
      target: target,
    ).mapData(progress: progress, annotations: [before]);
    expect(result.canApply, isFalse);
    expect(result.issues.single.kind, FlowMigrationIssueKind.quoteMismatch);
    expect(identical(result.annotations.single, before), isTrue);
    expect(identical(result.progress, progress), isTrue);
    final foreign = ReadingProgress(
      publicationId: 'other',
      locator: locator,
      updatedAt: date,
    );
    final rejected = FlowReadingMigrationPlan(
      legacy: legacy,
      target: target,
    ).mapData(progress: foreign);
    expect(
      rejected.issues.single.kind,
      FlowMigrationIssueKind.foreignPublication,
    );
    expect(identical(rejected.progress, foreign), isTrue);
  });

  test('many old chapters cannot collapse into one even with identical text and explicit aliases', () {
    final before = document([('old-a', 'Repeated'), ('old-b', 'Repeated')]);
    final after = document([('new', 'Repeated')]);
    final plan = FlowReadingMigrationPlan(
      legacy: before,
      target: after,
      chapterAliases: {'old-a': 'new', 'old-b': 'new'},
    );
    expect(plan.documentsMatch, isFalse);
    expect(
      plan.issues.any(
        (issue) => issue.kind == FlowMigrationIssueKind.duplicateChapterKey,
      ),
      isTrue,
    );
  });

  test('chapter start is the only pixel-only position with a provable stable mapping', () {
    final mapped = FlowReadingMigrationPlan(
      legacy: legacy,
      target: target,
    ).mapLocator(const TextOffsetLocator(chapterIndex: 0, offset: 0));
    expect(mapped.replacement!.chapterIndex, 1);
    expect(mapped.replacement!.textRange!.start, 0);
    expect(mapped.replacement!.textRange!.end, 0);
  });

  test('matching text cannot hide moved or renamed anchor targets', () {
    final plan = FlowReadingMigrationPlan(legacy: legacy, target: target);
    expect(
      plan.compareAnchors(
        legacyAnchors: [
          {'a': 0},
          {'b': 2},
        ],
        targetAnchors: [
          {'b': 2},
          {'a': 0},
        ],
      ),
      isEmpty,
    );
    for (final anchors in [
      <Map<String, int>>[
        {'b': 2},
        {'a': 1},
      ],
      <Map<String, int>>[
        {'b': 2},
        {'renamed': 0},
      ],
    ]) {
      expect(
        plan
            .compareAnchors(
              legacyAnchors: [
                {'a': 0},
                {'b': 2},
              ],
              targetAnchors: anchors,
            )
            .single
            .kind,
        FlowMigrationIssueKind.changedAnchors,
      );
    }
  });

  test('empty duplicate or invalid chapter identities cannot produce an applicable plan', () {
    for (final before in [
      document([]),
      document([('a', 'First'), ('a', 'First')]),
      const FlowDocument(
        publicationId: 'book',
        chapters: [
          FlowChapter(index: 3, title: '', sourceKey: 'a', text: 'First'),
        ],
      ),
    ]) {
      final plan = FlowReadingMigrationPlan(legacy: before, target: target);
      expect(plan.mapData().canApply, isFalse);
    }
  });
}
