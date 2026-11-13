import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive_io.dart';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as path;

const backupFormatVersion = 1;
const maxBackupManifestBytes = 64 * 1024 * 1024;

Future<Map<String, dynamic>> writeBackupArchive(
  Map<String, dynamic> snapshot,
  Map<String, String> files,
  String output,
) => Isolate.run(() => _write(snapshot, files, output));
Future<Map<String, dynamic>> unpackBackupArchive(String input, String root) =>
    Isolate.run(() => _unpack(input, root));

Future<void> verifyBackupPayloads(
  Map<String, dynamic> manifest,
  String root, {
  Map<String, String> copies = const {},
}) => Isolate.run(() async {
  for (final copy in copies.entries) {
    final file = File(copy.key);
    final size = (manifest['files'] as Map)[copy.value]['size'];
    if (!await file.exists() ||
        await file.length() != size ||
        await _hash(file) != copy.value) {
      throw const FormatException('Prepared backup copy changed');
    }
  }
  for (final entry in (manifest['files'] as Map).entries) {
    final info = entry.value as Map;
    final file = File(
      path.join(
        root,
        'data',
        entry.key as String,
        backupFileName(info['name'] as String),
      ),
    );
    if (!await file.exists() ||
        await file.length() != info['size'] ||
        await _hash(file) != entry.key) {
      throw const FormatException('Prepared backup payload changed');
    }
  }
});

String backupFileName(String name) {
  var safe = String.fromCharCodes(name.runes.take(80))
      .replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1f]'), '_')
      .replaceAll(RegExp(r'[. ]+$'), '');
  if (safe.isEmpty ||
      RegExp(
        r'^(con|prn|aux|nul|com[1-9]|lpt[1-9])(\..*)?$',
        caseSensitive: false,
      ).hasMatch(safe)) {
    safe = 'file_$safe';
  }
  return safe;
}

Future<String> _hash(File file) async =>
    (await sha256.bind(file.openRead()).first).toString();

Future<Map<String, dynamic>> _write(
  Map<String, dynamic> snapshot,
  Map<String, String> files,
  String output,
) async {
  final encoder = ZipFileEncoder()..create(output);
  final entries = <String, Map<String, Object>>{};
  final uris = <String, String>{};
  try {
    for (final entry in files.entries) {
      final file = File(entry.value);
      final before = await file.stat();
      final digest = await _hash(file);
      if (!entries.containsKey(digest)) {
        await encoder.addFile(file, 'files/$digest');
        entries[digest] = {
          'size': before.size,
          'name': backupFileName(path.basename(file.path)),
        };
      }
      final after = await file.stat();
      if (before.size != after.size || before.modified != after.modified) {
        throw StateError('A source file changed during backup');
      }
      uris[entry.key] = digest;
    }
    final manifest = {
      ...snapshot,
      'version': backupFormatVersion,
      'files': entries,
      'uris': uris,
    };
    final bytes = utf8.encode(jsonEncode(manifest));
    if (bytes.length > maxBackupManifestBytes) {
      throw StateError('Backup manifest exceeds 64 MiB');
    }
    encoder.addArchiveFile(ArchiveFile('manifest.json', bytes.length, bytes));
    await encoder.close();
    return manifest;
  } catch (_) {
    await encoder.close();
    if (await File(output).exists()) await File(output).delete();
    rethrow;
  }
}

Future<Map<String, dynamic>> _unpack(String input, String root) async {
  final stream = InputFileStream(input);
  try {
    final decoder = ZipDecoder();
    final archive = decoder.decodeStream(stream);
    if (decoder.directory.fileHeaders
            .map((header) => header.filename)
            .toSet()
            .length !=
        decoder.directory.fileHeaders.length) {
      throw const FormatException('Duplicate ZIP entry');
    }
    final names = <String>{};
    for (final file in archive) {
      if (!file.isFile ||
          file.isSymbolicLink ||
          !names.add(file.name) ||
          !(file.name == 'manifest.json' ||
              RegExp(r'^files/[0-9a-f]{64}$').hasMatch(file.name))) {
        throw const FormatException('Invalid backup ZIP entry');
      }
    }
    final header = archive.findFile('manifest.json');
    if (header == null || header.size > maxBackupManifestBytes) {
      throw const FormatException('Backup manifest missing or too large');
    }
    final manifest = Map<String, dynamic>.from(
      jsonDecode(utf8.decode(header.content)) as Map,
    );
    if (manifest['version'] != backupFormatVersion) {
      throw const FormatException('Unsupported backup version');
    }
    final files = Map<String, dynamic>.from(manifest['files'] as Map);
    if (names.length != files.length + 1) {
      throw const FormatException('Unexpected backup payloads');
    }
    for (final entry in files.entries) {
      if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(entry.key)) {
        throw const FormatException('Invalid payload hash');
      }
      final info = Map<String, dynamic>.from(entry.value as Map);
      final file = archive.findFile('files/${entry.key}');
      if (file == null ||
          info['size'] is! int ||
          info['size'] != file.size ||
          info['name'] is! String) {
        throw const FormatException('Backup size mismatch');
      }
      final target = File(
        path.join(
          root,
          'data',
          entry.key,
          backupFileName(info['name'] as String),
        ),
      );
      await target.parent.create(recursive: true);
      final output = OutputFileStream(target.path);
      try {
        file.writeContent(output);
      } finally {
        await output.close();
      }
      if (await target.length() != info['size'] ||
          await _hash(target) != entry.key) {
        throw const FormatException('Backup checksum mismatch');
      }
    }
    final uris = Map<String, dynamic>.from(manifest['uris'] as Map);
    if (uris.values.any((value) => !files.containsKey(value))) {
      throw const FormatException('Missing backup payload reference');
    }
    return manifest;
  } finally {
    await stream.close();
  }
}
