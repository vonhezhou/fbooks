import 'dart:convert';

import 'package:fbooks/data/persistence/reading_locator_codec.dart';
import 'package:fbooks/domain/reading/annotation_anchor_proof.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';

class JsonAnnotationAnchorProofCodec implements AnnotationAnchorProofCodec {
  const JsonAnnotationAnchorProofCodec();

  @override
  String encode(AnnotationAnchorProof proof) => jsonEncode({
    'version': 1,
    'publicationId': proof.publicationId,
    'source': {
      'scope': proof.source.scope,
      'algorithm': 'sha256',
      'digest': proof.source.sha256,
    },
    'parts': [
      for (final part in proof.parts)
        {'locator': _locator(part), 'quote': part.quote},
    ],
  });

  Map<String, String> _locator(AnnotationAnchorPart part) {
    final value = ReadingLocatorCodec.encode(part.locator);
    return {'type': value.type, 'value': value.value};
  }

  @override
  AnnotationAnchorProof? decode(String raw) {
    try {
      final value = jsonDecode(raw) as Map<String, dynamic>;
      if (value['version'] != 1) return null;
      final source = value['source'] as Map<String, dynamic>;
      if (source['algorithm'] != 'sha256') return null;
      return AnnotationAnchorProof(
        publicationId: value['publicationId'] as String,
        source: AnnotationSourceIdentity(
          scope: source['scope'] as String,
          sha256: source['digest'] as String,
        ),
        parts: [for (final part in value['parts'] as List) _decodePart(part)],
      );
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    } on ArgumentError {
      return null;
    }
  }

  AnnotationAnchorPart _decodePart(Object? raw) {
    final part = raw as Map<String, dynamic>;
    final locator = part['locator'] as Map<String, dynamic>;
    final type = locator['type'] as String;
    final value =
        jsonDecode(locator['value'] as String) as Map<String, dynamic>;
    final ReadingLocator decoded;
    if (type == 'text-range') {
      final index = value['index'] as int;
      final offset = value['offset'] as int;
      if (index < 0 || offset < 0) {
        throw const FormatException('Invalid annotation chapter position');
      }
      decoded = TextOffsetLocator(
        chapterIndex: index,
        offset: offset,
        textRange: TextRange(
          chapterKey: value['key'] as String,
          revision: value['revision'] as String,
          start: value['start'] as int,
          end: value['end'] as int,
          version: value['version'] as int,
        ),
      );
    } else if (type == 'pdf-text-range') {
      final ranges = value['ranges'] as List;
      if (ranges.length != 1) {
        throw const FormatException('Expected one annotation page range');
      }
      final range = ranges.single as Map<String, dynamic>;
      final page = value['page'] as int;
      if (page < 1 || page != range['page']) {
        throw const FormatException('Invalid annotation page');
      }
      decoded = PdfPageLocator(
        page,
        textRanges: [
          PdfTextRange(
            pageNumber: page,
            revision: range['revision'] as String,
            start: range['start'] as int,
            end: range['end'] as int,
            version: range['version'] as int,
          ),
        ],
      );
    } else {
      throw const FormatException('Unsupported annotation range');
    }
    return AnnotationAnchorPart(
      locator: decoded,
      quote: part['quote'] as String,
    );
  }
}
