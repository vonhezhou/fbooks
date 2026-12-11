import 'dart:convert';
import 'dart:isolate';

import 'package:fbooks/application/library/publication_versions.dart';
import 'package:fbooks/application/reader/annotation_difference_source.dart';
import 'package:fbooks/application/reader/annotation_resolver.dart';
import 'package:fbooks/domain/publication/publication_repository.dart';
import 'package:fbooks/domain/publication/publication_version.dart';
import 'package:fbooks/domain/reading/annotation_anchor_proof.dart';
import 'package:fbooks/domain/reading/content_difference.dart';
import 'package:fbooks/domain/reading/reading_annotation.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:uuid/uuid.dart';

enum AnnotationDifferenceState {
  unchanged,
  needsConfirmation,
  unlocatable,
  alreadyValid,
}

enum AnnotationDifferenceReason {
  originalUnavailable,
  originalUnverified,
  chapterAmbiguous,
  changedOrAmbiguous,
  calculationBudget,
  rangeOrderChanged,
  previousDecision,
}

class AnnotationDifferenceEntry {
  const AnnotationDifferenceEntry({
    required this.original,
    required this.state,
    this.reason,
    this.preview,
    this.sourceQuote,
    this.sourceProof,
    this.targetContext,
    this.contextTruncated = false,
  });
  final ReadingAnnotation original;
  final AnnotationDifferenceState state;
  final AnnotationDifferenceReason? reason;
  final AnnotationMigrationPreview? preview;
  final String? sourceQuote;
  final String? sourceProof;
  final String? targetContext;
  final bool contextTruncated;
}

class AnnotationDifferencePlan {
  AnnotationDifferencePlan({
    required this.id,
    required this.publicationId,
    required this.sourceVersion,
    required this.targetVersion,
    required this.generation,
    required Iterable<AnnotationDifferenceEntry> entries,
    required this.computedChapters,
  }) : entries = List.unmodifiable(entries);
  final String id;
  final String publicationId;
  final PublicationVersion sourceVersion;
  final PublicationVersion targetVersion;
  final int generation;
  final List<AnnotationDifferenceEntry> entries;
  final int computedChapters;
  List<AnnotationMigrationPreview> get automatic => [
    for (final entry in entries)
      if (entry.state == AnnotationDifferenceState.unchanged) entry.preview!,
  ];
}

/// 分析不写数据库；自动恢复在全部目标复核后一次提交，原批注从不覆盖。
class AnnotationDifferenceMigration {
  const AnnotationDifferenceMigration({
    required this.versions,
    required this.publications,
    required this.annotations,
    required this.files,
    required this.openSource,
    required this.codec,
    this.bindingLookup,
    this.maxChapterCells = 1000000,
  });
  static const algorithm = 'unique-paragraph-all-optimal-lcs-v1';
  final PublicationVersionRepository versions;
  final PublicationRepository publications;
  final ReadingAnnotationRepository annotations;
  final PublicationVersionFiles files;
  final AnnotationDifferenceSourceFactory openSource;
  final AnnotationAnchorProofCodec codec;
  final Future<({ReadingAnnotation annotation, String bindingId})?> Function(
    ReadingAnnotation,
    AnnotationSourceIdentity,
  )?
  bindingLookup;
  final int maxChapterCells;

  Future<void> undoUnchanged(AnnotationDifferencePlan plan) =>
      versions.revokeBatch([
        for (final preview in plan.automatic) preview.binding.id,
      ], expectedGeneration: plan.generation);

