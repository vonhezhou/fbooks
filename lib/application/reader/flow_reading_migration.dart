import 'package:fbooks/application/reader/flow_annotation_parts.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/converted_flow_book.dart';
import 'package:fbooks/domain/reading/reading_annotation.dart';
import 'package:fbooks/domain/reading/reading_bookmark.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/reading_progress.dart';

class FlowReadingCompatibilityRecords {
  const FlowReadingCompatibilityRecords({
    this.progress,
    this.bookmarks = const [],
    this.annotations = const [],
    this.speechLocators = const [],
  });
  final ReadingProgress? progress;
  final List<ReadingBookmark> bookmarks;
  final List<ReadingAnnotation> annotations;
  final List<ReadingLocator> speechLocators;
}

enum FlowMigrationIssueKind {
  duplicateChapterKey,
  invalidChapterIndex,
  missingChapter,
  changedCanonicalText,
  unsupportedLocator,
  unsupportedRangeVersion,
  invalidRange,
  conflictingChapterIdentity,
  quoteMismatch,
  foreignPublication,
  changedAnchors,
}

class FlowMigrationIssue {
  const FlowMigrationIssue(this.kind, {this.chapterKey, this.recordId});
  final FlowMigrationIssueKind kind;
  final String? chapterKey;
  final String? recordId;
}

class FlowLocatorMapping {
  const FlowLocatorMapping({
    required this.original,
    this.replacement,
    this.issue,
  });
  final ReadingLocator original;
  final TextOffsetLocator? replacement;
  final FlowMigrationIssue? issue;
}

class FlowReadingDataMigration {
  const FlowReadingDataMigration({
    required this.progress,
    required this.bookmarks,
    required this.annotations,
    required this.issues,
  });
  final ReadingProgress? progress;
  final List<ReadingBookmark> bookmarks;
  final List<ReadingAnnotation> annotations;
  final List<FlowMigrationIssue> issues;
  bool get canApply => issues.isEmpty;
}

// 首期只接受完整规范正文相等的显式章节身份；不使用引文搜索或哈希相等猜测映射。
class FlowReadingMigrationPlan {
  FlowReadingMigrationPlan({
    required this.legacy,
    required this.target,
    Map<String, String> chapterAliases = const {},
  }) {
    _prove(chapterAliases);
  }

  /// 以完整正文校验一对同索引章节，不将原索引重新编号。
  ///
  /// 仅代表该章的证明；整书调用方还须验证完整目录身份、所有章节及锚点。
  FlowReadingMigrationPlan.chapter({
    required String publicationId,
    required FlowChapter legacyChapter,
    required FlowChapter targetChapter,
    Map<String, String> chapterAliases = const {},
  }) : legacy = FlowDocument(
         publicationId: publicationId,
         chapters: [legacyChapter],
       ),
       target = FlowDocument(
         publicationId: publicationId,
         chapters: [targetChapter],
       ) {
    if (legacyChapter.index < 0 || targetChapter.index != legacyChapter.index) {
      _issues.add(
        const FlowMigrationIssue(FlowMigrationIssueKind.invalidChapterIndex),
      );
    }
    _prove(
      chapterAliases,
      legacyIndexOffset: legacyChapter.index,
      targetIndexOffset: targetChapter.index,
    );
  }

