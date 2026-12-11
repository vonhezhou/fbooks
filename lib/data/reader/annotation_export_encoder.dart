import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:fbooks/application/reader/reading_annotation_export.dart';
import 'package:fbooks/data/persistence/reading_locator_codec.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/reading/reading_annotation.dart';
import 'package:fbooks/domain/reading/annotation_anchor_proof.dart';

class AnnotationExportFile {
  const AnnotationExportFile({
    required this.fileName,
    required this.extension,
    required this.bytes,
  });
  final String fileName;
  final String extension;
  final Uint8List bytes;
}

AnnotationExportFile encodeAnnotations(
  Publication publication,
  List<ReadingAnnotation> annotations,
  AnnotationExportFormat format, {
  Map<String, AnnotationResolution> resolutions = const {},
  Map<String, Object?> cfis = const {},
}) {
  if (annotations.any(
    (annotation) => annotation.publicationId != publication.id,
  )) {
    throw ArgumentError('Annotations must belong to the exported publication');
  }
  final extension = format == AnnotationExportFormat.json ? 'json' : 'md';
  final base = publication.title.trim().replaceAll(
    RegExp(r'[\x00-\x1f\\/:*?"<>|]'),
    '_',
  );
  final name = base.isEmpty
      ? 'book'
      : String.fromCharCodes(base.runes.take(40));
  final text = format == AnnotationExportFormat.json
      ? const JsonEncoder.withIndent('  ').convert({
          'version': 1,
          'publication': {
            'id': publication.id,
            'title': publication.title,
            'authors': publication.authors,
            'format': publication.format.name,
          },
          'annotations': [
            for (final annotation in annotations)
              {
                'id': annotation.id,
                'quote': annotation.quote,
                'note': annotation.note,
                'color': annotation.color.name,
                'createdAt': annotation.createdAt.toUtc().toIso8601String(),
                'updatedAt': annotation.updatedAt.toUtc().toIso8601String(),
                'locator': _locator(annotation),
                'anchorProof': annotation.anchorProof,
                if (cfis.containsKey(annotation.id))
                  'epubCfi': cfis[annotation.id],
                'resolution': _resolution(resolutions[annotation.id]),
              },
          ],
        })
      : _markdown(publication, annotations, resolutions, cfis);
  return AnnotationExportFile(
    fileName: '$name-annotations.$extension',
    extension: extension,
    bytes: Uint8List.fromList(utf8.encode('$text\n')),
  );
}

Map<String, Object?> _locator(ReadingAnnotation annotation) {
  final locator = ReadingLocatorCodec.encode(annotation.locator);
  return {'type': locator.type, 'value': jsonDecode(locator.value)};
}

String _markdown(
  Publication publication,
  List<ReadingAnnotation> annotations,
  Map<String, AnnotationResolution> resolutions,
  Map<String, Object?> cfis,
) {
  final output = StringBuffer('# ${_inline(publication.title)}\n\n');
  if (publication.authors.isNotEmpty) {
    output.writeln('${publication.authors.map(_inline).join(', ')}\n');
  }
  output.writeln(
    _codeBlock(
      const JsonEncoder.withIndent('  ').convert({
        'publicationId': publication.id,
        'format': publication.format.name,
      }),
      'json',
    ),
  );
  if (annotations.isEmpty) output.writeln('暂无批注。');
  for (final (index, annotation) in annotations.indexed) {
    output.writeln('\n## 批注 ${index + 1}\n');
    final resolution = resolutions[annotation.id];
    output.writeln(
      '状态：${switch (resolution?.state) {
        AnnotationResolutionState.valid => '有效',
        AnnotationResolutionState.unlocatable => '无法定位',
        _ => '待确认',
      }}\n',
    );
    for (final line in annotation.quote.split('\n')) {
      output.writeln('> ${_inline(line)}');
    }
    if (annotation.note.isNotEmpty) {
      output.writeln('\n${_codeBlock(annotation.note, 'text')}');
    }
    output.writeln(
      '\n${_codeBlock(const JsonEncoder.withIndent('  ').convert({'id': annotation.id, 'color': annotation.color.name, 'createdAt': annotation.createdAt.toUtc().toIso8601String(), 'updatedAt': annotation.updatedAt.toUtc().toIso8601String(), 'locator': _locator(annotation), 'anchorProof': annotation.anchorProof, if (cfis.containsKey(annotation.id)) 'epubCfi': cfis[annotation.id], 'resolution': _resolution(resolution)}), 'json')}',
    );
  }
  return output.toString().trimRight();
}

Map<String, Object?> _resolution(AnnotationResolution? resolution) => {
  if (resolution?.bindingId != null)
    'migration': {
      'bindingId': resolution!.bindingId,
      'targetQuote': resolution.targetQuote,
      'targetProof': resolution.targetProof,
      if (resolution.targetLocator != null)
        'targetLocator': {
          'type': ReadingLocatorCodec.encode(resolution.targetLocator!).type,
          'value': jsonDecode(
            ReadingLocatorCodec.encode(resolution.targetLocator!).value,
          ),
        },
    },
  'state':
      (resolution?.state ?? AnnotationResolutionState.pendingConfirmation).name,
  'reason':
      (resolution?.reason ??
              (resolution == null
                  ? AnnotationResolutionReason.sourceUnavailable
                  : null))
          ?.name,
};

String _inline(String value) => value
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAllMapped(
      RegExp(r'[\\`*_{}\[\]()#+.!|~-]'),
      (match) => '\\${match[0]}',
    );

String _codeBlock(String value, String language) {
  final longest = RegExp('`+')
      .allMatches(value)
      .fold<int>(
        0,
        (length, match) => math.max(length, match.end - match.start),
      );
  final fence = List.filled(math.max(3, longest + 1), '`').join();
  return '$fence$language\n$value\n$fence\n';
}