  Future<AnnotationDifferencePlan> prepare({
    required String publicationId,
    required String sourceVersionId,
    bool Function()? isCancelled,
    void Function(int completed, int total)? onProgress,
  }) async {
    void check() {
      if (isCancelled?.call() == true) {
        throw const ContentDifferenceCancelled();
      }
    }

    check();
    final head = await versions.head(publicationId);
    final allVersions = await versions.list(publicationId);
    final sourceVersion = allVersions.singleWhere(
      (v) => v.id == sourceVersionId,
    );
    final targetVersion = allVersions.singleWhere(
      (v) => v.id == head?.versionId,
    );
    if (head == null || sourceVersionId == head.versionId) {
      throw const PublicationVersionConflict();
    }
    final originals = await annotations.list(publicationId);
    final entries = <AnnotationDifferenceEntry>[];
    AnnotationDifferencePlan plan(int count) => AnnotationDifferencePlan(
      id: const Uuid().v4(),
      publicationId: publicationId,
      sourceVersion: sourceVersion,
      targetVersion: targetVersion,
      generation: head.generation,
      entries: entries,
      computedChapters: count,
    );
    if (originals.isEmpty) return plan(0);
    if (sourceVersion.location == null) {
      entries.addAll([
        for (final original in originals)
          AnnotationDifferenceEntry(
            original: original,
            state: AnnotationDifferenceState.unlocatable,
            reason: AnnotationDifferenceReason.originalUnavailable,
          ),
      ]);
      return plan(0);
    }
    final publication = await publications.findById(publicationId);
    if (publication == null || targetVersion.location == null) {
      throw const PublicationVersionConflict();
    }
    final sourceLease = await files.acquireFor(sourceVersion.location!);
    PublicationVersionFileLease? targetLease;
    AnnotationDifferenceSource? source;
    AnnotationDifferenceSource? target;
    try {
      targetLease = await files.acquireFor(targetVersion.location!);
      check();
      if (!await files.verify(sourceVersion) ||
          !await files.verify(targetVersion)) {
        throw StateError('Retained original integrity check failed');
      }
      source = await openSource(publication, sourceVersion);
      target = await openSource(publication, targetVersion);
      final oldResolver = AnnotationResolver(
        reader: source,
        codec: codec,
        bindingLookup: bindingLookup,
      );
      final targetResolver = AnnotationResolver(
        reader: target,
        codec: codec,
        bindingLookup: bindingLookup,
      );
      final correspondence = ContentChapterCorrespondence(
        originals: await source.catalog(checkCancelled: check),
        targets: await target.catalog(checkCancelled: check),
      );
      final priorTargetDecisions = (await versions.bindings(publicationId))
          .where((b) => b.versionId == targetVersion.id)
          .map((b) => b.annotationId)
          .toSet();
      final differences = <int, ChapterContentDifference>{};
      for (final original in originals) {
        check();
        final stamp = await versions.annotationStamp(
          publicationId,
          original.id,
        );
        final current = await targetResolver.resolve(
          original,
          isCancelled: isCancelled,
        );
        if (current.isValid) {
          entries.add(
            AnnotationDifferenceEntry(
              original: original,
              state: AnnotationDifferenceState.alreadyValid,
            ),
          );
        } else if (priorTargetDecisions.contains(original.id)) {
          // 用户曾确认或撤销过此版本的目标，自动匹配不能覆盖这项决定。
          entries.add(
            AnnotationDifferenceEntry(
              original: original,
              state: AnnotationDifferenceState.needsConfirmation,
              reason: AnnotationDifferenceReason.previousDecision,
            ),
          );
        } else {
          final old = await oldResolver.resolve(
            original,
            isCancelled: isCancelled,
          );
          if (!old.isValid) {
            entries.add(
              AnnotationDifferenceEntry(
                original: original,
                state: AnnotationDifferenceState.needsConfirmation,
                reason: AnnotationDifferenceReason.originalUnverified,
              ),
            );
          } else {
            final sourceLocator = old.targetLocator ?? original.locator;
            final sourceQuote = old.targetQuote ?? original.quote;
            final mapped = <ReadingLocator>[];
            String? targetContext;
            var contextTruncated = false;
            AnnotationDifferenceReason? reason;
            for (final part in annotationRangeParts(sourceLocator)) {
              check();
              final selection = await source.selection(part);
              if (selection == null) {
                reason = AnnotationDifferenceReason.originalUnverified;
                break;
              }
              final corresponding = correspondence.targetFor(
                selection.chapterIndex,
              );
              if (corresponding == null) {
                reason = AnnotationDifferenceReason.chapterAmbiguous;
                break;
              }
              var difference = differences[selection.chapterIndex];
              if (difference == null) {
                final oldChapter = await source.chapter(selection.chapterIndex);
                final newChapter = await target.chapter(corresponding.index);
                final cells = maxChapterCells;
                difference = await _difference(oldChapter, newChapter, cells);
                differences[selection.chapterIndex] = difference;
              }
              check();
              final range = difference.mapRange(selection.start, selection.end);
              var repeated = false;
              if (range != null &&
                  !difference.hasStructuralRange(
                    selection.start,
                    selection.end,
                  )) {
                final quote = await source.readQuote(part);
                final oldChapter = await source.chapter(selection.chapterIndex);
                final newChapter = await target.chapter(corresponding.index);
                repeated =
                    quote == null ||
                    _repeatedInParagraph(
                      oldChapter.text,
                      selection.start,
                      selection.end,
                      quote,
                    ) ||
                    _repeatedInParagraph(
                      newChapter.text,
                      range.start,
                      range.end,
                      quote,
                    );
              }
              if (range == null || repeated) {
                final context = difference.reviewContext(
                  selection.start,
                  selection.end,
                );
                final chapter = await target.chapter(corresponding.index);
                var end = context.end;
                if (end - context.start > 1000) {
                  end = context.start + 1000;
                  if (end < chapter.text.length &&
                      chapter.text.codeUnitAt(end) >= 0xdc00 &&
                      chapter.text.codeUnitAt(end) <= 0xdfff) {
                    end--;
                  }
                  contextTruncated = true;
                }
                targetContext = chapter.text.substring(context.start, end);
                reason = difference.budgetExceeded
                    ? AnnotationDifferenceReason.calculationBudget
                    : AnnotationDifferenceReason.changedOrAmbiguous;
                break;
              }
              final locator = await target.locator(
                ContentSelection(corresponding.index, range.start, range.end),
              );
              if (locator == null ||
                  await source.readQuote(part) !=
                      await target.readQuote(locator)) {
                reason = AnnotationDifferenceReason.changedOrAmbiguous;
                break;
              }
              mapped.add(locator);
            }
            final locator = reason == null ? _compose(mapped) : null;
            if (locator == null) {
              entries.add(
                AnnotationDifferenceEntry(
                  original: original,
                  sourceQuote: sourceQuote,
                  targetContext: targetContext,
                  contextTruncated: contextTruncated,
                  state: AnnotationDifferenceState.needsConfirmation,
                  reason:
                      reason ?? AnnotationDifferenceReason.rangeOrderChanged,
                ),
              );
            } else {
              final preview = await AnnotationVersionMigration(versions)
                  .preview(
                    original: original,
                    target: locator,
                    resolver: targetResolver,
                  );
              check();
              if (preview.generation != head.generation ||
                  preview.binding.originalJson != stamp ||
                  preview.binding.quote != sourceQuote) {
                throw const PublicationVersionConflict();
              }
              entries.add(
                AnnotationDifferenceEntry(
                  original: original,
                  sourceQuote: sourceQuote,
                  state: AnnotationDifferenceState.unchanged,
                  preview: preview,
                  sourceProof: old.targetProof ?? original.anchorProof,
                ),
              );
            }
          }
        }
        onProgress?.call(entries.length, originals.length);
        await Future<void>.delayed(Duration.zero);
      }
      check();
      final after = await versions.head(publicationId);
      if (after?.generation != head.generation ||
          after?.versionId != head.versionId) {
        throw const PublicationVersionConflict();
      }
      return plan(differences.length);
    } on AnnotationResolutionCancelled {
      throw const ContentDifferenceCancelled();
    } finally {
      try {
        await source?.close();
      } finally {
        try {
          await target?.close();
        } finally {
          try {
            await targetLease?.release();
          } finally {
            await sourceLease.release();
          }
        }
      }
    }
  }

