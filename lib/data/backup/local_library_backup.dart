import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart' show Value, Variable;
import 'package:fbooks/application/backup/library_backup.dart';
import 'package:fbooks/data/backup/backup_archive.dart';
import 'package:fbooks/data/backup/backup_preferences.dart';
import 'package:fbooks/data/backup/backup_tables.dart';
import 'package:fbooks/data/fonts/font_validation.dart';
import 'package:fbooks/data/fonts/local_reader_font_repository.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/data/statistics/drift_reading_statistics_repository.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import 'package:logging/logging.dart';

final _logger = Logger('backup');

class _PreparedRestore {
  _PreparedRestore(this.manifest);
  final Map<String, dynamic> manifest;
  final locations = <(String, String), String>{};
  final copies = <String, String>{};
}

class LocalLibraryBackup implements LibraryBackup {
  LocalLibraryBackup(
    this.database, {
    Future<Directory> Function()? root,
    Future<SharedPreferences> Function()? preferences,
    Future<Directory> Function()? temporary,
  }) : _root = root ?? _defaultRoot,
       _preferences = preferences ?? SharedPreferences.getInstance,
       _temporary = temporary ?? getTemporaryDirectory;
  final LocalDatabase database;
  final Future<Directory> Function() _root;
  final Future<SharedPreferences> Function() _preferences;
  final Future<Directory> Function() _temporary;
  final _plans = <String, _PreparedRestore>{};
  final _exports = <String>{};
  bool _busy = false;

  static Future<Directory> _defaultRoot() async => Directory(
    path.join((await getApplicationSupportDirectory()).path, 'fbooks'),
  );

  Future<T> _exclusive<T>(Future<T> Function() work) async {
    if (_busy) throw StateError('A backup operation is already running');
    _busy = true;
    try {
      return await work();
    } finally {
      _busy = false;
    }
  }

  @override
  Future<Uri> create({required bool includeBooks}) => _exclusive(() async {
    final tables = backupTables(database);
    final snapshot = await database.transaction(
      () async => {
        for (final table in tables) table.name: await table.read(database),
      },
    );
    final preferences = await _preferences();
    await preferences.reload();
    final root = await _root();
    final output = Directory(
      path.join(
        (await _temporary()).path,
        'fbooks-backup-exports',
        const Uuid().v4(),
      ),
    );
    await output.create(recursive: true);
    final files = <String, String>{};
    final missing = <String>{};
    Future<void> collect(String? value, {bool include = true}) async {
      if (value == null) return;
      final uri = Uri.tryParse(value);
      if (uri?.scheme != 'file') return;
      final file = File.fromUri(uri!);
      if (include && await file.exists()) {
        files[value] = file.path;
        missing.remove(value);
      } else {
        missing.add(value);
      }
    }

    try {
      for (final asset in snapshot['stored_publication_assets']!) {
        final kind = PublicationAssetKind.values.byName(
          asset['kind'] as String,
        );
        if (kind.isReadableLocalFile || kind.isManagedByFbooks) {
          await collect(
            asset['location'] as String,
            include: includeBooks || kind == PublicationAssetKind.coverImage,
          );
        }
      }
      for (final version in snapshot['stored_publication_versions']!) {
        await collect(version['location'] as String?, include: includeBooks);
      }
      for (final table in ['stored_publications', 'stored_book_collections']) {
        for (final row in snapshot[table]!) {
          await collect(row['coverUri'] as String?);
        }
      }
      final fonts = <Map<String, String>>[];
      final fontRoot = Directory(path.join(root.path, 'fonts'));
      if (await fontRoot.exists()) {
        await for (final entity in fontRoot.list(followLinks: false)) {
          final id = path.basename(entity.path);
          if (entity is! Directory || !RegExp(r'^[a-f0-9]{64}$').hasMatch(id)) {
            continue;
          }
          final font = File(path.join(entity.path, 'font.bin'));
          try {
            if (await font.length() > maxReaderFontBytes) {
              throw const FormatException('Invalid font size');
            }
            final bytes = await font.readAsBytes();
            validateFont(bytes);
            if (sha256.convert(bytes).toString() != id) {
              throw const FormatException('Invalid font hash');
            }
            final name = jsonDecode(
              await File(path.join(entity.path, 'name.json')).readAsString(),
            ) as String;
            final uri = 'font:$id';
            files[uri] = font.path;
            fonts.add({'id': id, 'name': name, 'uri': uri});
          } catch (_) {
            missing.add('font:$id');
          }
        }
      }
      final file = File(
        path.join(
          output.path,
          'fbooks-backup-${DateTime.now().toUtc().toIso8601String().replaceAll(':', '-')}.zip',
        ),
      );
      await writeBackupArchive(
        {
          'app': 'fbooks',
          'schema': database.schemaVersion,
          'createdAt': DateTime.now().toUtc().toIso8601String(),
          'tables': snapshot,
          'settings': readBackupPreferences(preferences),
          'fonts': fonts,
          'missingFiles': missing.length,
        },
        files,
        file.path,
      );
      _exports.add(file.uri.toString());
      return file.uri;
    } catch (_) {
      await output.delete(recursive: true);
      rethrow;
    }
  });

