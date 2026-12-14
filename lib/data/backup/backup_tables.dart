import 'package:fbooks/application/remote_files/remote_file_source.dart';
import 'package:fbooks/application/plugins/source_plugin.dart';

import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:fbooks/data/persistence/reading_locator_codec.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/collection/book_collection.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/reading/reading_annotation.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/data/persistence/publication_metadata_codec.dart';

abstract interface class BackupTable {
  String get name;
  List<String> get keys;
  Future<List<Map<String, dynamic>>> read(LocalDatabase database);
  Map<String, dynamic> normalize(Map<String, dynamic> row);
  Future<void> insert(LocalDatabase database, Map<String, dynamic> row);
}

class _BackupTable<T extends DataClass> implements BackupTable {
  _BackupTable(this.table, this.decode, this.keys);
  final TableInfo<Table, T> table;
  final T Function(Map<String, dynamic>) decode;
  @override
  final List<String> keys;
  @override
  String get name => table.actualTableName;
  @override
  Future<List<Map<String, dynamic>>> read(LocalDatabase database) async =>
      (await database.select(table).get()).map((row) => row.toJson()).toList();
  @override
  Map<String, dynamic> normalize(Map<String, dynamic> row) =>
      decode(row).toJson();
  @override
  Future<void> insert(LocalDatabase database, Map<String, dynamic> row) async {
    await database
        .into(table)
        .insert(decode(row) as Insertable<T>, mode: InsertMode.insertOrIgnore);
  }
}

List<BackupTable> backupTables(LocalDatabase db) => [
  _BackupTable(db.storedLibrarySources, StoredLibrarySource.fromJson, ['id']),
  _BackupTable(db.storedPublications, StoredPublication.fromJson, ['id']),
  _BackupTable(db.storedPublicationAssets, StoredPublicationAsset.fromJson, [
    'id',
  ]),
  _BackupTable(
    db.storedReadingProgresses,
    StoredReadingProgressesData.fromJson,
    ['publicationId'],
  ),
  _BackupTable(db.storedReadingBookmarks, StoredReadingBookmark.fromJson, [
    'id',
  ]),
  _BackupTable(db.storedReadingAnnotations, StoredReadingAnnotation.fromJson, [
    'id',
  ]),
  _BackupTable(db.storedBookCollections, StoredBookCollection.fromJson, ['id']),
  _BackupTable(
    db.storedCollectionPublications,
    StoredCollectionPublication.fromJson,
    ['collectionId', 'publicationId'],
  ),
  _BackupTable(db.storedReadingSessions, StoredReadingSession.fromJson, ['id']),
  _BackupTable(db.storedAudioTracks, StoredAudioTrack.fromJson, ['id']),
  _BackupTable(
    db.storedPublicationVersions,
    StoredPublicationVersion.fromJson,
    ['id'],
  ),
  _BackupTable(
    db.storedPublicationVersionHeads,
    StoredPublicationVersionHead.fromJson,
    ['publicationId'],
  ),
  _BackupTable(
    db.storedVersionProgresses,
    StoredVersionProgressesData.fromJson,
    ['publicationId', 'versionId'],
  ),
  _BackupTable(
    db.storedAnnotationVersionBindings,
    StoredAnnotationVersionBinding.fromJson,
    ['id'],
  ),
  _BackupTable(
    db.storedPublicationVersionOperations,
    StoredPublicationVersionOperation.fromJson,
    ['id'],
  ),
];

