import 'package:fbooks/application/reader/epub_cfi_mapping.dart';
import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/reading/annotation_anchor_proof.dart';
import 'package:fbooks/domain/reading/epub_cfi_mapping.dart';
import 'package:fbooks/domain/reading/reading_annotation.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';

/// 一次导出复用固定阅读源；历史原件证明缺失时只导出原因，不补造身份。
class AnnotationCfiExport {
  const AnnotationCfiExport({
    required this.sessions,
    required this.mappings,
    required this.codec,
  });
  final FlowReadingSessionFactory sessions;
  final EpubCfiMappingFactory mappings;
  final AnnotationAnchorProofCodec codec;

  Future<Map<String, Object?>> call(
    Publication publication,
    List<ReadingAnnotation> annotations,
    Map<String, AnnotationResolution> resolutions,
  ) async {
    if (publication.format != PublicationFormat.epub || annotations.isEmpty) {
      return const {};
    }
    FlowReadingSession? reading;
    EpubCfiMappingSession? mapper;
    final result = <String, Object?>{};
    try {
      reading = await sessions.open(publication);
      mapper = await mappings(publication, reading);
      for (final annotation in annotations) {
        final resolution = resolutions[annotation.id];
        result[annotation.id] = {
          'original': await _encode(
            mapper,
            publication.id,
            annotation.locator,
            annotation.quote,
            annotation.anchorProof,
          ),
          if (resolution?.targetLocator != null)
            'migrationTarget': await _encode(
              mapper,
              publication.id,
              resolution!.targetLocator!,
              resolution.targetQuote ?? '',
              resolution.targetProof,
            ),
        };
      }
    } on Exception {
      for (final annotation in annotations) {
        result.putIfAbsent(
          annotation.id,
          () => {
            'original': {'reason': 'sourceUnavailable'},
          },
        );
      }
    } finally {
      try {
        await mapper?.close();
      } finally {
        await reading?.close();
      }
    }
    return result;
  }

  Future<Map<String, Object?>> _encode(
    EpubCfiMappingSession mapper,
    String publicationId,
    ReadingLocator locator,
    String quote,
    String? rawProof,
  ) async {
    final proof = rawProof == null ? null : codec.decode(rawProof);
    if (proof == null) return {'reason': 'missingOrUnsupportedProof'};
    final parts = annotationRangeParts(locator);
    if (proof.publicationId != publicationId ||
        parts.isEmpty ||
        parts.length != proof.parts.length ||
        proof.parts.map((p) => p.quote).join('\n') != quote ||
        parts.indexed.any(
          (e) => !sameAnnotationRange(e.$2, proof.parts[e.$1].locator),
        )) {
      return {'reason': 'invalidProof'};
    }
    try {
      final mapped = await mapper.encode(
        locator,
        expectedSource: proof.source,
        expectedQuote: quote,
      );
      return {
        'cfis': mapped.cfis,
        'source': {
          'scope': mapped.source.scope,
          'algorithm': 'sha256',
          'digest': mapped.source.sha256,
        },
        'quote': mapped.quote,
      };
    } on EpubCfiMappingException catch (e) {
      return {'reason': e.reason.name};
    }
  }
}

typedef AnnotationCfiSupplement = Future<Map<String, Object?>> Function(
  Publication publication,
  List<ReadingAnnotation> annotations,
  Map<String, AnnotationResolution> resolutions,
);