  void _prove(
    Map<String, String> chapterAliases, {
    int legacyIndexOffset = 0,
    int targetIndexOffset = 0,
  }) {
    _index(legacy, _legacy, indexOffset: legacyIndexOffset);
    _index(target, _target, indexOffset: targetIndexOffset);
    _legacyByIndex.addEntries(
      _legacy.values.map((chapter) => MapEntry(chapter.index, chapter)),
    );
    _targetByIndex.addEntries(
      _target.values.map((chapter) => MapEntry(chapter.index, chapter)),
    );
    if (legacy.publicationId != target.publicationId) {
      _issues.add(
        const FlowMigrationIssue(FlowMigrationIssueKind.foreignPublication),
      );
    }
    final used = <String>{};
    for (final key in _legacy.keys) {
      final before = _legacy[key]!;
      final targetKey = chapterAliases[key] ?? key;
      final after = _target[targetKey];
      if (after == null) {
        _issues.add(
          FlowMigrationIssue(
            FlowMigrationIssueKind.missingChapter,
            chapterKey: key,
          ),
        );
      } else if (!used.add(targetKey)) {
        _issues.add(
          FlowMigrationIssue(
            FlowMigrationIssueKind.duplicateChapterKey,
            chapterKey: targetKey,
          ),
        );
      } else if (before.text != after.text &&
          FlowTextIndex.normalize(before.text) !=
              FlowTextIndex.normalize(after.text)) {
        _issues.add(
          FlowMigrationIssue(
            FlowMigrationIssueKind.changedCanonicalText,
            chapterKey: key,
          ),
        );
      } else {
        _mappedTargets[key] = after;
      }
    }
    for (final key in _target.keys.where((key) => !used.contains(key))) {
      _issues.add(
        FlowMigrationIssue(
          FlowMigrationIssueKind.missingChapter,
          chapterKey: key,
        ),
      );
    }
  }

  final FlowDocument legacy;
  final FlowDocument target;
  final _legacy = <String, FlowChapter>{};
  final _target = <String, FlowChapter>{};
  final _mappedTargets = <String, FlowChapter>{};
  final _legacyByIndex = <int, FlowChapter>{};
  final _targetByIndex = <int, FlowChapter>{};
  final _issues = <FlowMigrationIssue>[];
  List<FlowMigrationIssue> get issues => List.unmodifiable(_issues);
  bool get documentsMatch => _issues.isEmpty;

  ConvertedFlowBook legacyIdentityView(ConvertedFlowBook book) {
    if (!documentsMatch || !identical(book.document, target)) {
      throw StateError(
        'Flow documents do not have a proven compatibility mapping',
      );
    }
    final names = {
      for (final entry in _mappedTargets.entries) entry.value.index: entry.key,
    };
    return ConvertedFlowBook(
      document: FlowDocument(
        publicationId: target.publicationId,
        tableOfContents: target.tableOfContents,
        pageDirection: target.pageDirection,
        chapters: [
          for (final chapter in target.chapters)
            FlowChapter(
              index: chapter.index,
              title: chapter.title,
              text: chapter.text,
              sourceKey: names[chapter.index],
              inlines: chapter.inlines,
              blocks: chapter.blocks,
              transitionalHtml: chapter.transitionalHtml,
              embeddedFonts: chapter.embeddedFonts,
              layoutFeatures: chapter.layoutFeatures,
              hasMixedImages: chapter.hasMixedImages,
              requiresSpatialLayout: chapter.requiresSpatialLayout,
              estimatedCharacterCount: chapter.estimatedCharacterCount,
            ),
        ],
      ),
      anchors: book.anchors,
      footnotes: book.footnotes,
      chapterKeyPrefixes: Map.unmodifiable(
        book.chapterKeyPrefixes.map(
          (prefix, key) => MapEntry(prefix, names[_target[key]!.index]!),
        ),
      ),
    );
  }

  List<FlowMigrationIssue> compareAnchors({
    required List<Map<String, int>> legacyAnchors,
    required List<Map<String, int>> targetAnchors,
  }) {
    if (!documentsMatch) return issues;
    if (legacyAnchors.length != legacy.chapters.length ||
        targetAnchors.length != target.chapters.length) {
      return const [FlowMigrationIssue(FlowMigrationIssueKind.changedAnchors)];
    }
    final beforeByIndex = {
      for (final (i, chapter) in legacy.chapters.indexed)
        chapter.index: legacyAnchors[i],
    };
    final afterByIndex = {
      for (final (i, chapter) in target.chapters.indexed)
        chapter.index: targetAnchors[i],
    };
    return List.unmodifiable([
      for (final chapter in legacy.chapters)
        if (!_sameAnchors(
          beforeByIndex[chapter.index]!,
          afterByIndex[_mappedTargets[chapter.sourceKey]!.index]!,
        ))
          FlowMigrationIssue(
            FlowMigrationIssueKind.changedAnchors,
            chapterKey: chapter.sourceKey,
          ),
    ]);
  }

