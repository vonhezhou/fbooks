import 'dart:io';

import 'package:fbooks/application/library/publication_file_actions.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as path;
import 'package:share_plus/share_plus.dart';
import 'package:uuid/uuid.dart';

class PlatformPublicationFileActions implements PublicationFilePlatform {
  PlatformPublicationFileActions({
    String? operatingSystem,
    SharePlus? share,
    Future<String?> Function()? chooseDirectory,
    Future<int> Function(String, List<String>)? run,
    this._channel = const MethodChannel('fbooks/file_actions'),
  }) : _os = operatingSystem ?? Platform.operatingSystem,
       _share = share ?? SharePlus.instance,
       _chooseDirectory =
           chooseDirectory ??
           (() => FilePicker.platform.getDirectoryPath(lockParentWindow: true)),
       _run = run ?? _launch;
  final String _os;
  final SharePlus _share;
  final Future<String?> Function() _chooseDirectory;
  final Future<int> Function(String, List<String>) _run;
  final MethodChannel _channel;
  @override
  bool get canShareFiles =>
      _os == 'macos' || _os == 'windows' || _os == 'android' || _os == 'ios';
  @override
  bool get canReveal => _os == 'macos' || _os == 'windows' || _os == 'linux';
  @override
  bool get canSaveCopy => canReveal;

  static Future<int> _launch(String command, List<String> args) async {
    if (Platform.isWindows) {
      await Process.start(command, args, mode: ProcessStartMode.detached);
      return 0;
    }
    return (await Process.run(command, args)).exitCode;
  }

  @override
  Future<PublicationShareOutcome> share(
    PreparedPublicationExport file, {
    required double x,
    required double y,
    required double width,
    required double height,
  }) async {
    if (!canShareFiles) throw UnsupportedError('File sharing is unavailable');
    if (_os == 'android') {
      // 插件的共享副本会在下次分享前清理；原生 URI 直接指向有独立租期的导出快照。
      final outcome = await _channel.invokeMethod<String>('share', {
        'path': file.location.toFilePath(),
        'mimeType': file.mimeType,
      });
      return switch (outcome) {
        'selected' => PublicationShareOutcome.selected,
        'cancelled' => PublicationShareOutcome.cancelled,
        _ => PublicationShareOutcome.unknown,
      };
    }
    final result = await _share.share(
      ShareParams(
        files: [XFile(file.location.toFilePath(), mimeType: file.mimeType)],
        sharePositionOrigin: Rect.fromLTWH(x, y, width, height),
      ),
    );
    return switch (result.status) {
      ShareResultStatus.success => PublicationShareOutcome.selected,
      ShareResultStatus.dismissed => PublicationShareOutcome.cancelled,
      ShareResultStatus.unavailable => PublicationShareOutcome.unknown,
    };
  }

  @override
  Future<bool> saveCopy(PreparedPublicationExport file) async {
    if (!canSaveCopy) throw UnsupportedError('Use the system share sheet');
    final directory = await _chooseDirectory();
    if (directory == null) return false;
    final id = const Uuid().v4();
    final name =
        '${path.basenameWithoutExtension(file.fileName)}-$id${path.extension(file.fileName)}';
    final target = File(path.join(directory, name));
    final partial = File(path.join(directory, '.$id.part'));
    try {
      final sink = partial.openWrite();
      try {
        await sink.addStream(File.fromUri(file.location).openRead());
        await sink.flush();
      } finally {
        await sink.close();
      }
      await partial.rename(target.path);
      return true;
    } finally {
      if (await partial.exists()) await partial.delete();
    }
  }

  @override
  Future<void> reveal(Uri location) async {
    if (!canReveal) {
      throw UnsupportedError('File manager reveal is unavailable');
    }
    if (location.scheme != 'file' || !await File.fromUri(location).exists()) {
      throw const FileSystemException('Local file is missing');
    }
    if (_os == 'macos') {
      await _channel.invokeMethod<void>('reveal', location.toString());
      return;
    }
    final status = _os == 'windows'
        ? await _run('explorer.exe', ['/select,', location.toFilePath()])
        : await _run('dbus-send', [
            '--session',
            '--print-reply',
            '--dest=org.freedesktop.FileManager1',
            '--type=method_call',
            '/org/freedesktop/FileManager1',
            'org.freedesktop.FileManager1.ShowItems',
            'array:string:${location.toString().replaceAll(',', '%2C')}',
            'string:',
          ]);
    if (status != 0) {
      throw const FileSystemException(
        'The file manager could not select this file',
      );
    }
  }
}
