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

  test('one multi-chapter annotation proves every range and preserves one identity', () {
    final after = document([
      ('new-a', 'First passage 中文😀'),
      ('new-b', 'Second passage'),
    ]);
    final index = FlowTextIndex(legacy.chapters.first);
    ReadingAnnotation multi({
      String revision = '',
      String quote = '😀\nSecond',
    }) => ReadingAnnotation(
      id: 'multi',
      publicationId: 'book',
      quote: quote,
      note: 'One note',
      color: AnnotationColor.green,
      createdAt: date,
      updatedAt: date,
      locator: TextMultiChapterLocator([
        TextOffsetLocator(
          chapterIndex: 0,
          offset: 0,
          chapterId: 'a',
          textRange: index.range(index.end - 2, index.end),
        ),
        TextOffsetLocator(
          chapterIndex: 1,
          offset: 0,
          chapterId: 'b',
          textRange: TextRange(
            chapterKey: 'b',
            revision: revision.isEmpty
                ? FlowTextIndex(legacy.chapters[1]).revision
                : revision,
            start: 0,
            end: 6,
          ),
        ),
      ]),
    );
    final original = multi();
    final plan = FlowReadingMigrationPlan(
      legacy: legacy,
      target: after,
      chapterAliases: {'a': 'new-a', 'b': 'new-b'},
    );
    final migrated = plan.mapData(annotations: [original]);
    expect(migrated.canApply, isTrue);
    final saved = migrated.annotations.single;
    expect(saved.id, original.id);
    expect(saved.quote, original.quote);
    expect(saved.note, original.note);
    expect(saved.color, original.color);
    expect(
      (saved.locator as TextMultiChapterLocator).ranges.map(
        (r) => r.textRange!.chapterKey,
      ),
      ['new-a', 'new-b'],
    );
    for (final invalid in [
      multi(revision: 'stale-second-chapter'),
      multi(quote: '😀\nSeconX'),
    ]) {
      final rejected = plan.mapData(annotations: [original, invalid]);
      expect(rejected.canApply, isFalse);
      expect(rejected.annotations.first, same(original));
      expect(rejected.annotations.last, same(invalid));
    }
    final reordered = FlowReadingMigrationPlan(
      legacy: legacy,
      target: target,
    ).mapData(annotations: [original]);
    expect(reordered.canApply, isFalse);
    expect(reordered.annotations.single, same(original));
  });

  test('chapter proof preserves nonzero index, aliases, annotations and anchor coordinates', () {
    const before = FlowChapter(
      index: 7,
      title: '',
      text: 'Chapter seven 中文😀',
      sourceKey: 'old:7',
    );
    const after = FlowChapter(
      index: 7,
      title: '',
      text: 'Chapter\nseven 中文😀',
      sourceKey: 'new:7',
    );
    final source = FlowTextIndex(before);
    final position = TextOffsetLocator(
      chapterIndex: 7,
      offset: 0,
      chapterId: 'old:7',
      textRange: source.range(0, 7),
    );
    final plan = FlowReadingMigrationPlan.chapter(
      publicationId: 'book',
      legacyChapter: before,
      targetChapter: after,
      chapterAliases: const {'old:7': 'new:7'},
    );
    expect(plan.documentsMatch, isTrue);
    final mapped = plan.mapData(
      progress: ReadingProgress(
        publicationId: 'book',
        locator: position,
        updatedAt: date,
      ),
      annotations: [
        ReadingAnnotation(
          id: 'seven',
          note: 'Kept',
          updatedAt: date,
          publicationId: 'book',
          locator: position,
          quote: 'Chapter',
          color: AnnotationColor.pink,
          createdAt: date,
        ),
      ],
    );
    expect(mapped.canApply, isTrue);
    expect((mapped.progress!.locator as TextOffsetLocator).chapterIndex, 7);
    expect(
      (mapped.annotations.single.locator as TextOffsetLocator).chapterId,
      'new:7',
    );
    expect(
      plan.compareAnchors(
        legacyAnchors: [
          {'at': 3},
        ],
        targetAnchors: [
          {'at': 3},
        ],
      ),
      isEmpty,
    );
    expect(
      plan
          .compareAnchors(
            legacyAnchors: [
              {'at': 3},
            ],
            targetAnchors: [
              {'at': 4},
            ],
          )
          .single
          .kind,
      FlowMigrationIssueKind.changedAnchors,
    );
    expect(position.chapterId, 'old:7');
  });

  test('chapter proof rejects reindexing, changed full text, invalid ranges and foreign records', () {
    const before = FlowChapter(
      index: 3,
      title: '',
      text: 'Original body',
      sourceKey: 'chapter:3',
    );
    final valid = FlowReadingMigrationPlan.chapter(
      publicationId: 'book',
      legacyChapter: before,
      targetChapter: before,
    );
    for (final after in [
      const FlowChapter(
        index: 0,
        title: '',
        text: 'Original body',
        sourceKey: 'chapter:3',
      ),
      const FlowChapter(
        index: 3,
        title: '',
        text: 'Changed body',
        sourceKey: 'chapter:3',
      ),
    ]) {
      expect(
        FlowReadingMigrationPlan.chapter(
          publicationId: 'book',
          legacyChapter: before,
          targetChapter: after,
        ).documentsMatch,
        isFalse,
      );
    }
    const negative = FlowChapter(
      index: -1,
      title: '',
      text: 'Body',
      sourceKey: 'negative',
    );
    expect(
      FlowReadingMigrationPlan.chapter(
        publicationId: 'book',
        legacyChapter: negative,
        targetChapter: negative,
      ).documentsMatch,
      isFalse,
    );
    expect(
      valid
          .mapLocator(const TextOffsetLocator(chapterIndex: 3, offset: 10))
          .issue!
          .kind,
      FlowMigrationIssueKind.unsupportedLocator,
    );
    final range = FlowTextIndex(before).range(0, 8);
    final position = TextOffsetLocator(
      chapterIndex: 3,
      offset: 0,
      chapterId: 'chapter:3',
      textRange: range,
    );
    expect(
      valid
          .mapData(
            annotations: [
              ReadingAnnotation(
                id: 'wrong',
                note: 'Kept',
                updatedAt: date,
                publicationId: 'book',
                locator: position,
                quote: 'Incorrect',
                color: AnnotationColor.pink,
                createdAt: date,
              ),
            ],
          )
          .issues
          .single
          .kind,
      FlowMigrationIssueKind.quoteMismatch,
    );
    expect(
      valid
          .mapData(
            progress: ReadingProgress(
              publicationId: 'foreign',
              locator: position,
              updatedAt: date,
            ),
          )
          .issues
          .single
          .kind,
      FlowMigrationIssueKind.foreignPublication,
    );
    expect(
      valid
          .mapLocator(const TextOffsetLocator(chapterIndex: 2, offset: 0))
          .issue,
      isNotNull,
    );
  });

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
