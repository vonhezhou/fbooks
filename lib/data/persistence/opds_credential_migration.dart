import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:fbooks/application/opds/opds_credentials.dart';
import 'package:fbooks/application/opds/opds_credentials_repository.dart';
import 'package:fbooks/application/opds/opds_url_credentials.dart';
import 'package:fbooks/application/sources/search_scope_repository.dart';
import 'package:uuid/uuid.dart';

/// 迁移错误不得携带旧来源 ID、SQL 参数或包含密钥的地址。
class OpdsCredentialMigrationException implements Exception {
  const OpdsCredentialMigrationException(this.errorType);
  final String errorType;
  @override
  String toString() => 'OPDS credential migration failed ($errorType)';
}

const _migratedPrefix = 'opds:migrated:';
const _pendingFragment = '__fbooks_opds_migration_pending__';

/// 在书库首次暴露前执行；安全存储中的迁移记录支持在任意提交边界后重启。
Future<void> migrateLegacyOpdsCredentials(
  DatabaseConnectionUser database, {
  required OpdsCredentialsRepository credentials,
  required SearchScopeRepository searchScope,
}) async {
  try {
    await _migrate(database, credentials, searchScope);
  } catch (error, stack) {
    Error.throwWithStackTrace(
      OpdsCredentialMigrationException(error.runtimeType.toString()),
      stack,
    );
  }
}

