import 'dart:io';
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:path/path.dart' as path;

final _oldManagedPath = RegExp(
  r'^.+/Containers/Data/Application/'
  r'[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}'
  r'/Library/Application Support/fbooks/(.+)$',
);

/// iOS 可在更新安装时移动整个容器；在备份恢复和书库读取前修复自有文件引用。
///
/// 仅接受旧 iOS 沙盒中的自有目录，旧文件已不存在且新位置确有普通文件才迁移。
/// 不复制或删除文件，不改导入来源、内容修订、批注或播放时钟。
Future<void> relocateIosManagedAssets(
  DatabaseConnectionUser database,
  Directory root,
) async {
  if (!await root.exists()) return;
  final canonicalRoot = await root.resolveSymbolicLinks();
  final locations = <String, String?>{};
  Future<String?> relocated(String? value) async {
    if (value == null) return null;
    if (locations.containsKey(value)) return locations[value];
    return locations[value] = await _relocatedLocation(
      value,
      root,
      canonicalRoot,
    );
  }

  await database.transaction(() async {
    final assets = await database
        .customSelect(
          'SELECT id, kind, location FROM stored_publication_assets',
        )
        .get();
    for (final row in assets) {
      final kind = PublicationAssetKind.values.byName(row.read<String>('kind'));
      if (!kind.isManagedByFbooks && kind != PublicationAssetKind.localFile) {
        continue;
      }
      final previous = row.read<String>('location');
      final next = await relocated(previous);
      if (next == null) continue;
      await database.customUpdate(
        'UPDATE stored_publication_assets SET location = ? WHERE id = ? AND location = ?',
        variables: [
          Variable(next),
          Variable(row.read<String>('id')),
          Variable(previous),
        ],
      );
    }
    final versionTable = await database
        .customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'stored_publication_versions'",
        )
        .get();
    if (versionTable.isNotEmpty) {
      final versions = await database
          .customSelect(
            'SELECT id, location FROM stored_publication_versions WHERE location IS NOT NULL',
          )
          .get();
      for (final row in versions) {
        final previous = row.read<String>('location');
        final next = await relocated(previous);
        if (next == null) continue;
        await database.customUpdate(
          'UPDATE stored_publication_versions SET location = ? WHERE id = ? AND location = ?',
          variables: [
            Variable(next),
            Variable(row.read<String>('id')),
            Variable(previous),
          ],
        );
      }
      final operations = await database
          .customSelect(
            "SELECT id, payload_json FROM stored_publication_version_operations WHERE state IN ('prepared', 'cleanup')",
          )
          .get();
      for (final operation in operations) {
        final original = operation.read<String>('payload_json');
        Map<String, dynamic> payload;
        try {
          payload = Map<String, dynamic>.from(jsonDecode(original) as Map);
        } on Object {
          // 未知／损坏的日志原文保留，不猜测或执行其中的文件动作。
          continue;
        }
        var changed = false;
        for (final key in [
          'location',
          'duplicateManagedLocation',
          'unavailableLocation',
          'previousLocation',
        ]) {
          final previous = payload[key];
          if (previous is! String) continue;
          var next = await relocated(previous);
          if (next == null && key == 'location') {
            final part = await relocated('$previous.part');
            if (part != null) {
              next = part.substring(0, part.length - '.part'.length);
            }
          }
          if (next == null) continue;
          payload[key] = next;
          changed = true;
        }
        if (changed) {
          await database.customUpdate(
            'UPDATE stored_publication_version_operations SET payload_json = ? WHERE id = ? AND payload_json = ?',
            variables: [
              Variable(jsonEncode(payload)),
              Variable(operation.read<String>('id')),
              Variable(original),
            ],
          );
        }
      }
    }
    for (final table in ['stored_publications', 'stored_book_collections']) {
      final rows = await database
          .customSelect(
            'SELECT id, cover_uri FROM $table WHERE cover_uri IS NOT NULL',
          )
          .get();
      for (final row in rows) {
        final previous = row.read<String>('cover_uri');
        final next = await relocated(previous);
        if (next == null) continue;
        await database.customUpdate(
          'UPDATE $table SET cover_uri = ? WHERE id = ? AND cover_uri = ?',
          variables: [
            Variable(next),
            Variable(row.read<String>('id')),
            Variable(previous),
          ],
        );
      }
    }
  });
}

Future<String?> _relocatedLocation(
  String value,
  Directory root,
  String canonicalRoot,
) async {
  final uri = Uri.tryParse(value);
  if (uri == null ||
      uri.scheme != 'file' ||
      uri.hasAuthority && uri.host.isNotEmpty ||
      uri.hasQuery ||
      uri.hasFragment) {
    return null;
  }
  final previous = uri.toFilePath();
  final match = _oldManagedPath.firstMatch(previous);
  if (match == null || path.normalize(previous) != previous) return null;
  final relative = match[1]!;
  if (!{'library', 'backup-restores'}.contains(path.split(relative).first)) {
    return null;
  }
  final target = File(path.join(root.path, relative));
  if (target.uri == uri || !path.isWithin(root.path, target.path)) return null;
  if (await FileSystemEntity.type(previous, followLinks: false) !=
          FileSystemEntityType.notFound ||
      await FileSystemEntity.type(target.path, followLinks: false) !=
          FileSystemEntityType.file) {
    return null;
  }
  if (!path.isWithin(canonicalRoot, await target.resolveSymbolicLinks())) {
    return null;
  }
  return target.uri.toString();
}
