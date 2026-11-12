import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:fbooks/domain/reading/reader_font.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

typedef RegisterReaderFont = Future<void> Function(
  String family,
  Uint8List bytes,
);

class LocalReaderFontRepository implements ReaderFontRepository {
  LocalReaderFontRepository({
    Future<Directory> Function()? directory,
    RegisterReaderFont? register,
    this.picker,
  }) : _directory = directory ?? _defaultDirectory,
       _register = register ?? _registerFont;

  final Future<Directory> Function() _directory;
  final RegisterReaderFont _register;
  final FilePicker? picker;
  final _registered = <String, Future<void>>{};

  static const maxBytes = 40 * 1024 * 1024;

  static Future<Directory> _defaultDirectory() async => Directory(
    path.join((await getApplicationSupportDirectory()).path, 'fbooks', 'fonts'),
  );

  static Future<void> _registerFont(String family, Uint8List bytes) async {
    final loader = FontLoader(family)
      ..addFont(Future.value(ByteData.sublistView(bytes)));
    await loader.load();
  }

  Future<void> _loadFont(String id, Uint8List bytes) async {
    try {
      await (_registered[id] ??= _register('FbooksFont_$id', bytes));
    } catch (_) {
      _registered.remove(id);
      rethrow;
    }
  }

  @override
  Future<List<ReaderFont>> load() async {
    final fonts = <ReaderFont>[
      const ReaderFont(id: '', name: '', family: null),
      ReaderFont(
        id: 'serif',
        name: '',
        family: switch (defaultTargetPlatform) {
          TargetPlatform.macOS => 'Times',
          TargetPlatform.iOS => 'Times New Roman',
          TargetPlatform.windows => 'Georgia',
          TargetPlatform.android => 'Noto Serif',
          _ => 'serif',
        },
      ),
      ReaderFont(
        id: 'mono',
        name: '',
        family: switch (defaultTargetPlatform) {
          TargetPlatform.macOS || TargetPlatform.iOS => 'Menlo',
          TargetPlatform.windows => 'Consolas',
          _ => 'monospace',
        },
      ),
    ];
    final root = await _directory();
    if (!await root.exists()) return fonts;
    final directories = await root
        .list()
        .where((entry) => entry is Directory)
        .toList();
    directories.sort((a, b) => a.path.compareTo(b.path));
    for (final directory in directories) {
      final id = path.basename(directory.path);
      if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(id)) continue;
      var name = id.substring(0, 8);
      var available = false;
      try {
        name = jsonDecode(
          await File(path.join(directory.path, 'name.json')).readAsString(),
        ) as String;
        final file = File(path.join(directory.path, 'font.bin'));
        if (await file.length() > maxBytes) {
          throw const FormatException('Font is too large');
        }
        final bytes = await file.readAsBytes();
        validateFont(bytes);
        if (sha256.convert(bytes).toString() != id) {
          throw const FormatException('Font content changed');
        }
        await _loadFont(id, bytes);
        available = true;
      } catch (_) {
        // 保留不可用字体的身份，已有偏好可降级并在管理界面提示。
      }
      fonts.add(
        ReaderFont(
          id: id,
          name: name,
          family: available ? 'FbooksFont_$id' : null,
          available: available,
        ),
      );
    }
    return fonts;
  }

  @override
  Future<ReaderFont?> pickAndImport() async {
    final result = await (picker ?? FilePicker.platform).pickFiles(
      type: FileType.custom,
      allowedExtensions: ['ttf', 'otf'],
    );
    final selected = result?.files.singleOrNull;
    if (selected == null) return null;
    final bytes =
        selected.bytes ??
        (selected.path == null ? null : await _readSelected(selected.path!));
    if (bytes == null) throw const FormatException('Font file is unavailable');
    return importBytes(selected.name, bytes);
  }

  Future<Uint8List> _readSelected(String filePath) async {
    final file = File(filePath);
    if (await file.length() > maxBytes) {
      throw const FormatException('Font exceeds 40 MiB');
    }
    return file.readAsBytes();
  }

  Future<ReaderFont> importBytes(String name, Uint8List bytes) async {
    validateFont(bytes);
    final id = sha256.convert(bytes).toString();
    await _loadFont(id, bytes);
    final root = await _directory();
    await root.create(recursive: true);
    final target = Directory(path.join(root.path, id));
    if (!await target.exists()) {
      final temporary = Directory(
        path.join(root.path, '.${const Uuid().v4()}.part'),
      );
      await temporary.create();
      try {
        await File(path.join(temporary.path, 'font.bin'))
            .writeAsBytes(bytes, flush: true);
        await File(path.join(temporary.path, 'name.json'))
            .writeAsString(jsonEncode(name), flush: true);
        try {
          await temporary.rename(target.path);
        } on FileSystemException {
          if (!await target.exists()) rethrow;
        }
      } finally {
        if (await temporary.exists()) await temporary.delete(recursive: true);
      }
    } else {
      // 同内容重复导入也能修复外部损坏或缺失的托管文件。
      final temporary = File(
        path.join(target.path, '.${const Uuid().v4()}.part'),
      );
      try {
        await temporary.writeAsBytes(bytes, flush: true);
        await temporary.rename(path.join(target.path, 'font.bin'));
        await temporary.writeAsString(jsonEncode(name), flush: true);
        await temporary.rename(path.join(target.path, 'name.json'));
      } finally {
        if (await temporary.exists()) await temporary.delete();
      }
    }
    return ReaderFont(id: id, name: name, family: 'FbooksFont_$id');
  }
}

void validateFont(Uint8List bytes) {
  if (bytes.length < 12 || bytes.length > LocalReaderFontRepository.maxBytes) {
    throw const FormatException('Invalid font size (maximum 40 MiB)');
  }
  final data = ByteData.sublistView(bytes);
  final signature = data.getUint32(0);
  if (signature != 0x00010000 && signature != 0x4f54544f) {
    throw const FormatException(
      'Only TrueType and OpenType fonts are supported',
    );
  }
  final count = data.getUint16(4);
  if (count == 0 || 12 + count * 16 > bytes.length) {
    throw const FormatException('Invalid font directory');
  }
  final tags = <String>{};
  for (var index = 0; index < count; index++) {
    final start = 12 + index * 16;
    final tag = String.fromCharCodes(bytes.sublist(start, start + 4));
    final offset = data.getUint32(start + 8);
    final length = data.getUint32(start + 12);
    if (!tags.add(tag) ||
        offset < 12 + count * 16 ||
        length == 0 ||
        offset + length > bytes.length) {
      throw const FormatException('Invalid font table');
    }
  }
  if (!tags.containsAll(['head', 'maxp', 'cmap', 'name']) ||
      !(tags.contains('glyf') && tags.contains('loca') ||
          tags.contains('CFF ') ||
          tags.contains('CFF2'))) {
    throw const FormatException('Missing font tables');
  }
}