Map<String, List<Map<String, dynamic>>> validateBackupTables(
  Map<String, dynamic> manifest,
  List<BackupTable> definitions,
  int schema,
) {
  if (manifest['app'] != 'fbooks' ||
      manifest['schema'] is! int ||
      manifest['schema'] > schema ||
      manifest['schema'] < 9) {
    throw const FormatException('Unsupported backup database version');
  }
  final input = Map<String, dynamic>.from(manifest['tables'] as Map);
  if (manifest['schema'] < 11) {
    if (input.containsKey('stored_reading_sessions')) {
      throw const FormatException('Unexpected statistics in legacy backup');
    }
    input['stored_reading_sessions'] = <dynamic>[];
  }
  if (manifest['schema'] < 12) {
    if (input.containsKey('stored_audio_tracks')) {
      throw const FormatException('Unexpected audio tracks in legacy backup');
    }
    input['stored_audio_tracks'] = <dynamic>[];
  }
  if (manifest['schema'] < 13) {
    for (final row in input['stored_audio_tracks'] as List) {
      row['assetId'] = row['id'];
    }
  }
  if (manifest['schema'] < 14) {
    for (final row in input['stored_publications'] as List) {
      row.putIfAbsent('metadataJson', () => '{}');
      row.putIfAbsent('userMetadataJson', () => '{}');
    }
  }
  if (manifest['schema'] < 16) {
    for (final name in publicationVersionBackupTables) {
      final existing = input[name];
      if (existing != null && (existing is! List || existing.isNotEmpty)) {
        throw const FormatException('Unexpected versions in legacy backup');
      }
      input[name] = <dynamic>[];
    }
  }
  if (manifest['schema'] < 18) {
    for (final row in input['stored_library_sources'] as List) {
      row.putIfAbsent('pluginManifest', () => null);
    }
  }
  if (input.length != definitions.length ||
      definitions.any((table) => !input.containsKey(table.name))) {
    throw const FormatException('Invalid backup tables');
  }
  final normalized = <String, List<Map<String, dynamic>>>{};
  for (final table in definitions) {
    final seen = <String>{};
    normalized[table.name] = [
      for (final row in input[table.name] as List)
        table.normalize(Map<String, dynamic>.from(row as Map)),
    ];
    for (final row in normalized[table.name]!) {
      final key = table.keys.map((key) => row[key]).join('\u0000');
      if (!seen.add(key)) {
        throw const FormatException('Duplicate backup record');
      }
    }
  }
  for (final row in normalized['stored_library_sources']!) {
    final kind = LibrarySourceKind.values.byName(row['kind'] as String);
    if (kind.isFileSource) {
      final endpoint = row['endpoint'];
      if (endpoint is! String ||
          checkedFileEndpoint(kind, Uri.parse(endpoint)).toString() !=
              endpoint) {
        throw const FormatException('Invalid file source backup endpoint');
      }
    }
    if (kind == LibrarySourceKind.plugin) {
      final plugin = SourcePlugin.parse(row['pluginManifest'] as String);
      if (plugin.endpoint(row['endpoint'] as String).toString() !=
          row['endpoint']) {
        throw const FormatException('Invalid plugin backup endpoint');
      }
    } else if (row['pluginManifest'] != null) {
      throw const FormatException('Unexpected plugin definition');
    }
  }
  for (final row in normalized['stored_publications']!) {
    PublicationFormat.values.byName(row['format'] as String);
    PublicationMetadataCodec.decodeSource(row['metadataJson'] as String);
    PublicationMetadataCodec.decode(row['userMetadataJson'] as String);
    for (final field in ['authorsJson', 'tagsJson']) {
      final values = jsonDecode(row[field] as String);
      if (values is! List || values.any((value) => value is! String)) {
        throw const FormatException('Invalid publication metadata');
      }
    }
  }
  for (final row in normalized['stored_book_collections']!) {
    BookCollectionKind.values.byName(row['kind'] as String);
  }
  for (final row in normalized['stored_reading_annotations']!) {
    AnnotationColor.values.byName(row['color'] as String);
  }
  for (final row in normalized['stored_publication_assets']!) {
    final kind = PublicationAssetKind.values.byName(row['kind'] as String);
    if ((kind.isReadableLocalFile || kind.isManagedByFbooks) &&
        Uri.tryParse(row['location'] as String)?.scheme != 'file') {
      throw const FormatException('Invalid local asset URI');
    }
  }
  for (final name in [
    'stored_reading_progresses',
    'stored_reading_bookmarks',
    'stored_reading_annotations',
  ]) {
    for (final row in normalized[name]!) {
      ReadingLocatorCodec.decode(
        type: row['locatorType'] as String,
        value: row['locatorValue'] as String,
      );
    }
  }
  final audioKeys = <String>{};
  for (final row in normalized['stored_audio_tracks']!) {
    final asset = normalized['stored_publication_assets']!
        .where((asset) => asset['id'] == row['assetId'])
        .firstOrNull;
    if (asset == null ||
        asset['publicationId'] != row['publicationId'] ||
        (asset['kind'] != PublicationAssetKind.managedAudio.name &&
            !(asset['kind'] == PublicationAssetKind.managedFile.name &&
                normalized['stored_publications']!.any(
                  (book) =>
                      book['id'] == row['publicationId'] &&
                      book['format'] == PublicationFormat.audio.name,
                ))) ||
        !audioKeys.add('${row['publicationId']}:${row['revision']}') ||
        !RegExp(r'^[a-f0-9]{64}$').hasMatch(row['revision'] as String) ||
        (row['title'] as String).trim().isEmpty ||
        ((row['sortIndex'] as int) < 0 &&
            !(row['sortIndex'] == -1 &&
                asset['kind'] == PublicationAssetKind.managedFile.name)) ||
        (row['durationMs'] as int) <= 0 ||
        (row['positionMs'] as int) < 0 ||
        row['positionMs'] > row['durationMs'] ||
        !(row['rate'] as num).isFinite ||
        row['rate'] < .5 ||
        row['rate'] > 3 ||
        (row['sourceLocation'] != null &&
            Uri.parse(row['sourceLocation'] as String).userInfo.isNotEmpty)) {
      throw const FormatException('Invalid audio track');
    }
  }
  for (final row in normalized['stored_reading_sessions']!) {
    if ((row['durationMs'] as int) < 0 ||
        (row['pagesRead'] as int) < 0 ||
        (row['generation'] as int) < 0 ||
        (row['pageIndex'] != null && (row['pageIndex'] as int) < 0) ||
        (row['pageCount'] != null &&
            ((row['pageCount'] as int) < 1 ||
                row['pageIndex'] == null ||
                row['pageIndex'] >= row['pageCount']))) {
      throw const FormatException('Invalid reading statistics');
    }
  }
  final sources = normalized['stored_library_sources']!
      .map((row) => row['id'])
      .toSet();
  final books = normalized['stored_publications']!
      .map((row) => row['id'])
      .toSet();
  final collections = normalized['stored_book_collections']!
      .map((row) => row['id'])
      .toSet();
  for (final row in normalized['stored_publications']!) {
    if (!sources.contains(row['sourceId'])) {
      throw const FormatException('Missing backup source');
    }
  }
  for (final name in [
    'stored_publication_assets',
    'stored_reading_progresses',
    'stored_reading_bookmarks',
    'stored_reading_annotations',
    'stored_collection_publications',
    'stored_reading_sessions',
    'stored_audio_tracks',
    ...publicationVersionBackupTables,
  ]) {
    for (final row in normalized[name]!) {
      if (!books.contains(row['publicationId'])) {
        throw const FormatException('Missing backup publication');
      }
      if (name == 'stored_collection_publications' &&
          !collections.contains(row['collectionId'])) {
        throw const FormatException('Missing backup collection');
      }
    }
  }
  final versions = {
    for (final v in normalized['stored_publication_versions']!) v['id']: v,
  };
  for (final version in versions.values) {
    final source = version['sourceLocation'] == null
        ? null
        : Uri.parse(version['sourceLocation'] as String);
    if (!RegExp(r'^[a-f0-9]{64}$')
            .hasMatch(version['sourceSha256'] as String) ||
        (version['byteLength'] as int) < 1 ||
        (version['sequence'] as int) < 0 ||
        source?.userInfo.isNotEmpty == true ||
        version['location'] != null &&
            Uri.parse(version['location'] as String).scheme != 'file') {
      throw const FormatException('Invalid backup version');
    }
  }
  for (final name in [
    'stored_publication_version_heads',
    'stored_version_progresses',
    'stored_annotation_version_bindings',
  ]) {
    for (final row in normalized[name]!) {
      if (versions[row['versionId']]?['publicationId'] !=
          row['publicationId']) {
        throw const FormatException('Missing or foreign backup version');
      }
    }
  }
  return normalized;
}

const publicationVersionBackupTables = [
  'stored_publication_versions',
  'stored_publication_version_heads',
  'stored_version_progresses',
  'stored_annotation_version_bindings',
  'stored_publication_version_operations',
];