  bool _sameAnchors(Map<String, int> before, Map<String, int> after) =>
      before.length == after.length &&
      before.entries.every((entry) => after[entry.key] == entry.value);

  void _index(
    FlowDocument document,
    Map<String, FlowChapter> output, {
    int indexOffset = 0,
  }) {
    if (document.chapters.isEmpty) {
      _issues.add(
        const FlowMigrationIssue(FlowMigrationIssueKind.missingChapter),
      );
    }
    for (final (index, chapter) in document.chapters.indexed) {
      if (chapter.index != index + indexOffset) {
        _issues.add(
          const FlowMigrationIssue(FlowMigrationIssueKind.invalidChapterIndex),
        );
      }
      final key = chapter.sourceKey;
      if (key == null || key.isEmpty) {
        _issues.add(
          const FlowMigrationIssue(FlowMigrationIssueKind.missingChapter),
        );
      } else if (output.containsKey(key)) {
        _issues.add(
          FlowMigrationIssue(
            FlowMigrationIssueKind.duplicateChapterKey,
            chapterKey: key,
          ),
        );
      } else {
        output[key] = chapter;
      }
    }
  }

  FlowLocatorMapping mapLocator(ReadingLocator locator) {
    FlowLocatorMapping fail(FlowMigrationIssueKind kind, {String? key}) =>
        FlowLocatorMapping(
          original: locator,
          issue: FlowMigrationIssue(kind, chapterKey: key),
        );
    if (!documentsMatch) {
      return FlowLocatorMapping(original: locator, issue: _issues.first);
    }
    if (locator is! TextOffsetLocator) {
      return fail(FlowMigrationIssueKind.unsupportedLocator);
    }
    final range = locator.textRange;
    if (range != null &&
        locator.chapterId != null &&
        locator.chapterId != range.chapterKey) {
      return fail(FlowMigrationIssueKind.conflictingChapterIdentity);
    }
    final key =
        range?.chapterKey ??
        locator.chapterId ??
        _legacyByIndex[locator.chapterIndex]?.sourceKey;
    final before = _legacy[key];
    final after = _mappedTargets[key] ?? (range != null ? _target[key] : null);
    if (after == null || (before == null && range == null)) {
      return fail(FlowMigrationIssueKind.missingChapter, key: key);
    }
    final index = FlowTextIndex(after);
    TextRange converted;
    if (range != null) {
      if (range.version != 1) {
        return fail(FlowMigrationIssueKind.unsupportedRangeVersion, key: key);
      }
      // 已转换记录使用目标章节键；整体身份和正文已验证后，直接核对当前目标修订。
      final sourceIndex = before == null || identical(before, after)
          ? index
          : FlowTextIndex(before);
      if (sourceIndex.validate(range) != TextRangeStatus.resolved) {
        return fail(FlowMigrationIssueKind.invalidRange, key: key);
      }
      converted = index.range(range.start, range.end);
    } else {
      if (locator.offset != 0 ||
          locator.paragraphIndex != null ||
          locator.characterOffset != null) {
        return fail(FlowMigrationIssueKind.unsupportedLocator, key: key);
      }
      converted = index.range(0, 0);
    }
    return FlowLocatorMapping(
      original: locator,
      replacement: TextOffsetLocator(
        chapterIndex: after.index,
        offset: 0,
        chapterId: index.chapterKey,
        textRange: converted,
      ),
    );
  }