Future<void> _migrate(
  DatabaseConnectionUser db,
  OpdsCredentialsRepository credentials,
  SearchScopeRepository searchScope,
) async {
  final sources = await db
      .customSelect("SELECT * FROM stored_library_sources WHERE kind = 'opds'")
      .get();
  var needsCompaction = false;
  final pending = <String, OpdsCredentials>{};
  for (final source in sources) {
    final oldId = source.read<String>('id');
    final endpointText = source.readNullable<String>('endpoint');
    final idEndpoint = oldId.startsWith('opds:')
        ? Uri.tryParse(oldId.substring(5))
        : null;
    final endpoint = Uri.tryParse(endpointText ?? '') ?? idEndpoint;
    OpdsUrlCredentials? detected(Uri? uri) =>
        uri != null &&
            const ['http', 'https'].contains(uri.scheme) &&
            uri.hasAuthority
        ? OpdsUrlCredentials.fromEndpoint(uri)
        : null;
    final fromAddress = detected(endpoint);
    final fromId = detected(idEndpoint);
    if (fromAddress == null && fromId == null) {
      if (endpoint?.fragment == _pendingFragment) {
        final saved = await credentials.load(oldId);
        if (saved == null ||
            saved.migrationPreviousIds.isEmpty ||
            saved.migrationEndpoint == null) {
          throw StateError('Credential migration journal unavailable');
        }
        pending[oldId] = saved;
        needsCompaction = true;
      }
      continue;
    }
    final address = endpoint != null && endpoint.hasAuthority
        ? endpoint
        : idEndpoint!;
    final previous = await credentials.load(oldId);
    QueryRow? existingTarget;
    OpdsCredentials? existingCredentials;
    for (final candidate in sources) {
      final id = candidate.read<String>('id');
      if (!id.startsWith(_migratedPrefix)) continue;
      final saved = await credentials.load(id);
      if (saved?.migrationPreviousIds.contains(oldId) == true) {
        existingTarget = candidate;
        existingCredentials = saved;
        break;
      }
    }
    final locations = await db
        .customSelect(
          'SELECT cover_uri AS location FROM stored_publications WHERE source_id = ? '
          'UNION ALL SELECT a.location FROM stored_publication_assets a '
          'JOIN stored_publications p ON p.id = a.publication_id WHERE p.source_id = ? '
          'UNION ALL SELECT a.source_location AS location FROM stored_audio_tracks a '
          'JOIN stored_publications p ON p.id = a.publication_id WHERE p.source_id = ?',
          variables: [Variable(oldId), Variable(oldId), Variable(oldId)],
        )
        .get();
    final primary = existingTarget?.readNullable<String>('endpoint');
    final merged = OpdsUrlCredentials.merge(
      existingCredentials?.url?.origin ?? address.origin,
      [
        ?existingCredentials?.url,
        ?previous?.url,
        ?fromAddress,
        ?fromId,
        for (final location in locations)
          ?detected(
            Uri.tryParse(location.readNullable<String>('location') ?? ''),
          ),
      ],
    );
    var target =
        existingTarget?.read<String>('id') ?? previous?.migrationTargetId;
    // 旧安全记录只供未提交的迁移重用；已完成的来源通过历史身份精确关联。
    if (existingTarget == null &&
        (target == null ||
            !target.startsWith(_migratedPrefix) ||
            sources.any((row) => row.read<String>('id') == target) ||
            pending.containsKey(target))) {
      target = '$_migratedPrefix${const Uuid().v4()}';
    }
    final namespace = target!.substring(_migratedPrefix.length);
    final url = merged.scoped(namespace, preserving: existingCredentials?.url);
    final collectionUrl = url.scoped(namespace);
    String? conceal(String? location) =>
        _concealLocation(url, location, previous: merged);
    final next = OpdsCredentials(
      username: existingCredentials?.username ?? previous?.username ?? '',
      password: existingCredentials?.password ?? previous?.password ?? '',
      url: url,
      migrationPreviousIds: {
        ...?existingCredentials?.migrationPreviousIds,
        oldId,
      }.toList(),
      migrationEndpoint: primary ?? conceal(address.toString()),
    );
    // 先在旧安全记录中记住目标；数据库提交前崩溃也可复用目标，不丢失 Basic 密码。
    await credentials.save(
      oldId,
      OpdsCredentials(
        username: previous?.username ?? '',
        password: previous?.password ?? '',
        url: previous?.url,
        migrationTargetId: target,
        migrationPreviousIds: previous?.migrationPreviousIds ?? const [],
        migrationEndpoint: previous?.migrationEndpoint,
      ),
    );
    await credentials.save(target, next);
    await db.customStatement('PRAGMA secure_delete = ON');
    await db.transaction(() async {
      if (existingTarget == null) {
        await db.customStatement(
          'INSERT INTO stored_library_sources (id,kind,name,endpoint,created_at) VALUES (?,?,?,?,?)',
          [
            target,
            'opds',
            source.read<String>('name'),
            Uri.parse(next.migrationEndpoint!)
                .replace(fragment: _pendingFragment)
                .toString(),
            source.read<int>('created_at'),
          ],
        );
      } else {
        await db.customStatement(
          'UPDATE stored_library_sources SET endpoint = ? WHERE id = ?',
          [
            Uri.parse(next.migrationEndpoint!)
                .replace(fragment: _pendingFragment)
                .toString(),
            target,
          ],
        );
      }
      final books = await db
          .customSelect(
            'SELECT id,cover_uri FROM stored_publications WHERE source_id = ?',
            variables: [Variable(oldId)],
          )
          .get();
      for (final book in books) {
        final id = book.read<String>('id');
        final cover = book.readNullable<String>('cover_uri');
        await db.customStatement(
          'UPDATE stored_publications SET source_id = ?, cover_uri = ? WHERE id = ?',
          [target, conceal(cover), id],
        );
        final assets = await db
            .customSelect(
              'SELECT id,location FROM stored_publication_assets WHERE publication_id = ?',
              variables: [Variable(id)],
            )
            .get();
        for (final asset in assets) {
          final location = asset.read<String>('location');
          final concealed = conceal(location);
          if (location != concealed) {
            await db.customStatement(
              'UPDATE stored_publication_assets SET location = ? WHERE id = ?',
              [concealed, asset.read<String>('id')],
            );
          }
        }
        final tracks = await db
            .customSelect(
              'SELECT id,source_location FROM stored_audio_tracks WHERE publication_id = ?',
              variables: [Variable(id)],
            )
            .get();
        for (final track in tracks) {
          final original = track.readNullable<String>('source_location');
          final concealed = conceal(original);
          if (original != concealed) {
            await db.customStatement(
              'UPDATE stored_audio_tracks SET source_location = ? WHERE id = ?',
              [concealed, track.read<String>('id')],
            );
          }
        }
      }
      final restores = await db
          .customSelect('SELECT id,pending_json FROM stored_backup_restores')
          .get();
      for (final restore in restores) {
        final pending = jsonDecode(restore.read<String>('pending_json')) as Map;
        final settings = pending['settings'] as Map?;
        final ids = settings?['search.source-ids'] as List?;
        if (ids?.contains(oldId) != true) continue;
        settings!['search.source-ids'] = [
          for (final id in ids!) id == oldId ? target : id,
        ];
        await db.customStatement(
          'UPDATE stored_backup_restores SET pending_json = ? WHERE id = ?',
          [jsonEncode(pending), restore.read<String>('id')],
        );
      }
      // 自定义书单也可能采用该来源的远程封面。
      final covers = await db
          .customSelect(
            'SELECT id,cover_uri FROM stored_book_collections WHERE cover_uri IS NOT NULL',
          )
          .get();
      for (final cover in covers) {
        final original = cover.read<String>('cover_uri');
        // 无来源信息的旧占位符不可猜所属账号；原始 URL 可以精确匹配密钥。
        if (original.contains(OpdsUrlCredentials.marker)) continue;
        final concealed = _concealLocation(
          collectionUrl,
          original,
          previous: merged,
        );
        if (original != concealed) {
          await db.customStatement(
            'UPDATE stored_book_collections SET cover_uri = ? WHERE id = ?',
            [concealed, cover.read<String>('id')],
          );
        }
      }
      await db.customStatement(
        'DELETE FROM stored_library_sources WHERE id = ?',
        [oldId],
      );
    });
    needsCompaction = true;
    pending[target] = next;
  }
  if (!needsCompaction) return;
  // 先替换偏好，仍保留安全存储中的旧 ID，失败或中断可在下次启动继续。
  final scope = await searchScope.load();
  if (scope != null) {
    final replacements = {
      for (final entry in pending.entries)
        for (final previous in entry.value.migrationPreviousIds)
          previous: entry.key,
    };
    final migrated = {for (final id in scope) replacements[id] ?? id};
    if (migrated.length != scope.length || !migrated.containsAll(scope)) {
      await searchScope.save(migrated);
    }
  }
  // 事务已提交；清除 freelist/WAL 中旧的认证页，不能只验 SELECT 已看不到密钥。
  await db.customStatement('VACUUM');
  final checkpoint = await db
      .customSelect('PRAGMA wal_checkpoint(TRUNCATE)')
      .getSingle();
  if (checkpoint.read<int>('busy') != 0) {
    throw StateError('Credential checkpoint is busy');
  }
  for (final entry in pending.entries) {
    final saved = entry.value;
    for (final previous in saved.migrationPreviousIds) {
      await credentials.delete(previous);
    }
    // 正常启动无需读取已完成来源的 Keychain，离线书库不依赖认证存储可用。
    await db.customStatement(
      'UPDATE stored_library_sources SET endpoint = ? WHERE id = ?',
      [saved.migrationEndpoint, entry.key],
    );
    await credentials.save(
      entry.key,
      OpdsCredentials(
        username: saved.username,
        password: saved.password,
        url: saved.url,
        migrationPreviousIds: saved.migrationPreviousIds,
      ),
    );
  }
}

String? _concealLocation(
  OpdsUrlCredentials credentials,
  String? location, {
  required OpdsUrlCredentials previous,
}) {
  if (location == null) return null;
  final uri = Uri.tryParse(location);
  if (uri == null || !const ['http', 'https'].contains(uri.scheme)) {
    return location;
  }
  return credentials.conceal(previous.reveal(uri)).toString();
}
