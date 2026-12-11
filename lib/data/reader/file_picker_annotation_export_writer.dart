import 'package:fbooks/application/reader/annotation_cfi_export.dart';
import 'package:fbooks/application/reader/reading_annotation_export.dart';
import 'package:fbooks/data/reader/annotation_export_encoder.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/reading/reading_annotation.dart';
import 'package:fbooks/domain/reading/annotation_anchor_proof.dart';
import 'package:file_picker/file_picker.dart';

class FilePickerAnnotationExportWriter implements AnnotationExportWriter {
  FilePickerAnnotationExportWriter({FilePicker? picker, this.cfiSupplement})
    : _picker = picker ?? FilePicker.platform;
  final FilePicker _picker;
  final AnnotationCfiSupplement? cfiSupplement;

  @override
  Future<bool> save(
    Publication publication,
    List<ReadingAnnotation> annotations,
    AnnotationExportFormat format, {
    Map<String, AnnotationResolution> resolutions = const {},
  }) async {
    final cfis =
        await cfiSupplement?.call(publication, annotations, resolutions) ??
        const <String, Object?>{};
    final file = encodeAnnotations(
      publication,
      annotations,
      format,
      resolutions: resolutions,
      cfis: cfis,
    );
    final path = await _picker.saveFile(
      fileName: file.fileName,
      type: FileType.custom,
      allowedExtensions: [file.extension],
      bytes: file.bytes,
      lockParentWindow: true,
    );
    return path != null;
  }
}
