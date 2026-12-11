import 'package:fbooks/domain/reading/annotation_anchor_proof.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';

enum EpubCfiMappingReason {
  invalidCfi,
  invalidSource,
  sourceUnavailable,
  sourceMismatch,
  invalidLocation,
  assertionMismatch,
  ambiguous,
  unsupportedFeature,
  nonLossless,
  budgetExceeded,
}

class EpubCfiMappingException implements Exception {
  const EpubCfiMappingException(this.reason);
  final EpubCfiMappingReason reason;
  @override
  String toString() => 'EPUB CFI mapping: ${reason.name}';
}

class EpubCfiMapping {
  EpubCfiMapping({
    required this.source,
    required this.locator,
    required Iterable<String> cfis,
    required this.quote,
    required this.previewText,
  }) : cfis = List.unmodifiable(cfis);
  final AnnotationSourceIdentity source;
  final ReadingLocator locator;
  final List<String> cfis;
  final String quote;
  final String previewText;
}