  @override
  Future<BackupRestorePlan> inspect(Uri archive) => _exclusive(() async {
    final root = await _root();
    final id = const Uuid().v4();
    final directory = Directory(path.join(root.path, 'backup-restores', id));
    await directory.create(recursive: true);
    try {
      final manifest = await unpackBackupArchive(
        archive.toFilePath(),
        directory.path,
      );
      manifest['tables'] = validateBackupTables(
        manifest,
        backupTables(database),
        database.schemaVersion,
      );
      manifest['settings'] = validateBackupPreferences(
        Map<String, Object?>.from(manifest['settings'] as Map),
      );
      for (final row in manifest['fonts'] as List) {
        final font = Map<String, dynamic>.from(row as Map);
        final digest = (manifest['uris'] as Map)[font['uri']];
        if (font['id'] != digest || font['name'] is! String) {
          throw const FormatException('Invalid backup font');
        }
        final file = _payload(directory, manifest, digest as String);
        if (await file.length() > maxReaderFontBytes) {
          throw const FormatException('Invalid font size');
        }
        validateFont(await file.readAsBytes());
      }
      final prepared = _PreparedRestore(manifest);
      await _prepareCopies(prepared, directory);
      _plans[id] = prepared;
      final tables = manifest['tables'] as Map;
      final files = manifest['files'] as Map;
      return BackupRestorePlan(
        id: id,
        summary: BackupSummary(
          publications: (tables['stored_publications'] as List).length,
          annotations: (tables['stored_reading_annotations'] as List).length,
          bookmarks: (tables['stored_reading_bookmarks'] as List).length,
          files: files.length,
          missingFiles: manifest['missingFiles'] as int,
          bytes: files.values.fold<int>(
            0,
            (total, value) => total + (value['size'] as int),
          ),
        ),
      );
    } catch (_) {
      await directory.delete(recursive: true);
      rethrow;
    }
  });

  File _payload(
    Directory directory,
    Map<String, dynamic> manifest,
    String hash,
  ) => File(
    path.join(
      directory.path,
      'data',
      hash,
      backupFileName((manifest['files'] as Map)[hash]['name'] as String),
    ),
  );

