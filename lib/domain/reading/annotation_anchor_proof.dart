import 'package:fbooks/domain/reading/reading_locator.dart';

/// 当前阅读器实际消费的固定输入身份，不接受缓存查询提示。
class AnnotationSourceIdentity {
  AnnotationSourceIdentity({required this.scope, required this.sha256}) {
    if ((scope != 'original-file' && scope != 'fixed-text-snapshot') ||
        !RegExp(r'^[a-f0-9]{64}$').hasMatch(sha256)) {
      throw ArgumentError('Unsupported annotation source identity');
    }
  }

  final String scope;
  final String sha256;

  bool matches(AnnotationSourceIdentity other) =>
      scope == other.scope && sha256 == other.sha256;
}

class AnnotationAnchorPart {
  const AnnotationAnchorPart({required this.locator, required this.quote});
  final ReadingLocator locator;
  final String quote;
}

/// 只证明首次捕获的输入与范围，不能充当跨版本迁移结果。
class AnnotationAnchorProof {
  AnnotationAnchorProof({
    required this.publicationId,
    required this.source,
    required Iterable<AnnotationAnchorPart> parts,
  }) : parts = List.unmodifiable(parts) {
    if (publicationId.isEmpty ||
        this.parts.isEmpty ||
        this.parts.any((part) => part.quote.isEmpty)) {
      throw ArgumentError('Empty annotation anchor proof');
    }
  }

  final String publicationId;
  final AnnotationSourceIdentity source;
  final List<AnnotationAnchorPart> parts;
}

/// 协议编解码由数据层实现；未知或损坏的输入由记录原样保留。
abstract interface class AnnotationAnchorProofCodec {
  String encode(AnnotationAnchorProof proof);
  AnnotationAnchorProof? decode(String raw);
}

enum AnnotationResolutionState { valid, pendingConfirmation, unlocatable }

enum AnnotationResolutionReason {
  missingProof,
  unsupportedProof,
  invalidProof,
  sourceUnavailable,
  changedSource,
  invalidRange,
  changedQuote,
}

class AnnotationResolution {
  const AnnotationResolution(
    this.state, {
    this.reason,
    this.targetLocator,
    this.targetQuote,
    this.targetProof,
    this.bindingId,
  });
  static const valid = AnnotationResolution(AnnotationResolutionState.valid);
  final AnnotationResolutionState state;
  final AnnotationResolutionReason? reason;
  final ReadingLocator? targetLocator;
  final String? targetQuote;
  final String? targetProof;
  final String? bindingId;
  bool get isValid => state == AnnotationResolutionState.valid;
}

/// 按原范围读取严格引文；实现不得搜索相似文字或绑定首个同句。
abstract interface class AnnotationEvidenceReader {
  String get publicationId;
  Future<AnnotationSourceIdentity?> sourceIdentity();
  Future<String?> readQuote(ReadingLocator locator);
}

/// 展示坐标不参与范围身份；章节序号、身份、修订及全部分段必须一致。
bool sameAnnotationRange(ReadingLocator left, ReadingLocator right) =>
    switch ((left, right)) {
      (TextOffsetLocator a, TextOffsetLocator b) =>
        a.chapterIndex == b.chapterIndex &&
            a.textRange != null &&
            b.textRange != null &&
            a.textRange!.version == b.textRange!.version &&
            a.textRange!.chapterKey == b.textRange!.chapterKey &&
            a.textRange!.revision == b.textRange!.revision &&
            a.textRange!.start == b.textRange!.start &&
            a.textRange!.end == b.textRange!.end,
      (PdfPageLocator a, PdfPageLocator b) =>
        a.pageNumber == b.pageNumber &&
            a.textRanges.length == b.textRanges.length &&
            a.textRanges.indexed.every((entry) {
              final x = entry.$2;
              final y = b.textRanges[entry.$1];
              return x.version == y.version &&
                  x.pageNumber == y.pageNumber &&
                  x.revision == y.revision &&
                  x.start == y.start &&
                  x.end == y.end;
            }),
      _ => false,
    };

List<ReadingLocator> annotationRangeParts(ReadingLocator locator) =>
    switch (locator) {
      TextOffsetLocator() => [locator],
      TextMultiChapterLocator(:final ranges) => ranges,
      PdfPageLocator(:final textRanges) => [
        for (final range in textRanges)
          PdfPageLocator(range.pageNumber, textRanges: [range]),
      ],
      _ => const [],
    };
