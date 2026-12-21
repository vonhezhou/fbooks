import 'dart:io';

import 'package:fbooks/application/reader/epub_original.dart';
import 'package:video_player/video_player.dart';

/// 原生解码器只接收应用生成的文件名。每次播放独占目录，退出后再删除。
class EpubMediaController extends VideoPlayerController {
  EpubMediaController._(super.file) : _directory = file.parent, super.file();

  final Directory _directory;

  static Future<VideoPlayerController> prepare(OriginalResource data) async {
    final extension = switch (data.mimeType) {
      'video/mp4' => 'mp4',
      'audio/mp4' => 'm4a',
      'audio/mpeg' => 'mp3',
      _ => throw const FormatException('Unsupported media'),
    };
    final dir = await Directory.systemTemp.createTemp('fbooks-media-');
    try {
      final file = File('${dir.path}/clip.$extension');
      await file.writeAsBytes(data.bytes);
      return EpubMediaController._(file);
    } catch (_) {
      await dir.delete(recursive: true);
      rethrow;
    }
  }

  @override
  Future<void> dispose() async {
    try {
      await super.dispose();
    } finally {
      if (await _directory.exists()) await _directory.delete(recursive: true);
    }
  }
}