  Future<void> applyUnchanged(
    AnnotationDifferencePlan plan, {
    bool Function()? isCancelled,
  }) async {
    void check() {
      if (isCancelled?.call() == true) throw const ContentDifferenceCancelled();
    }

    check();
    final previews = plan.automatic;
    if (previews.isEmpty) return;
    final head = await versions.head(plan.publicationId);
    if (head?.generation != plan.generation ||
        head?.versionId != plan.targetVersion.id) {
      throw const PublicationVersionConflict();
    }
    final publication = await publications.findById(plan.publicationId);
    final location = plan.targetVersion.location;
    if (publication == null || location == null) {
      throw const PublicationVersionConflict();
    }
    final lease = await files.acquireFor(location);
    AnnotationDifferenceSource? target;
    try {
      if (!await files.verify(plan.targetVersion)) {
        throw const PublicationVersionConflict();
      }
      target = await openSource(publication, plan.targetVersion);
      final resolver = AnnotationResolver(reader: target, codec: codec);
      for (final preview in previews) {
        check();
        final original = plan.entries
            .singleWhere((e) => e.original.id == preview.binding.annotationId)
            .original;
        if (!(await resolver.resolve(
          preview.binding.project(original),
          isCancelled: isCancelled,
        )).isValid) {
          throw const PublicationVersionConflict();
        }
      }
      check();
      await versions.confirmBatch(
        previews,
        PublicationVersionOperation(
          id: plan.id,
          publicationId: plan.publicationId,
          kind: 'annotation-difference',
          state: 'committed',
          createdAt: DateTime.now(),
          payloadJson: jsonEncode({
            'version': 1,
            'algorithm': algorithm,
            'sourceVersionId': plan.sourceVersion.id,
            'sourceSha256': plan.sourceVersion.sha256,
            'targetVersionId': plan.targetVersion.id,
            'targetSha256': plan.targetVersion.sha256,
            'generation': plan.generation,
            'bindingIds': [for (final p in previews) p.binding.id],
            'mappings': [
              for (final entry in plan.entries)
                if (entry.state == AnnotationDifferenceState.unchanged)
                  {
                    'annotationId': entry.original.id,
                    'bindingId': entry.preview!.binding.id,
                    'sourceProof': entry.sourceProof,
                    'targetProof': entry.preview!.binding.anchorProof,
                  },
            ],
          }),
        ),
        checkCancelled: check,
      );
    } on AnnotationResolutionCancelled {
      throw const ContentDifferenceCancelled();
    } finally {
      try {
        await target?.close();
      } finally {
        await lease.release();
      }
    }
  }
}