  Future<void> _prepareCopies(
    _PreparedRestore prepared,
    Directory directory,
  ) async {
    final manifest = prepared.manifest;
    Future<void> copy(
      String owner,
      String? original, {
      String? versionId,
    }) async {
      if (original == null ||
          Uri.tryParse(original)?.scheme != 'file' ||
          prepared.locations.containsKey((owner, original))) {
        return;
      }
      final digest = (manifest['uris'] as Map)[original];
      if (digest is! String) return;
      final target = File(
        versionId == null
            ? path.join(
                directory.path,
                'library',
                const Uuid().v4(),
                backupFileName(path.basename(Uri.parse(original).path)),
              )
            : path.join(
                directory.path,
                'versions',
                versionId,
                'source${path.extension(Uri.parse(original).path)}',
              ),
      );
      await target.parent.create(recursive: true);
      await _payload(directory, manifest, digest).copy(target.path);
      prepared.locations[(owner, original)] = target.uri.toString();
      prepared.copies[target.path] = digest;
    }

    final tables = manifest['tables'] as Map;
    for (final row in tables['stored_publication_versions'] as List) {
      final id = row['id'] as String;
      if (!RegExp(r'^[A-Za-z0-9-]{1,80}$').hasMatch(id)) {
        throw const FormatException('Invalid version ID');
      }
      await copy(
        'book:${row['publicationId']}',
        row['location'] as String?,
        versionId: id,
      );
      final digest = (manifest['uris'] as Map)[row['location']];
      if (digest != null &&
          (digest != row['sourceSha256'] ||
              (manifest['files'] as Map)[digest]['size'] !=
                  row['byteLength'])) {
        throw const FormatException(
          'Backup version original does not match its recorded identity',
        );
      }
    }
    for (final row in tables['stored_publication_assets'] as List) {
      final kind = PublicationAssetKind.values.byName(row['kind'] as String);
      if (kind.isReadableLocalFile || kind.isManagedByFbooks) {
        await copy('book:${row['publicationId']}', row['location'] as String);
      }
    }
    for (final row in tables['stored_publications'] as List) {
      await copy('book:${row['id']}', row['coverUri'] as String?);
    }
    for (final row in tables['stored_book_collections'] as List) {
      await copy('collection:${row['id']}', row['coverUri'] as String?);
    }
  }

  String? _location(
    String owner,
    String? original,
    Directory directory,
    _PreparedRestore prepared,
  ) {
    if (original == null || Uri.tryParse(original)?.scheme != 'file') {
      return original;
    }
    final existing = prepared.locations[(owner, original)];
    if (existing != null) return existing;
    final hint = sha256.convert(utf8.encode(original)).toString();
    return File(path.join(directory.path, 'missing', hint)).uri.toString();
  }

