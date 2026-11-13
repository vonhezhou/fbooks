import 'dart:io';

import 'package:fbooks/application/backup/library_backup.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart' show Rect;
import 'package:path/path.dart' as path;
import 'package:share_plus/share_plus.dart';
import 'package:uuid/uuid.dart';

class PlatformBackupFileExchange implements BackupFileExchange {
  @override
  Future<Uri?> pick() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['zip'],
      lockParentWindow: true,
    );
    final file = result?.files.singleOrNull;
    return file?.path == null ? null : File(file!.path!).uri;
  }

  @override
  Future<BackupExportOutcome> export(
    Uri archive, {
    required double x,
    required double y,
    required double width,
    required double height,
  }) async {
    if (Platform.isAndroid || Platform.isIOS) {
      final result = await SharePlus.instance.share(
        ShareParams(
          files: [XFile(archive.toFilePath(), mimeType: 'application/zip')],
          sharePositionOrigin: Rect.fromLTWH(x, y, width, height),
        ),
      );
      return result.status == ShareResultStatus.dismissed
          ? BackupExportOutcome.cancelled
          : BackupExportOutcome.shared;
    }
    final folder = await FilePicker.platform.getDirectoryPath(
      lockParentWindow: true,
    );
    if (folder == null) return BackupExportOutcome.cancelled;
    final id = const Uuid().v4();
    final name =
        '${path.basenameWithoutExtension(archive.toFilePath())}-$id.zip';
    final target = File(path.join(folder, name));
    final temporary = File(path.join(folder, '.$id.part'));
    try {
      final sink = temporary.openWrite();
      try {
        await sink.addStream(File.fromUri(archive).openRead());
      } finally {
        await sink.close();
      }
      await temporary.rename(target.path);
      return BackupExportOutcome.saved;
    } finally {
      if (await temporary.exists()) await temporary.delete();
    }
  }
}