// 独立参数作用域，避免闭包连同数据库／会话上下文一起跨 isolate 发送。
Future<ChapterContentDifference> _difference(
  ContentChapter original,
  ContentChapter target,
  int maxCells,
) => Isolate.run(
  () => ChapterContentDifference(original, target, maxCells: maxCells),
);

ReadingLocator? _compose(List<ReadingLocator> parts) {
  if (parts.isEmpty) return null;
  if (parts.length == 1) return parts.single;
  if (parts.every((p) => p is TextOffsetLocator)) {
    final ranges = parts.cast<TextOffsetLocator>();
    if (ranges.indexed.any(
      (e) => e.$1 > 0 && ranges[e.$1 - 1].chapterIndex >= e.$2.chapterIndex,
    )) {
      return null;
    }
    return TextMultiChapterLocator(ranges);
  }
  if (parts.every((p) => p is PdfPageLocator)) {
    final ranges = parts.cast<PdfPageLocator>();
    if (ranges.indexed.any(
      (e) => e.$1 > 0 && ranges[e.$1 - 1].pageNumber >= e.$2.pageNumber,
    )) {
      return null;
    }
    return PdfPageLocator(
      ranges.first.pageNumber,
      textRanges: [for (final p in ranges) ...p.textRanges],
    );
  }
  return null;
}

// 字符最长匹配不得替重复引文决定归属；唯一完整结构已另行证明的范围除外。
bool _repeatedInParagraph(String text, int start, int end, String quote) {
  if (quote.isEmpty) return true;
  final from = start == 0 ? 0 : text.lastIndexOf('\n', start - 1) + 1;
  final newline = text.indexOf('\n', end);
  final to = newline < 0 ? text.length : newline;
  final first = text.indexOf(quote, from);
  if (first < 0 || first + quote.length > to) return true;
  final second = text.indexOf(quote, first + 1);
  return second >= 0 && second + quote.length <= to;
}
