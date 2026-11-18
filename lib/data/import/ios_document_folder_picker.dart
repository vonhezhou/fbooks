import 'package:fbooks/application/library/local_publication_importer.dart';
import 'package:fbooks/data/import/file_picker_document_folder_picker.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:flutter/services.dart';

class IosDocumentFolderPicker implements LocalDocumentFolderPicker {
  IosDocumentFolderPicker([
    this._channel = const MethodChannel('fbooks/document_folder'),
  ]);

  final MethodChannel _channel;

  @override
  Future<LocalPublicationCandidate?> pick({
    PublicationFormat? format,
    Uri? directory,
    Uri? entry,
  }) async {
    final result = await _channel.invokeMapMethod<String, dynamic>('pick', {
      'extensions': PublicationFormatDetector.documentFolderExtensions
          .where(
            (extension) =>
                format == null ||
                PublicationFormatDetector.fromFileName('entry.$extension') ==
                    format,
          )
          .toList(),
      'directory': directory?.toString(),
      'entry': entry?.toString(),
    });
    if (result == null) return null;
    final token = result['token'] as String;
    final access = LocalPublicationAccess(
      () => _channel.invokeMethod<void>('release', token),
    );
    try {
      // 两个系统面板均返回原始 URL，沿用全部平台共享的目录边界校验。
      final candidate = await FilePickerDocumentFolderPicker().pick(
        format: format,
        directory: Uri.parse(result['directory'] as String),
        entry: Uri.parse(result['entry'] as String),
      );
      if (candidate == null) {
        await access.release();
        return null;
      }
      return LocalPublicationCandidate(
        fileName: candidate.fileName,
        location: candidate.location,
        resourceRoot: candidate.resourceRoot,
        access: access,
      );
    } catch (_) {
      await access.release();
      rethrow;
    }
  }
}