  @override
  Future<BackupRestoreResult> restore(String planId) => _exclusive(
    () => database.restoreWithPreparedSources(() async {
      final prepared = _plans[planId];
      if (prepared == null) throw StateError('Backup plan no longer exists');
      final manifest = prepared.manifest;
      final root = await _root();
      final directory = Directory(
        path.join(root.path, 'backup-restores', planId),
      );
      await verifyBackupPayloads(
        manifest,
        directory.path,
        copies: prepared.copies,
      );
      final definitions = backupTables(database);
      final input =
          manifest['tables'] as Map<String, List<Map<String, dynamic>>>;
      final preferences = await _preferences();
      await preferences.reload();
      var added = 0;
      var kept = 0;
      await database.transaction(() async {
        final existingSources = {
          for (final row in await definitions[0].read(database)) row['id']: row,
        };
        final existingBooks = (await definitions[1].read(database))
            .map((row) => row['id'] as String)
            .toSet();
        final sources = <String, String>{};
        for (final row in input['stored_library_sources']!) {
          final id = row['id'] as String;
          final local = existingSources[id];
          final conflict =
              local != null &&
              (local['kind'] != row['kind'] ||
                  local['endpoint'] != row['endpoint'] ||
                  local['pluginManifest'] != row['pluginManifest']);
          final identity = sha256
              .convert(
                utf8.encode(
                  jsonEncode([
                    id,
                    row['kind'],
                    row['endpoint'],
                    if (row['pluginManifest'] != null) row['pluginManifest'],
                  ]),
                ),
              )
              .toString();
          final target = conflict ? 'restored-$identity' : id;
          final matching = existingSources[target];
          if (matching != null &&
              (matching['kind'] != row['kind'] ||
                  matching['endpoint'] != row['endpoint'] ||
                  matching['pluginManifest'] != row['pluginManifest'])) {
            throw const FormatException('Backup source identity conflict');
          }
          sources[id] = target;
          await definitions[0].insert(database, {...row, 'id': target});
        }
        final newBooks = <String>{};
        for (final row in input['stored_publications']!) {
          final id = row['id'] as String;
          if (existingBooks.contains(id)) {
            kept++;
            continue;
          }
          await definitions[1].insert(database, {
            ...row,
            'sourceId': sources[row['sourceId']],
            'coverUri': _location(
              'book:$id',
              row['coverUri'] as String?,
              directory,
              prepared,
            ),
          });
          newBooks.add(id);
          added++;
        }
        final statisticsGeneration = await DriftReadingStatisticsRepository(
          database,
        ).generation();
        for (final definition in definitions.skip(2)) {
          for (final row in input[definition.name]!) {
            final data = Map<String, dynamic>.from(row);
            if (publicationVersionBackupTables.contains(definition.name)) {
              if (!newBooks.contains(row['publicationId'])) continue;
              if (definition.keys.length == 1 &&
                  definition.keys.single == 'id') {
                final local = await database
                    .customSelect(
                      'SELECT id FROM ${definition.name} WHERE id = ?',
                      variables: [Variable(row['id'] as String)],
                    )
                    .getSingleOrNull();
                if (local != null) {
                  throw const FormatException(
                    'Backup version identity conflict',
                  );
                }
              }
              if (definition.name == 'stored_publication_versions') {
                data['location'] =
                    prepared.locations[(
                      'book:${row['publicationId']}',
                      row['location'],
                    )];
              }
              // 恢复历史操作不重放原设备上未完成的文件删除或发布。
              if (definition.name == 'stored_publication_version_operations') {
                data['state'] = 'archived';
              }
            }
            if (definition.name == 'stored_audio_tracks' &&
                !newBooks.contains(row['publicationId'])) {
              continue;
            }
            if (definition.name == 'stored_reading_sessions') {
              data['generation'] = statisticsGeneration;
            }
            if (definition.name == 'stored_publication_assets') {
              if (!newBooks.contains(row['publicationId'])) continue;
              final kind = PublicationAssetKind.values.byName(
                row['kind'] as String,
              );
              if (kind.isReadableLocalFile || kind.isManagedByFbooks) {
                data['location'] = _location(
                  'book:${row['publicationId']}',
                  row['location'] as String,
                  directory,
                  prepared,
                );
                if (kind.isReadableLocalFile) {
                  data['kind'] = PublicationAssetKind.managedFile.name;
                  await definition.insert(database, {
                    ...row,
                    'id': const Uuid().v4(),
                    'kind': PublicationAssetKind.importedSource.name,
                  });
                }
              }
            }
            if (definition.name == 'stored_book_collections') {
              data['coverUri'] = _location(
                'collection:${row['id']}',
                row['coverUri'] as String?,
                directory,
                prepared,
              );
            }
            await definition.insert(database, data);
          }
        }
        final settings = selectBackupPreferences(
          Map<String, Object?>.from(manifest['settings'] as Map),
          readBackupPreferences(preferences),
          existingBooks,
          sources,
        );
        await database
            .into(database.storedBackupRestores)
            .insert(
              StoredBackupRestoresCompanion.insert(
                id: planId,
                pendingJson: jsonEncode({
                  'settings': settings,
                  'fonts': manifest['fonts'],
                  'files': manifest['files'],
                  'uris': manifest['uris'],
                }),
                createdAt: DateTime.now(),
              ),
            );
      });
      _plans.remove(planId);
      var pending = false;
      try {
        await _finish(planId);
      } catch (_) {
        pending = true;
      }
      if (!pending) {
        try {
          await _cleanDirectories();
        } catch (_) {
          _logger.warning('Backup cleanup remains pending.');
        }
      }
      return BackupRestoreResult(
        addedBooks: added,
        keptBooks: kept,
        settingsPending: pending,
      );
    }),
  );

