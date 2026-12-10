import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_id.dart';
import 'package:fbooks/domain/publication/publication_repository.dart';
import 'package:fbooks/domain/reading/reading_annotation.dart';
import 'package:fbooks/domain/reading/annotation_anchor_proof.dart';
import 'package:fbooks/application/reader/annotation_resolver.dart';

enum AnnotationExportFormat { markdown, json }

class ReadingAnnotationFilter {
  const ReadingAnnotationFilter({this.color, this.notesOnly = false});
  final AnnotationColor? color;
  final bool notesOnly;

  List<ReadingAnnotation> apply(Iterable<ReadingAnnotation> annotations) =>
      annotations
          .where(
            (annotation) =>
                (color == null || annotation.color == color) &&
                (!notesOnly || annotation.note.trim().isNotEmpty),
          )
          .toList(growable: false);
}

abstract interface class AnnotationExportWriter {
  Future<bool> save(
    Publication publication,
    List<ReadingAnnotation> annotations,
    AnnotationExportFormat format, {
    Map<String, AnnotationResolution> resolutions = const {},
  });
}

class ExportReadingAnnotations {
  const ExportReadingAnnotations({
    required this.publications,
    required this.annotations,
    required this.writer,
  });
  final PublicationRepository publications;
  final ReadingAnnotationRepository annotations;
  final AnnotationExportWriter writer;

  Future<bool> call(
    PublicationId id,
    AnnotationExportFormat format, {
    ReadingAnnotationFilter filter = const ReadingAnnotationFilter(),
    AnnotationResolver? resolver,
  }) async {
    final publication = await publications.findById(id);
    if (publication == null) throw StateError('Publication not found');
    final selected = filter.apply(await annotations.list(id));
    final resolutions = <String, AnnotationResolution>{};
    if (resolver != null) {
      for (final annotation in selected) {
        resolutions[annotation.id] = await resolver.resolve(annotation);
      }
    }
    return writer.save(
      publication,
      List.unmodifiable(selected),
      format,
      resolutions: resolutions,
    );
  }
}
