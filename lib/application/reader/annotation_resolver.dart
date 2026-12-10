import 'package:fbooks/domain/reading/annotation_anchor_proof.dart';
import 'package:fbooks/domain/reading/reading_annotation.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';

class AnnotationResolutionCancelled implements Exception {
  const AnnotationResolutionCancelled();
}

/// 绘制、跳转与导出共用；结果仅适用于所绑定的阅读会话。
class AnnotationResolver {
  const AnnotationResolver({
    required this.reader,
    required this.codec,
    this.bindingLookup,
  });
  final AnnotationEvidenceReader reader;
  final AnnotationAnchorProofCodec codec;
  final Future<({ReadingAnnotation annotation, String bindingId})?> Function(
    ReadingAnnotation,
    AnnotationSourceIdentity,
  )?
  bindingLookup;

  Future<AnnotationResolution> resolve(
    ReadingAnnotation annotation, {
    bool Function()? isCancelled,
  }) async {
    void check() {
      if (isCancelled?.call() == true) {
        throw const AnnotationResolutionCancelled();
      }
    }

    check();
    final lookup = bindingLookup;
    if (lookup != null) {
      try {
        final source = await reader.sourceIdentity();
        check();
        final target = source == null ? null : await lookup(annotation, source);
        check();
        if (target != null) {
          final result = await AnnotationResolver(
            reader: reader,
            codec: codec,
          ).resolve(target.annotation, isCancelled: isCancelled);
          check();
          return AnnotationResolution(
            result.state,
            reason: result.reason,
            targetLocator: result.isValid ? target.annotation.locator : null,
            targetQuote: target.annotation.quote,
            targetProof: target.annotation.anchorProof,
            bindingId: target.bindingId,
          );
        }
      } on AnnotationResolutionCancelled {
        rethrow;
      } on Exception {
        check();
        return _pending(AnnotationResolutionReason.sourceUnavailable);
      } on StateError {
        check();
        return _pending(AnnotationResolutionReason.sourceUnavailable);
      }
    }
    final raw = annotation.anchorProof;
    if (raw == null) return _pending(AnnotationResolutionReason.missingProof);
    final proof = codec.decode(raw);
    if (proof == null) {
      return _pending(AnnotationResolutionReason.unsupportedProof);
    }
    final ranges = annotationRangeParts(annotation.locator);
    if (annotation.publicationId != reader.publicationId ||
        proof.publicationId != annotation.publicationId ||
        ranges.isEmpty ||
        ranges.length != proof.parts.length ||
        proof.parts.map((part) => part.quote).join('\n') != annotation.quote ||
        ranges.indexed.any(
          (entry) =>
              !sameAnnotationRange(entry.$2, proof.parts[entry.$1].locator),
        )) {
      return _unlocatable(AnnotationResolutionReason.invalidProof);
    }
    try {
      final source = await reader.sourceIdentity();
      check();
      if (source == null) {
        return _pending(AnnotationResolutionReason.sourceUnavailable);
      }
      if (!proof.source.matches(source)) {
        return _unlocatable(AnnotationResolutionReason.changedSource);
      }
      for (final part in proof.parts) {
        final quote = await reader.readQuote(part.locator);
        check();
        if (quote == null) {
          return _unlocatable(AnnotationResolutionReason.invalidRange);
        }
        if (quote != part.quote) {
          return _unlocatable(AnnotationResolutionReason.changedQuote);
        }
      }
      final after = await reader.sourceIdentity();
      check();
      if (after == null) {
        return _pending(AnnotationResolutionReason.sourceUnavailable);
      }
      return source.matches(after)
          ? AnnotationResolution.valid
          : _unlocatable(AnnotationResolutionReason.changedSource);
    } on AnnotationResolutionCancelled {
      rethrow;
    } on Exception {
      check();
      return _pending(AnnotationResolutionReason.sourceUnavailable);
    } on StateError {
      check();
      return _pending(AnnotationResolutionReason.sourceUnavailable);
    }
  }

  /// 仅用于新建批注；旧记录不得通过此入口补造历史证据。
  Future<({String quote, String anchorProof})?> capture({
    required String publicationId,
    required ReadingLocator locator,
    bool Function()? isCancelled,
  }) async {
    void check() {
      if (isCancelled?.call() == true) {
        throw const AnnotationResolutionCancelled();
      }
    }

    check();
    if (publicationId != reader.publicationId) return null;
    final ranges = annotationRangeParts(locator);
    if (ranges.isEmpty) return null;
    final source = await reader.sourceIdentity();
    check();
    if (source == null) return null;
    final parts = <AnnotationAnchorPart>[];
    for (final range in ranges) {
      final quote = await reader.readQuote(range);
      check();
      if (quote == null || quote.isEmpty) return null;
      parts.add(AnnotationAnchorPart(locator: range, quote: quote));
    }
    final after = await reader.sourceIdentity();
    check();
    if (after == null || !source.matches(after)) return null;
    return (
      quote: parts.map((part) => part.quote).join('\n'),
      anchorProof: codec.encode(
        AnnotationAnchorProof(
          publicationId: publicationId,
          source: source,
          parts: parts,
        ),
      ),
    );
  }

  static AnnotationResolution _pending(AnnotationResolutionReason reason) =>
      AnnotationResolution(
        AnnotationResolutionState.pendingConfirmation,
        reason: reason,
      );
  static AnnotationResolution _unlocatable(AnnotationResolutionReason reason) =>
      AnnotationResolution(
        AnnotationResolutionState.unlocatable,
        reason: reason,
      );
}