  Future<void> _finish(String id) async {
    final operation = await (database.select(
      database.storedBackupRestores,
    )..where((row) => row.id.equals(id))).getSingleOrNull();
    if (operation == null) return;
    final pending = Map<String, dynamic>.from(
      jsonDecode(operation.pendingJson) as Map,
    );
    final root = await _root();
    final directory = Directory(path.join(root.path, 'backup-restores', id));
    final fonts = LocalReaderFontRepository(
      directory: () async => Directory(path.join(root.path, 'fonts')),
      // 在阅读器读取字体列表时统一注册，恢复仅处理持久化文件。
      register: (_, _) async {},
    );
    for (final raw in pending['fonts'] as List) {
      final font = Map<String, dynamic>.from(raw as Map);
      final digest = (pending['uris'] as Map)[font['uri']] as String;
      final payload = _payload(directory, pending, digest);
      if (await payload.length() > maxReaderFontBytes) {
        throw const FormatException('Invalid font size');
      }
      final bytes = await payload.readAsBytes();
      if (sha256.convert(bytes).toString() != digest) {
        throw const FormatException('Backup font content changed');
      }
      await fonts.importBytes(font['name'] as String, bytes);
    }
    final preferences = await _preferences();
    await preferences.reload();
    final settings = Map<String, Object?>.from(pending['settings'] as Map);
    for (final key in settings.keys.toList()) {
      await applyBackupPreference(preferences, key, settings[key]);
      settings.remove(key);
      pending['settings'] = settings;
      await (database.update(
        database.storedBackupRestores,
      )..where((row) => row.id.equals(id))).write(
        StoredBackupRestoresCompanion(pendingJson: Value(jsonEncode(pending))),
      );
    }
    await (database.delete(
      database.storedBackupRestores,
    )..where((row) => row.id.equals(id))).go();
  }

  @override
  Future<void> recover() => _exclusive(() async {
    for (final operation
        in await database.select(database.storedBackupRestores).get()) {
      await _finish(operation.id);
    }
    await _cleanDirectories();
  });

  Future<void> _cleanDirectories() async {
    final root = await _root();
    final directory = Directory(path.join(root.path, 'backup-restores'));
    if (!await directory.exists()) return;
    final pending = (await database.select(database.storedBackupRestores).get())
        .map((row) => row.id)
        .toSet();
    final references = <String>[];
    for (final row
        in await database.select(database.storedPublicationVersions).get()) {
      if (row.location != null) references.add(row.location!);
    }
    for (final row
        in await database.select(database.storedPublicationAssets).get()) {
      if (PublicationAssetKind.values.byName(row.kind).isReadableLocalFile ||
          PublicationAssetKind.values.byName(row.kind).isManagedByFbooks) {
        references.add(row.location);
      }
    }
    for (final row
        in await database.select(database.storedPublications).get()) {
      if (row.coverUri != null) references.add(row.coverUri!);
    }
    for (final row
        in await database.select(database.storedBookCollections).get()) {
      if (row.coverUri != null) references.add(row.coverUri!);
    }
    await for (final child in directory.list(followLinks: false)) {
      if (child is! Directory ||
          _plans.containsKey(path.basename(child.path)) ||
          pending.contains(path.basename(child.path)) ||
          !RegExp(r'^[0-9a-f-]{36}$').hasMatch(path.basename(child.path))) {
        continue;
      }
      if (!references.any((uri) => uri.startsWith(child.uri.toString()))) {
        await child.delete(recursive: true);
      } else {
        await for (final file in child.list(
          recursive: true,
          followLinks: false,
        )) {
          if (file is File && !references.contains(file.uri.toString())) {
            await file.delete();
          }
        }
      }
    }
  }

  @override
  Future<void> discardPlan(String planId) => _exclusive(() async {
    if (_plans.remove(planId) == null) return;
    final root = await _root();
    final directory = Directory(
      path.join(root.path, 'backup-restores', planId),
    );
    if (await directory.exists()) await directory.delete(recursive: true);
  });

  @override
  Future<void> discardExport(Uri archive) async {
    if (!_exports.remove(archive.toString())) return;
    final parent = File.fromUri(archive).parent;
    if (await parent.exists()) await parent.delete(recursive: true);
  }
}