  FlowReadingDataMigration mapData({
    ReadingProgress? progress,
    List<ReadingBookmark> bookmarks = const [],
    List<ReadingAnnotation> annotations = const [],
  }) {
    if (!documentsMatch) {
      return FlowReadingDataMigration(
        progress: progress,
        bookmarks: List.unmodifiable(bookmarks),
        annotations: List.unmodifiable(annotations),
        issues: issues,
      );
    }
    final failures = [..._issues];
    TextOffsetLocator? resolve(
      String publicationId,
      ReadingLocator locator,
      String recordId,
    ) {
      if (publicationId != target.publicationId) {
        failures.add(
          FlowMigrationIssue(
            FlowMigrationIssueKind.foreignPublication,
            recordId: recordId,
          ),
        );
        return null;
      }
      final result = mapLocator(locator);
      if (result.issue case final issue?) {
        failures.add(
          FlowMigrationIssue(
            issue.kind,
            chapterKey: issue.chapterKey,
            recordId: recordId,
          ),
        );
      }
      return result.replacement;
    }

    ReadingProgress? mappedProgress;
    if (progress != null) {
      final locator = resolve(
        progress.publicationId,
        progress.locator,
        'progress',
      );
      if (locator != null) {
        mappedProgress = ReadingProgress(
          publicationId: progress.publicationId,
          locator: locator,
          updatedAt: progress.updatedAt,
          progression: progress.progression,
        );
      }
    }
    final mappedBookmarks = <ReadingBookmark>[];
    for (final bookmark in bookmarks) {
      final locator = resolve(
        bookmark.publicationId,
        bookmark.locator,
        bookmark.id,
      );
      if (locator != null) {
        mappedBookmarks.add(
          ReadingBookmark(
            id: bookmark.id,
            publicationId: bookmark.publicationId,
            name: bookmark.name,
            locator: locator,
            createdAt: bookmark.createdAt,
          ),
        );
      }
    }
    final mappedAnnotations = <ReadingAnnotation>[];
    for (final annotation in annotations) {
      final parts = flowAnnotationParts(annotation);
      if (parts == null) {
        failures.add(
          FlowMigrationIssue(
            annotation.locator.textSegments.isEmpty
                ? FlowMigrationIssueKind.unsupportedLocator
                : FlowMigrationIssueKind.quoteMismatch,
            recordId: annotation.id,
          ),
        );
        continue;
      }
      final mapped = <TextOffsetLocator>[];
      var valid = true;
      for (final part in parts) {
        final locator = resolve(
          annotation.publicationId,
          part.locator,
          annotation.id,
        );
        if (locator == null) {
          valid = false;
          continue;
        }
        final index = FlowTextIndex(_targetByIndex[locator.chapterIndex]!);
        if (FlowTextIndex.normalize(index.textFor(locator.textRange!) ?? '') !=
            part.quote) {
          failures.add(
            FlowMigrationIssue(
              FlowMigrationIssueKind.quoteMismatch,
              recordId: annotation.id,
            ),
          );
          valid = false;
        }
        mapped.add(locator);
      }
      if (!valid) continue;
      final ReadingLocator locator;
      try {
        locator = annotation.locator is TextMultiChapterLocator
            ? TextMultiChapterLocator(mapped)
            : mapped.single;
      } on ArgumentError {
        failures.add(
          FlowMigrationIssue(
            FlowMigrationIssueKind.invalidRange,
            recordId: annotation.id,
          ),
        );
        continue;
      }
      mappedAnnotations.add(
        ReadingAnnotation(
          id: annotation.id,
          publicationId: annotation.publicationId,
          locator: locator,
          quote: annotation.quote,
          color: annotation.color,
          note: annotation.note,
          createdAt: annotation.createdAt,
          updatedAt: annotation.updatedAt,
        ),
      );
    }
    // 任一记录无法证明安全时整批保留原对象，调用方不能误用部分成功候选覆盖用户数据。
    final success = failures.isEmpty;
    return FlowReadingDataMigration(
      progress: success ? mappedProgress : progress,
      bookmarks: List.unmodifiable(success ? mappedBookmarks : bookmarks),
      annotations: List.unmodifiable(success ? mappedAnnotations : annotations),
      issues: List.unmodifiable(failures),
    );
  }
}
