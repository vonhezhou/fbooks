import 'dart:io';

import 'package:fbooks/application/backup/library_backup.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:logging/logging.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:uuid/uuid.dart';

class PlatformBackupFileExchange implements BackupFileExchange {
  PlatformBackupFileExchange({
    String? operatingSystem,
    Future<Directory> Function()? shareDirectory,
    DateTime Function()? now,
    this._channel = const MethodChannel('fbooks/file_actions'),
  }) : _os = operatingSystem ?? Platform.operatingSystem,
       _shareDirectory = shareDirectory ?? _defaultShareDirectory,
       _now = now ?? DateTime.now;

  final String _os;
  final Future<Directory> Function() _shareDirectory;
  final DateTime Function() _now;
  final MethodChannel _channel;
  final _activeShares = <String>{};
  static final _logger = Logger('backup.file_exchange');

  static Future<Directory> _defaultShareDirectory() async => Directory(
    path.join((await getTemporaryDirectory()).path, 'fbooks-backup-share'),
  );

  Future<void> _pruneShares(Directory root) async {
    await for (final entry in root.list(followLinks: false)) {
      if (entry is! Directory ||
          _activeShares.contains(entry.path) ||
          !path.basename(entry.path).startsWith('request-')) {
        continue;
      }
      try {
        final marker = File(path.join(entry.path, 'created.txt'));
        if (await FileSystemEntity.type(marker.path, followLinks: false) !=
            FileSystemEntityType.file) {
          continue;
        }
        final created = DateTime.tryParse(await marker.readAsString());
        if (created != null &&
            _now().difference(created) > const Duration(days: 7)) {
          await entry.delete(recursive: true);
        }
      } on FileSystemException catch (error) {
        _logger.warning('Backup share cleanup failed: ${error.runtimeType}.');
      }
    }
  }

  Future<BackupExportOutcome> _shareAndroid(Uri archive) async {
    final root = await _shareDirectory();
    await root.create(recursive: true);
    await _pruneShares(root);
    final request = await root.createTemp('request-');
    _activeShares.add(request.path);
    var retain = false;
    try {
      await File(path.join(request.path, 'created.txt'))
          .writeAsString(_now().toUtc().toIso8601String());
      final snapshot = await File.fromUri(archive)
          .copy(path.join(request.path, 'backup.zip'));
      // 业务原暂存仍按原流程删除；系统 URI 的独立快照保留给异步接收方。
      final outcome = await _channel.invokeMethod<String>('share', {
        'path': snapshot.path,
        'mimeType': 'application/zip',
      });
      retain = outcome != 'cancelled';
      return retain
          ? BackupExportOutcome.shared
          : BackupExportOutcome.cancelled;
    } finally {
      _activeShares.remove(request.path);
      if (!retain) await request.delete(recursive: true);
    }
  }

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
    if (_os == 'android') return _shareAndroid(archive);
    if (_os == 'ios') {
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
