// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'local_database.dart';

// ignore_for_file: type=lint
class $StoredLibrarySourcesTable extends StoredLibrarySources
    with TableInfo<$StoredLibrarySourcesTable, StoredLibrarySource> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $StoredLibrarySourcesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _endpointMeta = const VerificationMeta(
    'endpoint',
  );
  @override
  late final GeneratedColumn<String> endpoint = GeneratedColumn<String>(
    'endpoint',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _pluginManifestMeta = const VerificationMeta(
    'pluginManifest',
  );
  @override
  late final GeneratedColumn<String> pluginManifest = GeneratedColumn<String>(
    'plugin_manifest',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    kind,
    name,
    endpoint,
    pluginManifest,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'stored_library_sources';
  @override
  VerificationContext validateIntegrity(
    Insertable<StoredLibrarySource> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('endpoint')) {
      context.handle(
        _endpointMeta,
        endpoint.isAcceptableOrUnknown(data['endpoint']!, _endpointMeta),
      );
    }
    if (data.containsKey('plugin_manifest')) {
      context.handle(
        _pluginManifestMeta,
        pluginManifest.isAcceptableOrUnknown(
          data['plugin_manifest']!,
          _pluginManifestMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  StoredLibrarySource map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return StoredLibrarySource(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      endpoint: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}endpoint'],
      ),
      pluginManifest: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}plugin_manifest'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $StoredLibrarySourcesTable createAlias(String alias) {
    return $StoredLibrarySourcesTable(attachedDatabase, alias);
  }
}

class StoredLibrarySource extends DataClass
    implements Insertable<StoredLibrarySource> {
  final String id;
  final String kind;
  final String name;
  final String? endpoint;
  final String? pluginManifest;
  final DateTime createdAt;
  const StoredLibrarySource({
    required this.id,
    required this.kind,
    required this.name,
    this.endpoint,
    this.pluginManifest,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['kind'] = Variable<String>(kind);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || endpoint != null) {
      map['endpoint'] = Variable<String>(endpoint);
    }
    if (!nullToAbsent || pluginManifest != null) {
      map['plugin_manifest'] = Variable<String>(pluginManifest);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  StoredLibrarySourcesCompanion toCompanion(bool nullToAbsent) {
    return StoredLibrarySourcesCompanion(
      id: Value(id),
      kind: Value(kind),
      name: Value(name),
      endpoint: endpoint == null && nullToAbsent
          ? const Value.absent()
          : Value(endpoint),
      pluginManifest: pluginManifest == null && nullToAbsent
          ? const Value.absent()
          : Value(pluginManifest),
      createdAt: Value(createdAt),
    );
  }

  factory StoredLibrarySource.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return StoredLibrarySource(
      id: serializer.fromJson<String>(json['id']),
      kind: serializer.fromJson<String>(json['kind']),
      name: serializer.fromJson<String>(json['name']),
      endpoint: serializer.fromJson<String?>(json['endpoint']),
      pluginManifest: serializer.fromJson<String?>(json['pluginManifest']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'kind': serializer.toJson<String>(kind),
      'name': serializer.toJson<String>(name),
      'endpoint': serializer.toJson<String?>(endpoint),
      'pluginManifest': serializer.toJson<String?>(pluginManifest),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  StoredLibrarySource copyWith({
    String? id,
    String? kind,
    String? name,
    Value<String?> endpoint = const Value.absent(),
    Value<String?> pluginManifest = const Value.absent(),
    DateTime? createdAt,
  }) => StoredLibrarySource(
    id: id ?? this.id,
    kind: kind ?? this.kind,
    name: name ?? this.name,
    endpoint: endpoint.present ? endpoint.value : this.endpoint,
    pluginManifest: pluginManifest.present
        ? pluginManifest.value
        : this.pluginManifest,
    createdAt: createdAt ?? this.createdAt,
  );
  StoredLibrarySource copyWithCompanion(StoredLibrarySourcesCompanion data) {
    return StoredLibrarySource(
      id: data.id.present ? data.id.value : this.id,
      kind: data.kind.present ? data.kind.value : this.kind,
      name: data.name.present ? data.name.value : this.name,
      endpoint: data.endpoint.present ? data.endpoint.value : this.endpoint,
      pluginManifest: data.pluginManifest.present
          ? data.pluginManifest.value
          : this.pluginManifest,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('StoredLibrarySource(')
          ..write('id: $id, ')
          ..write('kind: $kind, ')
          ..write('name: $name, ')
          ..write('endpoint: $endpoint, ')
          ..write('pluginManifest: $pluginManifest, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, kind, name, endpoint, pluginManifest, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StoredLibrarySource &&
          other.id == this.id &&
          other.kind == this.kind &&
          other.name == this.name &&
          other.endpoint == this.endpoint &&
          other.pluginManifest == this.pluginManifest &&
          other.createdAt == this.createdAt);
}

class StoredLibrarySourcesCompanion
    extends UpdateCompanion<StoredLibrarySource> {
  final Value<String> id;
  final Value<String> kind;
  final Value<String> name;
  final Value<String?> endpoint;
  final Value<String?> pluginManifest;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const StoredLibrarySourcesCompanion({
    this.id = const Value.absent(),
    this.kind = const Value.absent(),
    this.name = const Value.absent(),
    this.endpoint = const Value.absent(),
    this.pluginManifest = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  StoredLibrarySourcesCompanion.insert({
    required String id,
    required String kind,
    required String name,
    this.endpoint = const Value.absent(),
    this.pluginManifest = const Value.absent(),
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       kind = Value(kind),
       name = Value(name),
       createdAt = Value(createdAt);
  static Insertable<StoredLibrarySource> custom({
    Expression<String>? id,
    Expression<String>? kind,
    Expression<String>? name,
    Expression<String>? endpoint,
    Expression<String>? pluginManifest,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (kind != null) 'kind': kind,
      if (name != null) 'name': name,
      if (endpoint != null) 'endpoint': endpoint,
      if (pluginManifest != null) 'plugin_manifest': pluginManifest,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  StoredLibrarySourcesCompanion copyWith({
    Value<String>? id,
    Value<String>? kind,
    Value<String>? name,
    Value<String?>? endpoint,
    Value<String?>? pluginManifest,
    Value<DateTime>? createdAt,
    Value<int>? rowid,
  }) {
    return StoredLibrarySourcesCompanion(
      id: id ?? this.id,
      kind: kind ?? this.kind,
      name: name ?? this.name,
      endpoint: endpoint ?? this.endpoint,
      pluginManifest: pluginManifest ?? this.pluginManifest,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (endpoint.present) {
      map['endpoint'] = Variable<String>(endpoint.value);
    }
    if (pluginManifest.present) {
      map['plugin_manifest'] = Variable<String>(pluginManifest.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('StoredLibrarySourcesCompanion(')
          ..write('id: $id, ')
          ..write('kind: $kind, ')
          ..write('name: $name, ')
          ..write('endpoint: $endpoint, ')
          ..write('pluginManifest: $pluginManifest, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $StoredPublicationsTable extends StoredPublications
    with TableInfo<$StoredPublicationsTable, StoredPublication> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $StoredPublicationsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceIdMeta = const VerificationMeta(
    'sourceId',
  );
  @override
  late final GeneratedColumn<String> sourceId = GeneratedColumn<String>(
    'source_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _authorsJsonMeta = const VerificationMeta(
    'authorsJson',
  );
  @override
  late final GeneratedColumn<String> authorsJson = GeneratedColumn<String>(
    'authors_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _formatMeta = const VerificationMeta('format');
  @override
  late final GeneratedColumn<String> format = GeneratedColumn<String>(
    'format',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _descriptionMeta = const VerificationMeta(
    'description',
  );
  @override
  late final GeneratedColumn<String> description = GeneratedColumn<String>(
    'description',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _coverUriMeta = const VerificationMeta(
    'coverUri',
  );
  @override
  late final GeneratedColumn<String> coverUri = GeneratedColumn<String>(
    'cover_uri',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _publishedAtMeta = const VerificationMeta(
    'publishedAt',
  );
  @override
  late final GeneratedColumn<DateTime> publishedAt = GeneratedColumn<DateTime>(
    'published_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _tagsJsonMeta = const VerificationMeta(
    'tagsJson',
  );
  @override
  late final GeneratedColumn<String> tagsJson = GeneratedColumn<String>(
    'tags_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _metadataJsonMeta = const VerificationMeta(
    'metadataJson',
  );
  @override
  late final GeneratedColumn<String> metadataJson = GeneratedColumn<String>(
    'metadata_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('{}'),
  );
  static const VerificationMeta _userMetadataJsonMeta = const VerificationMeta(
    'userMetadataJson',
  );
  @override
  late final GeneratedColumn<String> userMetadataJson = GeneratedColumn<String>(
    'user_metadata_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('{}'),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    sourceId,
    title,
    authorsJson,
    format,
    description,
    coverUri,
    publishedAt,
    tagsJson,
    metadataJson,
    userMetadataJson,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'stored_publications';
  @override
  VerificationContext validateIntegrity(
    Insertable<StoredPublication> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('source_id')) {
      context.handle(
        _sourceIdMeta,
        sourceId.isAcceptableOrUnknown(data['source_id']!, _sourceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceIdMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('authors_json')) {
      context.handle(
        _authorsJsonMeta,
        authorsJson.isAcceptableOrUnknown(
          data['authors_json']!,
          _authorsJsonMeta,
        ),
      );
    }
    if (data.containsKey('format')) {
      context.handle(
        _formatMeta,
        format.isAcceptableOrUnknown(data['format']!, _formatMeta),
      );
    } else if (isInserting) {
      context.missing(_formatMeta);
    }
    if (data.containsKey('description')) {
      context.handle(
        _descriptionMeta,
        description.isAcceptableOrUnknown(
          data['description']!,
          _descriptionMeta,
        ),
      );
    }
    if (data.containsKey('cover_uri')) {
      context.handle(
        _coverUriMeta,
        coverUri.isAcceptableOrUnknown(data['cover_uri']!, _coverUriMeta),
      );
    }
    if (data.containsKey('published_at')) {
      context.handle(
        _publishedAtMeta,
        publishedAt.isAcceptableOrUnknown(
          data['published_at']!,
          _publishedAtMeta,
        ),
      );
    }
    if (data.containsKey('tags_json')) {
      context.handle(
        _tagsJsonMeta,
        tagsJson.isAcceptableOrUnknown(data['tags_json']!, _tagsJsonMeta),
      );
    }
    if (data.containsKey('metadata_json')) {
      context.handle(
        _metadataJsonMeta,
        metadataJson.isAcceptableOrUnknown(
          data['metadata_json']!,
          _metadataJsonMeta,
        ),
      );
    }
    if (data.containsKey('user_metadata_json')) {
      context.handle(
        _userMetadataJsonMeta,
        userMetadataJson.isAcceptableOrUnknown(
          data['user_metadata_json']!,
          _userMetadataJsonMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  StoredPublication map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return StoredPublication(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      sourceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      authorsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}authors_json'],
      )!,
      format: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}format'],
      )!,
      description: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}description'],
      ),
      coverUri: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cover_uri'],
      ),
      publishedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}published_at'],
      ),
      tagsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}tags_json'],
      )!,
      metadataJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}metadata_json'],
      )!,
      userMetadataJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}user_metadata_json'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $StoredPublicationsTable createAlias(String alias) {
    return $StoredPublicationsTable(attachedDatabase, alias);
  }
}

class StoredPublication extends DataClass
    implements Insertable<StoredPublication> {
  final String id;
  final String sourceId;
  final String title;
  final String authorsJson;
  final String format;
  final String? description;
  final String? coverUri;
  final DateTime? publishedAt;
  final String tagsJson;
  final String metadataJson;
  final String userMetadataJson;
  final DateTime createdAt;
  final DateTime updatedAt;
  const StoredPublication({
    required this.id,
    required this.sourceId,
    required this.title,
    required this.authorsJson,
    required this.format,
    this.description,
    this.coverUri,
    this.publishedAt,
    required this.tagsJson,
    required this.metadataJson,
    required this.userMetadataJson,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['source_id'] = Variable<String>(sourceId);
    map['title'] = Variable<String>(title);
    map['authors_json'] = Variable<String>(authorsJson);
    map['format'] = Variable<String>(format);
    if (!nullToAbsent || description != null) {
      map['description'] = Variable<String>(description);
    }
    if (!nullToAbsent || coverUri != null) {
      map['cover_uri'] = Variable<String>(coverUri);
    }
    if (!nullToAbsent || publishedAt != null) {
      map['published_at'] = Variable<DateTime>(publishedAt);
    }
    map['tags_json'] = Variable<String>(tagsJson);
    map['metadata_json'] = Variable<String>(metadataJson);
    map['user_metadata_json'] = Variable<String>(userMetadataJson);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  StoredPublicationsCompanion toCompanion(bool nullToAbsent) {
    return StoredPublicationsCompanion(
      id: Value(id),
      sourceId: Value(sourceId),
      title: Value(title),
      authorsJson: Value(authorsJson),
      format: Value(format),
      description: description == null && nullToAbsent
          ? const Value.absent()
          : Value(description),
      coverUri: coverUri == null && nullToAbsent
          ? const Value.absent()
          : Value(coverUri),
      publishedAt: publishedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(publishedAt),
      tagsJson: Value(tagsJson),
      metadataJson: Value(metadataJson),
      userMetadataJson: Value(userMetadataJson),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory StoredPublication.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return StoredPublication(
      id: serializer.fromJson<String>(json['id']),
      sourceId: serializer.fromJson<String>(json['sourceId']),
      title: serializer.fromJson<String>(json['title']),
      authorsJson: serializer.fromJson<String>(json['authorsJson']),
      format: serializer.fromJson<String>(json['format']),
      description: serializer.fromJson<String?>(json['description']),
      coverUri: serializer.fromJson<String?>(json['coverUri']),
      publishedAt: serializer.fromJson<DateTime?>(json['publishedAt']),
      tagsJson: serializer.fromJson<String>(json['tagsJson']),
      metadataJson: serializer.fromJson<String>(json['metadataJson']),
      userMetadataJson: serializer.fromJson<String>(json['userMetadataJson']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'sourceId': serializer.toJson<String>(sourceId),
      'title': serializer.toJson<String>(title),
      'authorsJson': serializer.toJson<String>(authorsJson),
      'format': serializer.toJson<String>(format),
      'description': serializer.toJson<String?>(description),
      'coverUri': serializer.toJson<String?>(coverUri),
      'publishedAt': serializer.toJson<DateTime?>(publishedAt),
      'tagsJson': serializer.toJson<String>(tagsJson),
      'metadataJson': serializer.toJson<String>(metadataJson),
      'userMetadataJson': serializer.toJson<String>(userMetadataJson),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  StoredPublication copyWith({
    String? id,
    String? sourceId,
    String? title,
    String? authorsJson,
    String? format,
    Value<String?> description = const Value.absent(),
    Value<String?> coverUri = const Value.absent(),
    Value<DateTime?> publishedAt = const Value.absent(),
    String? tagsJson,
    String? metadataJson,
    String? userMetadataJson,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => StoredPublication(
    id: id ?? this.id,
    sourceId: sourceId ?? this.sourceId,
    title: title ?? this.title,
    authorsJson: authorsJson ?? this.authorsJson,
    format: format ?? this.format,
    description: description.present ? description.value : this.description,
    coverUri: coverUri.present ? coverUri.value : this.coverUri,
    publishedAt: publishedAt.present ? publishedAt.value : this.publishedAt,
    tagsJson: tagsJson ?? this.tagsJson,
    metadataJson: metadataJson ?? this.metadataJson,
    userMetadataJson: userMetadataJson ?? this.userMetadataJson,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  StoredPublication copyWithCompanion(StoredPublicationsCompanion data) {
    return StoredPublication(
      id: data.id.present ? data.id.value : this.id,
      sourceId: data.sourceId.present ? data.sourceId.value : this.sourceId,
      title: data.title.present ? data.title.value : this.title,
      authorsJson: data.authorsJson.present
          ? data.authorsJson.value
          : this.authorsJson,
      format: data.format.present ? data.format.value : this.format,
      description: data.description.present
          ? data.description.value
          : this.description,
      coverUri: data.coverUri.present ? data.coverUri.value : this.coverUri,
      publishedAt: data.publishedAt.present
          ? data.publishedAt.value
          : this.publishedAt,
      tagsJson: data.tagsJson.present ? data.tagsJson.value : this.tagsJson,
      metadataJson: data.metadataJson.present
          ? data.metadataJson.value
          : this.metadataJson,
      userMetadataJson: data.userMetadataJson.present
          ? data.userMetadataJson.value
          : this.userMetadataJson,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('StoredPublication(')
          ..write('id: $id, ')
          ..write('sourceId: $sourceId, ')
          ..write('title: $title, ')
          ..write('authorsJson: $authorsJson, ')
          ..write('format: $format, ')
          ..write('description: $description, ')
          ..write('coverUri: $coverUri, ')
          ..write('publishedAt: $publishedAt, ')
          ..write('tagsJson: $tagsJson, ')
          ..write('metadataJson: $metadataJson, ')
          ..write('userMetadataJson: $userMetadataJson, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    sourceId,
    title,
    authorsJson,
    format,
    description,
    coverUri,
    publishedAt,
    tagsJson,
    metadataJson,
    userMetadataJson,
    createdAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StoredPublication &&
          other.id == this.id &&
          other.sourceId == this.sourceId &&
          other.title == this.title &&
          other.authorsJson == this.authorsJson &&
          other.format == this.format &&
          other.description == this.description &&
          other.coverUri == this.coverUri &&
          other.publishedAt == this.publishedAt &&
          other.tagsJson == this.tagsJson &&
          other.metadataJson == this.metadataJson &&
          other.userMetadataJson == this.userMetadataJson &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class StoredPublicationsCompanion extends UpdateCompanion<StoredPublication> {
  final Value<String> id;
  final Value<String> sourceId;
  final Value<String> title;
  final Value<String> authorsJson;
  final Value<String> format;
  final Value<String?> description;
  final Value<String?> coverUri;
  final Value<DateTime?> publishedAt;
  final Value<String> tagsJson;
  final Value<String> metadataJson;
  final Value<String> userMetadataJson;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const StoredPublicationsCompanion({
    this.id = const Value.absent(),
    this.sourceId = const Value.absent(),
    this.title = const Value.absent(),
    this.authorsJson = const Value.absent(),
    this.format = const Value.absent(),
    this.description = const Value.absent(),
    this.coverUri = const Value.absent(),
    this.publishedAt = const Value.absent(),
    this.tagsJson = const Value.absent(),
    this.metadataJson = const Value.absent(),
    this.userMetadataJson = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  StoredPublicationsCompanion.insert({
    required String id,
    required String sourceId,
    required String title,
    this.authorsJson = const Value.absent(),
    required String format,
    this.description = const Value.absent(),
    this.coverUri = const Value.absent(),
    this.publishedAt = const Value.absent(),
    this.tagsJson = const Value.absent(),
    this.metadataJson = const Value.absent(),
    this.userMetadataJson = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       sourceId = Value(sourceId),
       title = Value(title),
       format = Value(format),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<StoredPublication> custom({
    Expression<String>? id,
    Expression<String>? sourceId,
    Expression<String>? title,
    Expression<String>? authorsJson,
    Expression<String>? format,
    Expression<String>? description,
    Expression<String>? coverUri,
    Expression<DateTime>? publishedAt,
    Expression<String>? tagsJson,
    Expression<String>? metadataJson,
    Expression<String>? userMetadataJson,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (sourceId != null) 'source_id': sourceId,
      if (title != null) 'title': title,
      if (authorsJson != null) 'authors_json': authorsJson,
      if (format != null) 'format': format,
      if (description != null) 'description': description,
      if (coverUri != null) 'cover_uri': coverUri,
      if (publishedAt != null) 'published_at': publishedAt,
      if (tagsJson != null) 'tags_json': tagsJson,
      if (metadataJson != null) 'metadata_json': metadataJson,
      if (userMetadataJson != null) 'user_metadata_json': userMetadataJson,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  StoredPublicationsCompanion copyWith({
    Value<String>? id,
    Value<String>? sourceId,
    Value<String>? title,
    Value<String>? authorsJson,
    Value<String>? format,
    Value<String?>? description,
    Value<String?>? coverUri,
    Value<DateTime?>? publishedAt,
    Value<String>? tagsJson,
    Value<String>? metadataJson,
    Value<String>? userMetadataJson,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return StoredPublicationsCompanion(
      id: id ?? this.id,
      sourceId: sourceId ?? this.sourceId,
      title: title ?? this.title,
      authorsJson: authorsJson ?? this.authorsJson,
      format: format ?? this.format,
      description: description ?? this.description,
      coverUri: coverUri ?? this.coverUri,
      publishedAt: publishedAt ?? this.publishedAt,
      tagsJson: tagsJson ?? this.tagsJson,
      metadataJson: metadataJson ?? this.metadataJson,
      userMetadataJson: userMetadataJson ?? this.userMetadataJson,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (sourceId.present) {
      map['source_id'] = Variable<String>(sourceId.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (authorsJson.present) {
      map['authors_json'] = Variable<String>(authorsJson.value);
    }
    if (format.present) {
      map['format'] = Variable<String>(format.value);
    }
    if (description.present) {
      map['description'] = Variable<String>(description.value);
    }
    if (coverUri.present) {
      map['cover_uri'] = Variable<String>(coverUri.value);
    }
    if (publishedAt.present) {
      map['published_at'] = Variable<DateTime>(publishedAt.value);
    }
    if (tagsJson.present) {
      map['tags_json'] = Variable<String>(tagsJson.value);
    }
    if (metadataJson.present) {
      map['metadata_json'] = Variable<String>(metadataJson.value);
    }
    if (userMetadataJson.present) {
      map['user_metadata_json'] = Variable<String>(userMetadataJson.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('StoredPublicationsCompanion(')
          ..write('id: $id, ')
          ..write('sourceId: $sourceId, ')
          ..write('title: $title, ')
          ..write('authorsJson: $authorsJson, ')
          ..write('format: $format, ')
          ..write('description: $description, ')
          ..write('coverUri: $coverUri, ')
          ..write('publishedAt: $publishedAt, ')
          ..write('tagsJson: $tagsJson, ')
          ..write('metadataJson: $metadataJson, ')
          ..write('userMetadataJson: $userMetadataJson, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $StoredReadingProgressesTable extends StoredReadingProgresses
    with TableInfo<$StoredReadingProgressesTable, StoredReadingProgressesData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $StoredReadingProgressesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _publicationIdMeta = const VerificationMeta(
    'publicationId',
  );
  @override
  late final GeneratedColumn<String> publicationId = GeneratedColumn<String>(
    'publication_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _locatorTypeMeta = const VerificationMeta(
    'locatorType',
  );
  @override
  late final GeneratedColumn<String> locatorType = GeneratedColumn<String>(
    'locator_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _locatorValueMeta = const VerificationMeta(
    'locatorValue',
  );
  @override
  late final GeneratedColumn<String> locatorValue = GeneratedColumn<String>(
    'locator_value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _progressionMeta = const VerificationMeta(
    'progression',
  );
  @override
  late final GeneratedColumn<double> progression = GeneratedColumn<double>(
    'progression',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    publicationId,
    locatorType,
    locatorValue,
    progression,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'stored_reading_progresses';
  @override
  VerificationContext validateIntegrity(
    Insertable<StoredReadingProgressesData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('publication_id')) {
      context.handle(
        _publicationIdMeta,
        publicationId.isAcceptableOrUnknown(
          data['publication_id']!,
          _publicationIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_publicationIdMeta);
    }
    if (data.containsKey('locator_type')) {
      context.handle(
        _locatorTypeMeta,
        locatorType.isAcceptableOrUnknown(
          data['locator_type']!,
          _locatorTypeMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_locatorTypeMeta);
    }
    if (data.containsKey('locator_value')) {
      context.handle(
        _locatorValueMeta,
        locatorValue.isAcceptableOrUnknown(
          data['locator_value']!,
          _locatorValueMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_locatorValueMeta);
    }
    if (data.containsKey('progression')) {
      context.handle(
        _progressionMeta,
        progression.isAcceptableOrUnknown(
          data['progression']!,
          _progressionMeta,
        ),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {publicationId};
  @override
  StoredReadingProgressesData map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return StoredReadingProgressesData(
      publicationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}publication_id'],
      )!,
      locatorType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}locator_type'],
      )!,
      locatorValue: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}locator_value'],
      )!,
      progression: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}progression'],
      ),
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $StoredReadingProgressesTable createAlias(String alias) {
    return $StoredReadingProgressesTable(attachedDatabase, alias);
  }
}

class StoredReadingProgressesData extends DataClass
    implements Insertable<StoredReadingProgressesData> {
  final String publicationId;
  final String locatorType;
  final String locatorValue;
  final double? progression;
  final DateTime updatedAt;
  const StoredReadingProgressesData({
    required this.publicationId,
    required this.locatorType,
    required this.locatorValue,
    this.progression,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['publication_id'] = Variable<String>(publicationId);
    map['locator_type'] = Variable<String>(locatorType);
    map['locator_value'] = Variable<String>(locatorValue);
    if (!nullToAbsent || progression != null) {
      map['progression'] = Variable<double>(progression);
    }
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  StoredReadingProgressesCompanion toCompanion(bool nullToAbsent) {
    return StoredReadingProgressesCompanion(
      publicationId: Value(publicationId),
      locatorType: Value(locatorType),
      locatorValue: Value(locatorValue),
      progression: progression == null && nullToAbsent
          ? const Value.absent()
          : Value(progression),
      updatedAt: Value(updatedAt),
    );
  }

  factory StoredReadingProgressesData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return StoredReadingProgressesData(
      publicationId: serializer.fromJson<String>(json['publicationId']),
      locatorType: serializer.fromJson<String>(json['locatorType']),
      locatorValue: serializer.fromJson<String>(json['locatorValue']),
      progression: serializer.fromJson<double?>(json['progression']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'publicationId': serializer.toJson<String>(publicationId),
      'locatorType': serializer.toJson<String>(locatorType),
      'locatorValue': serializer.toJson<String>(locatorValue),
      'progression': serializer.toJson<double?>(progression),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  StoredReadingProgressesData copyWith({
    String? publicationId,
    String? locatorType,
    String? locatorValue,
    Value<double?> progression = const Value.absent(),
    DateTime? updatedAt,
  }) => StoredReadingProgressesData(
    publicationId: publicationId ?? this.publicationId,
    locatorType: locatorType ?? this.locatorType,
    locatorValue: locatorValue ?? this.locatorValue,
    progression: progression.present ? progression.value : this.progression,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  StoredReadingProgressesData copyWithCompanion(
    StoredReadingProgressesCompanion data,
  ) {
    return StoredReadingProgressesData(
      publicationId: data.publicationId.present
          ? data.publicationId.value
          : this.publicationId,
      locatorType: data.locatorType.present
          ? data.locatorType.value
          : this.locatorType,
      locatorValue: data.locatorValue.present
          ? data.locatorValue.value
          : this.locatorValue,
      progression: data.progression.present
          ? data.progression.value
          : this.progression,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('StoredReadingProgressesData(')
          ..write('publicationId: $publicationId, ')
          ..write('locatorType: $locatorType, ')
          ..write('locatorValue: $locatorValue, ')
          ..write('progression: $progression, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    publicationId,
    locatorType,
    locatorValue,
    progression,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StoredReadingProgressesData &&
          other.publicationId == this.publicationId &&
          other.locatorType == this.locatorType &&
          other.locatorValue == this.locatorValue &&
          other.progression == this.progression &&
          other.updatedAt == this.updatedAt);
}

class StoredReadingProgressesCompanion
    extends UpdateCompanion<StoredReadingProgressesData> {
  final Value<String> publicationId;
  final Value<String> locatorType;
  final Value<String> locatorValue;
  final Value<double?> progression;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const StoredReadingProgressesCompanion({
    this.publicationId = const Value.absent(),
    this.locatorType = const Value.absent(),
    this.locatorValue = const Value.absent(),
    this.progression = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  StoredReadingProgressesCompanion.insert({
    required String publicationId,
    required String locatorType,
    required String locatorValue,
    this.progression = const Value.absent(),
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : publicationId = Value(publicationId),
       locatorType = Value(locatorType),
       locatorValue = Value(locatorValue),
       updatedAt = Value(updatedAt);
  static Insertable<StoredReadingProgressesData> custom({
    Expression<String>? publicationId,
    Expression<String>? locatorType,
    Expression<String>? locatorValue,
    Expression<double>? progression,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (publicationId != null) 'publication_id': publicationId,
      if (locatorType != null) 'locator_type': locatorType,
      if (locatorValue != null) 'locator_value': locatorValue,
      if (progression != null) 'progression': progression,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  StoredReadingProgressesCompanion copyWith({
    Value<String>? publicationId,
    Value<String>? locatorType,
    Value<String>? locatorValue,
    Value<double?>? progression,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return StoredReadingProgressesCompanion(
      publicationId: publicationId ?? this.publicationId,
      locatorType: locatorType ?? this.locatorType,
      locatorValue: locatorValue ?? this.locatorValue,
      progression: progression ?? this.progression,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (publicationId.present) {
      map['publication_id'] = Variable<String>(publicationId.value);
    }
    if (locatorType.present) {
      map['locator_type'] = Variable<String>(locatorType.value);
    }
    if (locatorValue.present) {
      map['locator_value'] = Variable<String>(locatorValue.value);
    }
    if (progression.present) {
      map['progression'] = Variable<double>(progression.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('StoredReadingProgressesCompanion(')
          ..write('publicationId: $publicationId, ')
          ..write('locatorType: $locatorType, ')
          ..write('locatorValue: $locatorValue, ')
          ..write('progression: $progression, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $StoredKavitaSyncsTable extends StoredKavitaSyncs
    with TableInfo<$StoredKavitaSyncsTable, StoredKavitaSync> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $StoredKavitaSyncsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _publicationIdMeta = const VerificationMeta(
    'publicationId',
  );
  @override
  late final GeneratedColumn<String> publicationId = GeneratedColumn<String>(
    'publication_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints:
        'NOT NULL REFERENCES stored_publications(id) ON DELETE CASCADE',
  );
  static const VerificationMeta _recordJsonMeta = const VerificationMeta(
    'recordJson',
  );
  @override
  late final GeneratedColumn<String> recordJson = GeneratedColumn<String>(
    'record_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [publicationId, recordJson];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'stored_kavita_syncs';
  @override
  VerificationContext validateIntegrity(
    Insertable<StoredKavitaSync> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('publication_id')) {
      context.handle(
        _publicationIdMeta,
        publicationId.isAcceptableOrUnknown(
          data['publication_id']!,
          _publicationIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_publicationIdMeta);
    }
    if (data.containsKey('record_json')) {
      context.handle(
        _recordJsonMeta,
        recordJson.isAcceptableOrUnknown(data['record_json']!, _recordJsonMeta),
      );
    } else if (isInserting) {
      context.missing(_recordJsonMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {publicationId};
  @override
  StoredKavitaSync map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return StoredKavitaSync(
      publicationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}publication_id'],
      )!,
      recordJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}record_json'],
      )!,
    );
  }

  @override
  $StoredKavitaSyncsTable createAlias(String alias) {
    return $StoredKavitaSyncsTable(attachedDatabase, alias);
  }
}

class StoredKavitaSync extends DataClass
    implements Insertable<StoredKavitaSync> {
  final String publicationId;
  final String recordJson;
  const StoredKavitaSync({
    required this.publicationId,
    required this.recordJson,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['publication_id'] = Variable<String>(publicationId);
    map['record_json'] = Variable<String>(recordJson);
    return map;
  }

  StoredKavitaSyncsCompanion toCompanion(bool nullToAbsent) {
    return StoredKavitaSyncsCompanion(
      publicationId: Value(publicationId),
      recordJson: Value(recordJson),
    );
  }

  factory StoredKavitaSync.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return StoredKavitaSync(
      publicationId: serializer.fromJson<String>(json['publicationId']),
      recordJson: serializer.fromJson<String>(json['recordJson']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'publicationId': serializer.toJson<String>(publicationId),
      'recordJson': serializer.toJson<String>(recordJson),
    };
  }

  StoredKavitaSync copyWith({String? publicationId, String? recordJson}) =>
      StoredKavitaSync(
        publicationId: publicationId ?? this.publicationId,
        recordJson: recordJson ?? this.recordJson,
      );
  StoredKavitaSync copyWithCompanion(StoredKavitaSyncsCompanion data) {
    return StoredKavitaSync(
      publicationId: data.publicationId.present
          ? data.publicationId.value
          : this.publicationId,
      recordJson: data.recordJson.present
          ? data.recordJson.value
          : this.recordJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('StoredKavitaSync(')
          ..write('publicationId: $publicationId, ')
          ..write('recordJson: $recordJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(publicationId, recordJson);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StoredKavitaSync &&
          other.publicationId == this.publicationId &&
          other.recordJson == this.recordJson);
}

class StoredKavitaSyncsCompanion extends UpdateCompanion<StoredKavitaSync> {
  final Value<String> publicationId;
  final Value<String> recordJson;
  final Value<int> rowid;
  const StoredKavitaSyncsCompanion({
    this.publicationId = const Value.absent(),
    this.recordJson = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  StoredKavitaSyncsCompanion.insert({
    required String publicationId,
    required String recordJson,
    this.rowid = const Value.absent(),
  }) : publicationId = Value(publicationId),
       recordJson = Value(recordJson);
  static Insertable<StoredKavitaSync> custom({
    Expression<String>? publicationId,
    Expression<String>? recordJson,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (publicationId != null) 'publication_id': publicationId,
      if (recordJson != null) 'record_json': recordJson,
      if (rowid != null) 'rowid': rowid,
    });
  }

  StoredKavitaSyncsCompanion copyWith({
    Value<String>? publicationId,
    Value<String>? recordJson,
    Value<int>? rowid,
  }) {
    return StoredKavitaSyncsCompanion(
      publicationId: publicationId ?? this.publicationId,
      recordJson: recordJson ?? this.recordJson,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (publicationId.present) {
      map['publication_id'] = Variable<String>(publicationId.value);
    }
    if (recordJson.present) {
      map['record_json'] = Variable<String>(recordJson.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('StoredKavitaSyncsCompanion(')
          ..write('publicationId: $publicationId, ')
          ..write('recordJson: $recordJson, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $StoredReadingBookmarksTable extends StoredReadingBookmarks
    with TableInfo<$StoredReadingBookmarksTable, StoredReadingBookmark> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $StoredReadingBookmarksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _publicationIdMeta = const VerificationMeta(
    'publicationId',
  );
  @override
  late final GeneratedColumn<String> publicationId = GeneratedColumn<String>(
    'publication_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _locatorTypeMeta = const VerificationMeta(
    'locatorType',
  );
  @override
  late final GeneratedColumn<String> locatorType = GeneratedColumn<String>(
    'locator_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _locatorValueMeta = const VerificationMeta(
    'locatorValue',
  );
  @override
  late final GeneratedColumn<String> locatorValue = GeneratedColumn<String>(
    'locator_value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    publicationId,
    name,
    locatorType,
    locatorValue,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'stored_reading_bookmarks';
  @override
  VerificationContext validateIntegrity(
    Insertable<StoredReadingBookmark> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('publication_id')) {
      context.handle(
        _publicationIdMeta,
        publicationId.isAcceptableOrUnknown(
          data['publication_id']!,
          _publicationIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_publicationIdMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('locator_type')) {
      context.handle(
        _locatorTypeMeta,
        locatorType.isAcceptableOrUnknown(
          data['locator_type']!,
          _locatorTypeMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_locatorTypeMeta);
    }
    if (data.containsKey('locator_value')) {
      context.handle(
        _locatorValueMeta,
        locatorValue.isAcceptableOrUnknown(
          data['locator_value']!,
          _locatorValueMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_locatorValueMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  StoredReadingBookmark map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return StoredReadingBookmark(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      publicationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}publication_id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      locatorType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}locator_type'],
      )!,
      locatorValue: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}locator_value'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $StoredReadingBookmarksTable createAlias(String alias) {
    return $StoredReadingBookmarksTable(attachedDatabase, alias);
  }
}

class StoredReadingBookmark extends DataClass
    implements Insertable<StoredReadingBookmark> {
  final String id;
  final String publicationId;
  final String name;
  final String locatorType;
  final String locatorValue;
  final DateTime createdAt;
  const StoredReadingBookmark({
    required this.id,
    required this.publicationId,
    required this.name,
    required this.locatorType,
    required this.locatorValue,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['publication_id'] = Variable<String>(publicationId);
    map['name'] = Variable<String>(name);
    map['locator_type'] = Variable<String>(locatorType);
    map['locator_value'] = Variable<String>(locatorValue);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  StoredReadingBookmarksCompanion toCompanion(bool nullToAbsent) {
    return StoredReadingBookmarksCompanion(
      id: Value(id),
      publicationId: Value(publicationId),
      name: Value(name),
      locatorType: Value(locatorType),
      locatorValue: Value(locatorValue),
      createdAt: Value(createdAt),
    );
  }

  factory StoredReadingBookmark.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return StoredReadingBookmark(
      id: serializer.fromJson<String>(json['id']),
      publicationId: serializer.fromJson<String>(json['publicationId']),
      name: serializer.fromJson<String>(json['name']),
      locatorType: serializer.fromJson<String>(json['locatorType']),
      locatorValue: serializer.fromJson<String>(json['locatorValue']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'publicationId': serializer.toJson<String>(publicationId),
      'name': serializer.toJson<String>(name),
      'locatorType': serializer.toJson<String>(locatorType),
      'locatorValue': serializer.toJson<String>(locatorValue),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  StoredReadingBookmark copyWith({
    String? id,
    String? publicationId,
    String? name,
    String? locatorType,
    String? locatorValue,
    DateTime? createdAt,
  }) => StoredReadingBookmark(
    id: id ?? this.id,
    publicationId: publicationId ?? this.publicationId,
    name: name ?? this.name,
    locatorType: locatorType ?? this.locatorType,
    locatorValue: locatorValue ?? this.locatorValue,
    createdAt: createdAt ?? this.createdAt,
  );
  StoredReadingBookmark copyWithCompanion(
    StoredReadingBookmarksCompanion data,
  ) {
    return StoredReadingBookmark(
      id: data.id.present ? data.id.value : this.id,
      publicationId: data.publicationId.present
          ? data.publicationId.value
          : this.publicationId,
      name: data.name.present ? data.name.value : this.name,
      locatorType: data.locatorType.present
          ? data.locatorType.value
          : this.locatorType,
      locatorValue: data.locatorValue.present
          ? data.locatorValue.value
          : this.locatorValue,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('StoredReadingBookmark(')
          ..write('id: $id, ')
          ..write('publicationId: $publicationId, ')
          ..write('name: $name, ')
          ..write('locatorType: $locatorType, ')
          ..write('locatorValue: $locatorValue, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    publicationId,
    name,
    locatorType,
    locatorValue,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StoredReadingBookmark &&
          other.id == this.id &&
          other.publicationId == this.publicationId &&
          other.name == this.name &&
          other.locatorType == this.locatorType &&
          other.locatorValue == this.locatorValue &&
          other.createdAt == this.createdAt);
}

class StoredReadingBookmarksCompanion
    extends UpdateCompanion<StoredReadingBookmark> {
  final Value<String> id;
  final Value<String> publicationId;
  final Value<String> name;
  final Value<String> locatorType;
  final Value<String> locatorValue;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const StoredReadingBookmarksCompanion({
    this.id = const Value.absent(),
    this.publicationId = const Value.absent(),
    this.name = const Value.absent(),
    this.locatorType = const Value.absent(),
    this.locatorValue = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  StoredReadingBookmarksCompanion.insert({
    required String id,
    required String publicationId,
    required String name,
    required String locatorType,
    required String locatorValue,
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       publicationId = Value(publicationId),
       name = Value(name),
       locatorType = Value(locatorType),
       locatorValue = Value(locatorValue),
       createdAt = Value(createdAt);
  static Insertable<StoredReadingBookmark> custom({
    Expression<String>? id,
    Expression<String>? publicationId,
    Expression<String>? name,
    Expression<String>? locatorType,
    Expression<String>? locatorValue,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (publicationId != null) 'publication_id': publicationId,
      if (name != null) 'name': name,
      if (locatorType != null) 'locator_type': locatorType,
      if (locatorValue != null) 'locator_value': locatorValue,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  StoredReadingBookmarksCompanion copyWith({
    Value<String>? id,
    Value<String>? publicationId,
    Value<String>? name,
    Value<String>? locatorType,
    Value<String>? locatorValue,
    Value<DateTime>? createdAt,
    Value<int>? rowid,
  }) {
    return StoredReadingBookmarksCompanion(
      id: id ?? this.id,
      publicationId: publicationId ?? this.publicationId,
      name: name ?? this.name,
      locatorType: locatorType ?? this.locatorType,
      locatorValue: locatorValue ?? this.locatorValue,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (publicationId.present) {
      map['publication_id'] = Variable<String>(publicationId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (locatorType.present) {
      map['locator_type'] = Variable<String>(locatorType.value);
    }
    if (locatorValue.present) {
      map['locator_value'] = Variable<String>(locatorValue.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('StoredReadingBookmarksCompanion(')
          ..write('id: $id, ')
          ..write('publicationId: $publicationId, ')
          ..write('name: $name, ')
          ..write('locatorType: $locatorType, ')
          ..write('locatorValue: $locatorValue, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $StoredReadingAnnotationsTable extends StoredReadingAnnotations
    with TableInfo<$StoredReadingAnnotationsTable, StoredReadingAnnotation> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $StoredReadingAnnotationsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _publicationIdMeta = const VerificationMeta(
    'publicationId',
  );
  @override
  late final GeneratedColumn<String> publicationId = GeneratedColumn<String>(
    'publication_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _locatorTypeMeta = const VerificationMeta(
    'locatorType',
  );
  @override
  late final GeneratedColumn<String> locatorType = GeneratedColumn<String>(
    'locator_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _locatorValueMeta = const VerificationMeta(
    'locatorValue',
  );
  @override
  late final GeneratedColumn<String> locatorValue = GeneratedColumn<String>(
    'locator_value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _quoteMeta = const VerificationMeta('quote');
  @override
  late final GeneratedColumn<String> quote = GeneratedColumn<String>(
    'quote',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _anchorProofMeta = const VerificationMeta(
    'anchorProof',
  );
  @override
  late final GeneratedColumn<String> anchorProof = GeneratedColumn<String>(
    'anchor_proof',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _colorMeta = const VerificationMeta('color');
  @override
  late final GeneratedColumn<String> color = GeneratedColumn<String>(
    'color',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
    'note',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    publicationId,
    locatorType,
    locatorValue,
    quote,
    anchorProof,
    color,
    note,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'stored_reading_annotations';
  @override
  VerificationContext validateIntegrity(
    Insertable<StoredReadingAnnotation> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('publication_id')) {
      context.handle(
        _publicationIdMeta,
        publicationId.isAcceptableOrUnknown(
          data['publication_id']!,
          _publicationIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_publicationIdMeta);
    }
    if (data.containsKey('locator_type')) {
      context.handle(
        _locatorTypeMeta,
        locatorType.isAcceptableOrUnknown(
          data['locator_type']!,
          _locatorTypeMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_locatorTypeMeta);
    }
    if (data.containsKey('locator_value')) {
      context.handle(
        _locatorValueMeta,
        locatorValue.isAcceptableOrUnknown(
          data['locator_value']!,
          _locatorValueMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_locatorValueMeta);
    }
    if (data.containsKey('quote')) {
      context.handle(
        _quoteMeta,
        quote.isAcceptableOrUnknown(data['quote']!, _quoteMeta),
      );
    } else if (isInserting) {
      context.missing(_quoteMeta);
    }
    if (data.containsKey('anchor_proof')) {
      context.handle(
        _anchorProofMeta,
        anchorProof.isAcceptableOrUnknown(
          data['anchor_proof']!,
          _anchorProofMeta,
        ),
      );
    }
    if (data.containsKey('color')) {
      context.handle(
        _colorMeta,
        color.isAcceptableOrUnknown(data['color']!, _colorMeta),
      );
    } else if (isInserting) {
      context.missing(_colorMeta);
    }
    if (data.containsKey('note')) {
      context.handle(
        _noteMeta,
        note.isAcceptableOrUnknown(data['note']!, _noteMeta),
      );
    } else if (isInserting) {
      context.missing(_noteMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  StoredReadingAnnotation map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return StoredReadingAnnotation(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      publicationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}publication_id'],
      )!,
      locatorType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}locator_type'],
      )!,
      locatorValue: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}locator_value'],
      )!,
      quote: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}quote'],
      )!,
      anchorProof: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}anchor_proof'],
      ),
      color: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}color'],
      )!,
      note: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $StoredReadingAnnotationsTable createAlias(String alias) {
    return $StoredReadingAnnotationsTable(attachedDatabase, alias);
  }
}

class StoredReadingAnnotation extends DataClass
    implements Insertable<StoredReadingAnnotation> {
  final String id;
  final String publicationId;
  final String locatorType;
  final String locatorValue;
  final String quote;
  final String? anchorProof;
  final String color;
  final String note;
  final DateTime createdAt;
  final DateTime updatedAt;
  const StoredReadingAnnotation({
    required this.id,
    required this.publicationId,
    required this.locatorType,
    required this.locatorValue,
    required this.quote,
    this.anchorProof,
    required this.color,
    required this.note,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['publication_id'] = Variable<String>(publicationId);
    map['locator_type'] = Variable<String>(locatorType);
    map['locator_value'] = Variable<String>(locatorValue);
    map['quote'] = Variable<String>(quote);
    if (!nullToAbsent || anchorProof != null) {
      map['anchor_proof'] = Variable<String>(anchorProof);
    }
    map['color'] = Variable<String>(color);
    map['note'] = Variable<String>(note);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  StoredReadingAnnotationsCompanion toCompanion(bool nullToAbsent) {
    return StoredReadingAnnotationsCompanion(
      id: Value(id),
      publicationId: Value(publicationId),
      locatorType: Value(locatorType),
      locatorValue: Value(locatorValue),
      quote: Value(quote),
      anchorProof: anchorProof == null && nullToAbsent
          ? const Value.absent()
          : Value(anchorProof),
      color: Value(color),
      note: Value(note),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory StoredReadingAnnotation.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return StoredReadingAnnotation(
      id: serializer.fromJson<String>(json['id']),
      publicationId: serializer.fromJson<String>(json['publicationId']),
      locatorType: serializer.fromJson<String>(json['locatorType']),
      locatorValue: serializer.fromJson<String>(json['locatorValue']),
      quote: serializer.fromJson<String>(json['quote']),
      anchorProof: serializer.fromJson<String?>(json['anchorProof']),
      color: serializer.fromJson<String>(json['color']),
      note: serializer.fromJson<String>(json['note']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'publicationId': serializer.toJson<String>(publicationId),
      'locatorType': serializer.toJson<String>(locatorType),
      'locatorValue': serializer.toJson<String>(locatorValue),
      'quote': serializer.toJson<String>(quote),
      'anchorProof': serializer.toJson<String?>(anchorProof),
      'color': serializer.toJson<String>(color),
      'note': serializer.toJson<String>(note),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  StoredReadingAnnotation copyWith({
    String? id,
    String? publicationId,
    String? locatorType,
    String? locatorValue,
    String? quote,
    Value<String?> anchorProof = const Value.absent(),
    String? color,
    String? note,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => StoredReadingAnnotation(
    id: id ?? this.id,
    publicationId: publicationId ?? this.publicationId,
    locatorType: locatorType ?? this.locatorType,
    locatorValue: locatorValue ?? this.locatorValue,
    quote: quote ?? this.quote,
    anchorProof: anchorProof.present ? anchorProof.value : this.anchorProof,
    color: color ?? this.color,
    note: note ?? this.note,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  StoredReadingAnnotation copyWithCompanion(
    StoredReadingAnnotationsCompanion data,
  ) {
    return StoredReadingAnnotation(
      id: data.id.present ? data.id.value : this.id,
      publicationId: data.publicationId.present
          ? data.publicationId.value
          : this.publicationId,
      locatorType: data.locatorType.present
          ? data.locatorType.value
          : this.locatorType,
      locatorValue: data.locatorValue.present
          ? data.locatorValue.value
          : this.locatorValue,
      quote: data.quote.present ? data.quote.value : this.quote,
      anchorProof: data.anchorProof.present
          ? data.anchorProof.value
          : this.anchorProof,
      color: data.color.present ? data.color.value : this.color,
      note: data.note.present ? data.note.value : this.note,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('StoredReadingAnnotation(')
          ..write('id: $id, ')
          ..write('publicationId: $publicationId, ')
          ..write('locatorType: $locatorType, ')
          ..write('locatorValue: $locatorValue, ')
          ..write('quote: $quote, ')
          ..write('anchorProof: $anchorProof, ')
          ..write('color: $color, ')
          ..write('note: $note, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    publicationId,
    locatorType,
    locatorValue,
    quote,
    anchorProof,
    color,
    note,
    createdAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StoredReadingAnnotation &&
          other.id == this.id &&
          other.publicationId == this.publicationId &&
          other.locatorType == this.locatorType &&
          other.locatorValue == this.locatorValue &&
          other.quote == this.quote &&
          other.anchorProof == this.anchorProof &&
          other.color == this.color &&
          other.note == this.note &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class StoredReadingAnnotationsCompanion
    extends UpdateCompanion<StoredReadingAnnotation> {
  final Value<String> id;
  final Value<String> publicationId;
  final Value<String> locatorType;
  final Value<String> locatorValue;
  final Value<String> quote;
  final Value<String?> anchorProof;
  final Value<String> color;
  final Value<String> note;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const StoredReadingAnnotationsCompanion({
    this.id = const Value.absent(),
    this.publicationId = const Value.absent(),
    this.locatorType = const Value.absent(),
    this.locatorValue = const Value.absent(),
    this.quote = const Value.absent(),
    this.anchorProof = const Value.absent(),
    this.color = const Value.absent(),
    this.note = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  StoredReadingAnnotationsCompanion.insert({
    required String id,
    required String publicationId,
    required String locatorType,
    required String locatorValue,
    required String quote,
    this.anchorProof = const Value.absent(),
    required String color,
    required String note,
    required DateTime createdAt,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       publicationId = Value(publicationId),
       locatorType = Value(locatorType),
       locatorValue = Value(locatorValue),
       quote = Value(quote),
       color = Value(color),
       note = Value(note),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<StoredReadingAnnotation> custom({
    Expression<String>? id,
    Expression<String>? publicationId,
    Expression<String>? locatorType,
    Expression<String>? locatorValue,
    Expression<String>? quote,
    Expression<String>? anchorProof,
    Expression<String>? color,
    Expression<String>? note,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (publicationId != null) 'publication_id': publicationId,
      if (locatorType != null) 'locator_type': locatorType,
      if (locatorValue != null) 'locator_value': locatorValue,
      if (quote != null) 'quote': quote,
      if (anchorProof != null) 'anchor_proof': anchorProof,
      if (color != null) 'color': color,
      if (note != null) 'note': note,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  StoredReadingAnnotationsCompanion copyWith({
    Value<String>? id,
    Value<String>? publicationId,
    Value<String>? locatorType,
    Value<String>? locatorValue,
    Value<String>? quote,
    Value<String?>? anchorProof,
    Value<String>? color,
    Value<String>? note,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return StoredReadingAnnotationsCompanion(
      id: id ?? this.id,
      publicationId: publicationId ?? this.publicationId,
      locatorType: locatorType ?? this.locatorType,
      locatorValue: locatorValue ?? this.locatorValue,
      quote: quote ?? this.quote,
      anchorProof: anchorProof ?? this.anchorProof,
      color: color ?? this.color,
      note: note ?? this.note,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (publicationId.present) {
      map['publication_id'] = Variable<String>(publicationId.value);
    }
    if (locatorType.present) {
      map['locator_type'] = Variable<String>(locatorType.value);
    }
    if (locatorValue.present) {
      map['locator_value'] = Variable<String>(locatorValue.value);
    }
    if (quote.present) {
      map['quote'] = Variable<String>(quote.value);
    }
    if (anchorProof.present) {
      map['anchor_proof'] = Variable<String>(anchorProof.value);
    }
    if (color.present) {
      map['color'] = Variable<String>(color.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('StoredReadingAnnotationsCompanion(')
          ..write('id: $id, ')
          ..write('publicationId: $publicationId, ')
          ..write('locatorType: $locatorType, ')
          ..write('locatorValue: $locatorValue, ')
          ..write('quote: $quote, ')
          ..write('anchorProof: $anchorProof, ')
          ..write('color: $color, ')
          ..write('note: $note, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $StoredPublicationAssetsTable extends StoredPublicationAssets
    with TableInfo<$StoredPublicationAssetsTable, StoredPublicationAsset> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $StoredPublicationAssetsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _publicationIdMeta = const VerificationMeta(
    'publicationId',
  );
  @override
  late final GeneratedColumn<String> publicationId = GeneratedColumn<String>(
    'publication_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _locationMeta = const VerificationMeta(
    'location',
  );
  @override
  late final GeneratedColumn<String> location = GeneratedColumn<String>(
    'location',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _mediaTypeMeta = const VerificationMeta(
    'mediaType',
  );
  @override
  late final GeneratedColumn<String> mediaType = GeneratedColumn<String>(
    'media_type',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    publicationId,
    kind,
    location,
    mediaType,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'stored_publication_assets';
  @override
  VerificationContext validateIntegrity(
    Insertable<StoredPublicationAsset> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('publication_id')) {
      context.handle(
        _publicationIdMeta,
        publicationId.isAcceptableOrUnknown(
          data['publication_id']!,
          _publicationIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_publicationIdMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('location')) {
      context.handle(
        _locationMeta,
        location.isAcceptableOrUnknown(data['location']!, _locationMeta),
      );
    } else if (isInserting) {
      context.missing(_locationMeta);
    }
    if (data.containsKey('media_type')) {
      context.handle(
        _mediaTypeMeta,
        mediaType.isAcceptableOrUnknown(data['media_type']!, _mediaTypeMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  StoredPublicationAsset map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return StoredPublicationAsset(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      publicationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}publication_id'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      location: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}location'],
      )!,
      mediaType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}media_type'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $StoredPublicationAssetsTable createAlias(String alias) {
    return $StoredPublicationAssetsTable(attachedDatabase, alias);
  }
}

class StoredPublicationAsset extends DataClass
    implements Insertable<StoredPublicationAsset> {
  final String id;
  final String publicationId;
  final String kind;
  final String location;
  final String? mediaType;
  final DateTime createdAt;
  const StoredPublicationAsset({
    required this.id,
    required this.publicationId,
    required this.kind,
    required this.location,
    this.mediaType,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['publication_id'] = Variable<String>(publicationId);
    map['kind'] = Variable<String>(kind);
    map['location'] = Variable<String>(location);
    if (!nullToAbsent || mediaType != null) {
      map['media_type'] = Variable<String>(mediaType);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  StoredPublicationAssetsCompanion toCompanion(bool nullToAbsent) {
    return StoredPublicationAssetsCompanion(
      id: Value(id),
      publicationId: Value(publicationId),
      kind: Value(kind),
      location: Value(location),
      mediaType: mediaType == null && nullToAbsent
          ? const Value.absent()
          : Value(mediaType),
      createdAt: Value(createdAt),
    );
  }

  factory StoredPublicationAsset.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return StoredPublicationAsset(
      id: serializer.fromJson<String>(json['id']),
      publicationId: serializer.fromJson<String>(json['publicationId']),
      kind: serializer.fromJson<String>(json['kind']),
      location: serializer.fromJson<String>(json['location']),
      mediaType: serializer.fromJson<String?>(json['mediaType']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'publicationId': serializer.toJson<String>(publicationId),
      'kind': serializer.toJson<String>(kind),
      'location': serializer.toJson<String>(location),
      'mediaType': serializer.toJson<String?>(mediaType),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  StoredPublicationAsset copyWith({
    String? id,
    String? publicationId,
    String? kind,
    String? location,
    Value<String?> mediaType = const Value.absent(),
    DateTime? createdAt,
  }) => StoredPublicationAsset(
    id: id ?? this.id,
    publicationId: publicationId ?? this.publicationId,
    kind: kind ?? this.kind,
    location: location ?? this.location,
    mediaType: mediaType.present ? mediaType.value : this.mediaType,
    createdAt: createdAt ?? this.createdAt,
  );
  StoredPublicationAsset copyWithCompanion(
    StoredPublicationAssetsCompanion data,
  ) {
    return StoredPublicationAsset(
      id: data.id.present ? data.id.value : this.id,
      publicationId: data.publicationId.present
          ? data.publicationId.value
          : this.publicationId,
      kind: data.kind.present ? data.kind.value : this.kind,
      location: data.location.present ? data.location.value : this.location,
      mediaType: data.mediaType.present ? data.mediaType.value : this.mediaType,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('StoredPublicationAsset(')
          ..write('id: $id, ')
          ..write('publicationId: $publicationId, ')
          ..write('kind: $kind, ')
          ..write('location: $location, ')
          ..write('mediaType: $mediaType, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, publicationId, kind, location, mediaType, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StoredPublicationAsset &&
          other.id == this.id &&
          other.publicationId == this.publicationId &&
          other.kind == this.kind &&
          other.location == this.location &&
          other.mediaType == this.mediaType &&
          other.createdAt == this.createdAt);
}

class StoredPublicationAssetsCompanion
    extends UpdateCompanion<StoredPublicationAsset> {
  final Value<String> id;
  final Value<String> publicationId;
  final Value<String> kind;
  final Value<String> location;
  final Value<String?> mediaType;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const StoredPublicationAssetsCompanion({
    this.id = const Value.absent(),
    this.publicationId = const Value.absent(),
    this.kind = const Value.absent(),
    this.location = const Value.absent(),
    this.mediaType = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  StoredPublicationAssetsCompanion.insert({
    required String id,
    required String publicationId,
    required String kind,
    required String location,
    this.mediaType = const Value.absent(),
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       publicationId = Value(publicationId),
       kind = Value(kind),
       location = Value(location),
       createdAt = Value(createdAt);
  static Insertable<StoredPublicationAsset> custom({
    Expression<String>? id,
    Expression<String>? publicationId,
    Expression<String>? kind,
    Expression<String>? location,
    Expression<String>? mediaType,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (publicationId != null) 'publication_id': publicationId,
      if (kind != null) 'kind': kind,
      if (location != null) 'location': location,
      if (mediaType != null) 'media_type': mediaType,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  StoredPublicationAssetsCompanion copyWith({
    Value<String>? id,
    Value<String>? publicationId,
    Value<String>? kind,
    Value<String>? location,
    Value<String?>? mediaType,
    Value<DateTime>? createdAt,
    Value<int>? rowid,
  }) {
    return StoredPublicationAssetsCompanion(
      id: id ?? this.id,
      publicationId: publicationId ?? this.publicationId,
      kind: kind ?? this.kind,
      location: location ?? this.location,
      mediaType: mediaType ?? this.mediaType,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (publicationId.present) {
      map['publication_id'] = Variable<String>(publicationId.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (location.present) {
      map['location'] = Variable<String>(location.value);
    }
    if (mediaType.present) {
      map['media_type'] = Variable<String>(mediaType.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('StoredPublicationAssetsCompanion(')
          ..write('id: $id, ')
          ..write('publicationId: $publicationId, ')
          ..write('kind: $kind, ')
          ..write('location: $location, ')
          ..write('mediaType: $mediaType, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $StoredBookCollectionsTable extends StoredBookCollections
    with TableInfo<$StoredBookCollectionsTable, StoredBookCollection> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $StoredBookCollectionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _descriptionMeta = const VerificationMeta(
    'description',
  );
  @override
  late final GeneratedColumn<String> description = GeneratedColumn<String>(
    'description',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _coverUriMeta = const VerificationMeta(
    'coverUri',
  );
  @override
  late final GeneratedColumn<String> coverUri = GeneratedColumn<String>(
    'cover_uri',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    kind,
    description,
    coverUri,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'stored_book_collections';
  @override
  VerificationContext validateIntegrity(
    Insertable<StoredBookCollection> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('description')) {
      context.handle(
        _descriptionMeta,
        description.isAcceptableOrUnknown(
          data['description']!,
          _descriptionMeta,
        ),
      );
    }
    if (data.containsKey('cover_uri')) {
      context.handle(
        _coverUriMeta,
        coverUri.isAcceptableOrUnknown(data['cover_uri']!, _coverUriMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  StoredBookCollection map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return StoredBookCollection(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      description: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}description'],
      ),
      coverUri: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cover_uri'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $StoredBookCollectionsTable createAlias(String alias) {
    return $StoredBookCollectionsTable(attachedDatabase, alias);
  }
}

class StoredBookCollection extends DataClass
    implements Insertable<StoredBookCollection> {
  final String id;
  final String name;
  final String kind;
  final String? description;
  final String? coverUri;
  final DateTime createdAt;
  final DateTime updatedAt;
  const StoredBookCollection({
    required this.id,
    required this.name,
    required this.kind,
    this.description,
    this.coverUri,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['kind'] = Variable<String>(kind);
    if (!nullToAbsent || description != null) {
      map['description'] = Variable<String>(description);
    }
    if (!nullToAbsent || coverUri != null) {
      map['cover_uri'] = Variable<String>(coverUri);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  StoredBookCollectionsCompanion toCompanion(bool nullToAbsent) {
    return StoredBookCollectionsCompanion(
      id: Value(id),
      name: Value(name),
      kind: Value(kind),
      description: description == null && nullToAbsent
          ? const Value.absent()
          : Value(description),
      coverUri: coverUri == null && nullToAbsent
          ? const Value.absent()
          : Value(coverUri),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory StoredBookCollection.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return StoredBookCollection(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      kind: serializer.fromJson<String>(json['kind']),
      description: serializer.fromJson<String?>(json['description']),
      coverUri: serializer.fromJson<String?>(json['coverUri']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'kind': serializer.toJson<String>(kind),
      'description': serializer.toJson<String?>(description),
      'coverUri': serializer.toJson<String?>(coverUri),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  StoredBookCollection copyWith({
    String? id,
    String? name,
    String? kind,
    Value<String?> description = const Value.absent(),
    Value<String?> coverUri = const Value.absent(),
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => StoredBookCollection(
    id: id ?? this.id,
    name: name ?? this.name,
    kind: kind ?? this.kind,
    description: description.present ? description.value : this.description,
    coverUri: coverUri.present ? coverUri.value : this.coverUri,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  StoredBookCollection copyWithCompanion(StoredBookCollectionsCompanion data) {
    return StoredBookCollection(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      kind: data.kind.present ? data.kind.value : this.kind,
      description: data.description.present
          ? data.description.value
          : this.description,
      coverUri: data.coverUri.present ? data.coverUri.value : this.coverUri,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('StoredBookCollection(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('kind: $kind, ')
          ..write('description: $description, ')
          ..write('coverUri: $coverUri, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, name, kind, description, coverUri, createdAt, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StoredBookCollection &&
          other.id == this.id &&
          other.name == this.name &&
          other.kind == this.kind &&
          other.description == this.description &&
          other.coverUri == this.coverUri &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class StoredBookCollectionsCompanion
    extends UpdateCompanion<StoredBookCollection> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> kind;
  final Value<String?> description;
  final Value<String?> coverUri;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const StoredBookCollectionsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.kind = const Value.absent(),
    this.description = const Value.absent(),
    this.coverUri = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  StoredBookCollectionsCompanion.insert({
    required String id,
    required String name,
    required String kind,
    this.description = const Value.absent(),
    this.coverUri = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       kind = Value(kind),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<StoredBookCollection> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? kind,
    Expression<String>? description,
    Expression<String>? coverUri,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (kind != null) 'kind': kind,
      if (description != null) 'description': description,
      if (coverUri != null) 'cover_uri': coverUri,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  StoredBookCollectionsCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String>? kind,
    Value<String?>? description,
    Value<String?>? coverUri,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return StoredBookCollectionsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      kind: kind ?? this.kind,
      description: description ?? this.description,
      coverUri: coverUri ?? this.coverUri,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (description.present) {
      map['description'] = Variable<String>(description.value);
    }
    if (coverUri.present) {
      map['cover_uri'] = Variable<String>(coverUri.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('StoredBookCollectionsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('kind: $kind, ')
          ..write('description: $description, ')
          ..write('coverUri: $coverUri, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $StoredCollectionPublicationsTable extends StoredCollectionPublications
    with
        TableInfo<
          $StoredCollectionPublicationsTable,
          StoredCollectionPublication
        > {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $StoredCollectionPublicationsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _collectionIdMeta = const VerificationMeta(
    'collectionId',
  );
  @override
  late final GeneratedColumn<String> collectionId = GeneratedColumn<String>(
    'collection_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _publicationIdMeta = const VerificationMeta(
    'publicationId',
  );
  @override
  late final GeneratedColumn<String> publicationId = GeneratedColumn<String>(
    'publication_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    collectionId,
    publicationId,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'stored_collection_publications';
  @override
  VerificationContext validateIntegrity(
    Insertable<StoredCollectionPublication> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('collection_id')) {
      context.handle(
        _collectionIdMeta,
        collectionId.isAcceptableOrUnknown(
          data['collection_id']!,
          _collectionIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_collectionIdMeta);
    }
    if (data.containsKey('publication_id')) {
      context.handle(
        _publicationIdMeta,
        publicationId.isAcceptableOrUnknown(
          data['publication_id']!,
          _publicationIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_publicationIdMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {collectionId, publicationId};
  @override
  StoredCollectionPublication map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return StoredCollectionPublication(
      collectionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}collection_id'],
      )!,
      publicationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}publication_id'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $StoredCollectionPublicationsTable createAlias(String alias) {
    return $StoredCollectionPublicationsTable(attachedDatabase, alias);
  }
}

class StoredCollectionPublication extends DataClass
    implements Insertable<StoredCollectionPublication> {
  final String collectionId;
  final String publicationId;
  final DateTime createdAt;
  const StoredCollectionPublication({
    required this.collectionId,
    required this.publicationId,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['collection_id'] = Variable<String>(collectionId);
    map['publication_id'] = Variable<String>(publicationId);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  StoredCollectionPublicationsCompanion toCompanion(bool nullToAbsent) {
    return StoredCollectionPublicationsCompanion(
      collectionId: Value(collectionId),
      publicationId: Value(publicationId),
      createdAt: Value(createdAt),
    );
  }

  factory StoredCollectionPublication.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return StoredCollectionPublication(
      collectionId: serializer.fromJson<String>(json['collectionId']),
      publicationId: serializer.fromJson<String>(json['publicationId']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'collectionId': serializer.toJson<String>(collectionId),
      'publicationId': serializer.toJson<String>(publicationId),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  StoredCollectionPublication copyWith({
    String? collectionId,
    String? publicationId,
    DateTime? createdAt,
  }) => StoredCollectionPublication(
    collectionId: collectionId ?? this.collectionId,
    publicationId: publicationId ?? this.publicationId,
    createdAt: createdAt ?? this.createdAt,
  );
  StoredCollectionPublication copyWithCompanion(
    StoredCollectionPublicationsCompanion data,
  ) {
    return StoredCollectionPublication(
      collectionId: data.collectionId.present
          ? data.collectionId.value
          : this.collectionId,
      publicationId: data.publicationId.present
          ? data.publicationId.value
          : this.publicationId,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('StoredCollectionPublication(')
          ..write('collectionId: $collectionId, ')
          ..write('publicationId: $publicationId, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(collectionId, publicationId, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StoredCollectionPublication &&
          other.collectionId == this.collectionId &&
          other.publicationId == this.publicationId &&
          other.createdAt == this.createdAt);
}

class StoredCollectionPublicationsCompanion
    extends UpdateCompanion<StoredCollectionPublication> {
  final Value<String> collectionId;
  final Value<String> publicationId;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const StoredCollectionPublicationsCompanion({
    this.collectionId = const Value.absent(),
    this.publicationId = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  StoredCollectionPublicationsCompanion.insert({
    required String collectionId,
    required String publicationId,
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  }) : collectionId = Value(collectionId),
       publicationId = Value(publicationId),
       createdAt = Value(createdAt);
  static Insertable<StoredCollectionPublication> custom({
    Expression<String>? collectionId,
    Expression<String>? publicationId,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (collectionId != null) 'collection_id': collectionId,
      if (publicationId != null) 'publication_id': publicationId,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  StoredCollectionPublicationsCompanion copyWith({
    Value<String>? collectionId,
    Value<String>? publicationId,
    Value<DateTime>? createdAt,
    Value<int>? rowid,
  }) {
    return StoredCollectionPublicationsCompanion(
      collectionId: collectionId ?? this.collectionId,
      publicationId: publicationId ?? this.publicationId,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (collectionId.present) {
      map['collection_id'] = Variable<String>(collectionId.value);
    }
    if (publicationId.present) {
      map['publication_id'] = Variable<String>(publicationId.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('StoredCollectionPublicationsCompanion(')
          ..write('collectionId: $collectionId, ')
          ..write('publicationId: $publicationId, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $StoredBackupRestoresTable extends StoredBackupRestores
    with TableInfo<$StoredBackupRestoresTable, StoredBackupRestore> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $StoredBackupRestoresTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _pendingJsonMeta = const VerificationMeta(
    'pendingJson',
  );
  @override
  late final GeneratedColumn<String> pendingJson = GeneratedColumn<String>(
    'pending_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, pendingJson, createdAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'stored_backup_restores';
  @override
  VerificationContext validateIntegrity(
    Insertable<StoredBackupRestore> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('pending_json')) {
      context.handle(
        _pendingJsonMeta,
        pendingJson.isAcceptableOrUnknown(
          data['pending_json']!,
          _pendingJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_pendingJsonMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  StoredBackupRestore map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return StoredBackupRestore(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      pendingJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}pending_json'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $StoredBackupRestoresTable createAlias(String alias) {
    return $StoredBackupRestoresTable(attachedDatabase, alias);
  }
}

class StoredBackupRestore extends DataClass
    implements Insertable<StoredBackupRestore> {
  final String id;
  final String pendingJson;
  final DateTime createdAt;
  const StoredBackupRestore({
    required this.id,
    required this.pendingJson,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['pending_json'] = Variable<String>(pendingJson);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  StoredBackupRestoresCompanion toCompanion(bool nullToAbsent) {
    return StoredBackupRestoresCompanion(
      id: Value(id),
      pendingJson: Value(pendingJson),
      createdAt: Value(createdAt),
    );
  }

  factory StoredBackupRestore.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return StoredBackupRestore(
      id: serializer.fromJson<String>(json['id']),
      pendingJson: serializer.fromJson<String>(json['pendingJson']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'pendingJson': serializer.toJson<String>(pendingJson),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  StoredBackupRestore copyWith({
    String? id,
    String? pendingJson,
    DateTime? createdAt,
  }) => StoredBackupRestore(
    id: id ?? this.id,
    pendingJson: pendingJson ?? this.pendingJson,
    createdAt: createdAt ?? this.createdAt,
  );
  StoredBackupRestore copyWithCompanion(StoredBackupRestoresCompanion data) {
    return StoredBackupRestore(
      id: data.id.present ? data.id.value : this.id,
      pendingJson: data.pendingJson.present
          ? data.pendingJson.value
          : this.pendingJson,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('StoredBackupRestore(')
          ..write('id: $id, ')
          ..write('pendingJson: $pendingJson, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, pendingJson, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StoredBackupRestore &&
          other.id == this.id &&
          other.pendingJson == this.pendingJson &&
          other.createdAt == this.createdAt);
}

class StoredBackupRestoresCompanion
    extends UpdateCompanion<StoredBackupRestore> {
  final Value<String> id;
  final Value<String> pendingJson;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const StoredBackupRestoresCompanion({
    this.id = const Value.absent(),
    this.pendingJson = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  StoredBackupRestoresCompanion.insert({
    required String id,
    required String pendingJson,
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       pendingJson = Value(pendingJson),
       createdAt = Value(createdAt);
  static Insertable<StoredBackupRestore> custom({
    Expression<String>? id,
    Expression<String>? pendingJson,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (pendingJson != null) 'pending_json': pendingJson,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  StoredBackupRestoresCompanion copyWith({
    Value<String>? id,
    Value<String>? pendingJson,
    Value<DateTime>? createdAt,
    Value<int>? rowid,
  }) {
    return StoredBackupRestoresCompanion(
      id: id ?? this.id,
      pendingJson: pendingJson ?? this.pendingJson,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (pendingJson.present) {
      map['pending_json'] = Variable<String>(pendingJson.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('StoredBackupRestoresCompanion(')
          ..write('id: $id, ')
          ..write('pendingJson: $pendingJson, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $StoredReadingSessionsTable extends StoredReadingSessions
    with TableInfo<$StoredReadingSessionsTable, StoredReadingSession> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $StoredReadingSessionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _publicationIdMeta = const VerificationMeta(
    'publicationId',
  );
  @override
  late final GeneratedColumn<String> publicationId = GeneratedColumn<String>(
    'publication_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _generationMeta = const VerificationMeta(
    'generation',
  );
  @override
  late final GeneratedColumn<int> generation = GeneratedColumn<int>(
    'generation',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _startedAtMeta = const VerificationMeta(
    'startedAt',
  );
  @override
  late final GeneratedColumn<DateTime> startedAt = GeneratedColumn<DateTime>(
    'started_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _durationMsMeta = const VerificationMeta(
    'durationMs',
  );
  @override
  late final GeneratedColumn<int> durationMs = GeneratedColumn<int>(
    'duration_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _pagesReadMeta = const VerificationMeta(
    'pagesRead',
  );
  @override
  late final GeneratedColumn<int> pagesRead = GeneratedColumn<int>(
    'pages_read',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _pageIndexMeta = const VerificationMeta(
    'pageIndex',
  );
  @override
  late final GeneratedColumn<int> pageIndex = GeneratedColumn<int>(
    'page_index',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _pageCountMeta = const VerificationMeta(
    'pageCount',
  );
  @override
  late final GeneratedColumn<int> pageCount = GeneratedColumn<int>(
    'page_count',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    publicationId,
    generation,
    startedAt,
    updatedAt,
    durationMs,
    pagesRead,
    pageIndex,
    pageCount,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'stored_reading_sessions';
  @override
  VerificationContext validateIntegrity(
    Insertable<StoredReadingSession> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('publication_id')) {
      context.handle(
        _publicationIdMeta,
        publicationId.isAcceptableOrUnknown(
          data['publication_id']!,
          _publicationIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_publicationIdMeta);
    }
    if (data.containsKey('generation')) {
      context.handle(
        _generationMeta,
        generation.isAcceptableOrUnknown(data['generation']!, _generationMeta),
      );
    } else if (isInserting) {
      context.missing(_generationMeta);
    }
    if (data.containsKey('started_at')) {
      context.handle(
        _startedAtMeta,
        startedAt.isAcceptableOrUnknown(data['started_at']!, _startedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_startedAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('duration_ms')) {
      context.handle(
        _durationMsMeta,
        durationMs.isAcceptableOrUnknown(data['duration_ms']!, _durationMsMeta),
      );
    } else if (isInserting) {
      context.missing(_durationMsMeta);
    }
    if (data.containsKey('pages_read')) {
      context.handle(
        _pagesReadMeta,
        pagesRead.isAcceptableOrUnknown(data['pages_read']!, _pagesReadMeta),
      );
    } else if (isInserting) {
      context.missing(_pagesReadMeta);
    }
    if (data.containsKey('page_index')) {
      context.handle(
        _pageIndexMeta,
        pageIndex.isAcceptableOrUnknown(data['page_index']!, _pageIndexMeta),
      );
    }
    if (data.containsKey('page_count')) {
      context.handle(
        _pageCountMeta,
        pageCount.isAcceptableOrUnknown(data['page_count']!, _pageCountMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  StoredReadingSession map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return StoredReadingSession(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      publicationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}publication_id'],
      )!,
      generation: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}generation'],
      )!,
      startedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}started_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      durationMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_ms'],
      )!,
      pagesRead: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}pages_read'],
      )!,
      pageIndex: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}page_index'],
      ),
      pageCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}page_count'],
      ),
    );
  }

  @override
  $StoredReadingSessionsTable createAlias(String alias) {
    return $StoredReadingSessionsTable(attachedDatabase, alias);
  }
}

class StoredReadingSession extends DataClass
    implements Insertable<StoredReadingSession> {
  final String id;
  final String publicationId;
  final int generation;
  final DateTime startedAt;
  final DateTime updatedAt;
  final int durationMs;
  final int pagesRead;
  final int? pageIndex;
  final int? pageCount;
  const StoredReadingSession({
    required this.id,
    required this.publicationId,
    required this.generation,
    required this.startedAt,
    required this.updatedAt,
    required this.durationMs,
    required this.pagesRead,
    this.pageIndex,
    this.pageCount,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['publication_id'] = Variable<String>(publicationId);
    map['generation'] = Variable<int>(generation);
    map['started_at'] = Variable<DateTime>(startedAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    map['duration_ms'] = Variable<int>(durationMs);
    map['pages_read'] = Variable<int>(pagesRead);
    if (!nullToAbsent || pageIndex != null) {
      map['page_index'] = Variable<int>(pageIndex);
    }
    if (!nullToAbsent || pageCount != null) {
      map['page_count'] = Variable<int>(pageCount);
    }
    return map;
  }

  StoredReadingSessionsCompanion toCompanion(bool nullToAbsent) {
    return StoredReadingSessionsCompanion(
      id: Value(id),
      publicationId: Value(publicationId),
      generation: Value(generation),
      startedAt: Value(startedAt),
      updatedAt: Value(updatedAt),
      durationMs: Value(durationMs),
      pagesRead: Value(pagesRead),
      pageIndex: pageIndex == null && nullToAbsent
          ? const Value.absent()
          : Value(pageIndex),
      pageCount: pageCount == null && nullToAbsent
          ? const Value.absent()
          : Value(pageCount),
    );
  }

  factory StoredReadingSession.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return StoredReadingSession(
      id: serializer.fromJson<String>(json['id']),
      publicationId: serializer.fromJson<String>(json['publicationId']),
      generation: serializer.fromJson<int>(json['generation']),
      startedAt: serializer.fromJson<DateTime>(json['startedAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      durationMs: serializer.fromJson<int>(json['durationMs']),
      pagesRead: serializer.fromJson<int>(json['pagesRead']),
      pageIndex: serializer.fromJson<int?>(json['pageIndex']),
      pageCount: serializer.fromJson<int?>(json['pageCount']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'publicationId': serializer.toJson<String>(publicationId),
      'generation': serializer.toJson<int>(generation),
      'startedAt': serializer.toJson<DateTime>(startedAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'durationMs': serializer.toJson<int>(durationMs),
      'pagesRead': serializer.toJson<int>(pagesRead),
      'pageIndex': serializer.toJson<int?>(pageIndex),
      'pageCount': serializer.toJson<int?>(pageCount),
    };
  }

  StoredReadingSession copyWith({
    String? id,
    String? publicationId,
    int? generation,
    DateTime? startedAt,
    DateTime? updatedAt,
    int? durationMs,
    int? pagesRead,
    Value<int?> pageIndex = const Value.absent(),
    Value<int?> pageCount = const Value.absent(),
  }) => StoredReadingSession(
    id: id ?? this.id,
    publicationId: publicationId ?? this.publicationId,
    generation: generation ?? this.generation,
    startedAt: startedAt ?? this.startedAt,
    updatedAt: updatedAt ?? this.updatedAt,
    durationMs: durationMs ?? this.durationMs,
    pagesRead: pagesRead ?? this.pagesRead,
    pageIndex: pageIndex.present ? pageIndex.value : this.pageIndex,
    pageCount: pageCount.present ? pageCount.value : this.pageCount,
  );
  StoredReadingSession copyWithCompanion(StoredReadingSessionsCompanion data) {
    return StoredReadingSession(
      id: data.id.present ? data.id.value : this.id,
      publicationId: data.publicationId.present
          ? data.publicationId.value
          : this.publicationId,
      generation: data.generation.present
          ? data.generation.value
          : this.generation,
      startedAt: data.startedAt.present ? data.startedAt.value : this.startedAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      durationMs: data.durationMs.present
          ? data.durationMs.value
          : this.durationMs,
      pagesRead: data.pagesRead.present ? data.pagesRead.value : this.pagesRead,
      pageIndex: data.pageIndex.present ? data.pageIndex.value : this.pageIndex,
      pageCount: data.pageCount.present ? data.pageCount.value : this.pageCount,
    );
  }

  @override
  String toString() {
    return (StringBuffer('StoredReadingSession(')
          ..write('id: $id, ')
          ..write('publicationId: $publicationId, ')
          ..write('generation: $generation, ')
          ..write('startedAt: $startedAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('durationMs: $durationMs, ')
          ..write('pagesRead: $pagesRead, ')
          ..write('pageIndex: $pageIndex, ')
          ..write('pageCount: $pageCount')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    publicationId,
    generation,
    startedAt,
    updatedAt,
    durationMs,
    pagesRead,
    pageIndex,
    pageCount,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StoredReadingSession &&
          other.id == this.id &&
          other.publicationId == this.publicationId &&
          other.generation == this.generation &&
          other.startedAt == this.startedAt &&
          other.updatedAt == this.updatedAt &&
          other.durationMs == this.durationMs &&
          other.pagesRead == this.pagesRead &&
          other.pageIndex == this.pageIndex &&
          other.pageCount == this.pageCount);
}

class StoredReadingSessionsCompanion
    extends UpdateCompanion<StoredReadingSession> {
  final Value<String> id;
  final Value<String> publicationId;
  final Value<int> generation;
  final Value<DateTime> startedAt;
  final Value<DateTime> updatedAt;
  final Value<int> durationMs;
  final Value<int> pagesRead;
  final Value<int?> pageIndex;
  final Value<int?> pageCount;
  final Value<int> rowid;
  const StoredReadingSessionsCompanion({
    this.id = const Value.absent(),
    this.publicationId = const Value.absent(),
    this.generation = const Value.absent(),
    this.startedAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.pagesRead = const Value.absent(),
    this.pageIndex = const Value.absent(),
    this.pageCount = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  StoredReadingSessionsCompanion.insert({
    required String id,
    required String publicationId,
    required int generation,
    required DateTime startedAt,
    required DateTime updatedAt,
    required int durationMs,
    required int pagesRead,
    this.pageIndex = const Value.absent(),
    this.pageCount = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       publicationId = Value(publicationId),
       generation = Value(generation),
       startedAt = Value(startedAt),
       updatedAt = Value(updatedAt),
       durationMs = Value(durationMs),
       pagesRead = Value(pagesRead);
  static Insertable<StoredReadingSession> custom({
    Expression<String>? id,
    Expression<String>? publicationId,
    Expression<int>? generation,
    Expression<DateTime>? startedAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? durationMs,
    Expression<int>? pagesRead,
    Expression<int>? pageIndex,
    Expression<int>? pageCount,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (publicationId != null) 'publication_id': publicationId,
      if (generation != null) 'generation': generation,
      if (startedAt != null) 'started_at': startedAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (durationMs != null) 'duration_ms': durationMs,
      if (pagesRead != null) 'pages_read': pagesRead,
      if (pageIndex != null) 'page_index': pageIndex,
      if (pageCount != null) 'page_count': pageCount,
      if (rowid != null) 'rowid': rowid,
    });
  }

  StoredReadingSessionsCompanion copyWith({
    Value<String>? id,
    Value<String>? publicationId,
    Value<int>? generation,
    Value<DateTime>? startedAt,
    Value<DateTime>? updatedAt,
    Value<int>? durationMs,
    Value<int>? pagesRead,
    Value<int?>? pageIndex,
    Value<int?>? pageCount,
    Value<int>? rowid,
  }) {
    return StoredReadingSessionsCompanion(
      id: id ?? this.id,
      publicationId: publicationId ?? this.publicationId,
      generation: generation ?? this.generation,
      startedAt: startedAt ?? this.startedAt,
      updatedAt: updatedAt ?? this.updatedAt,
      durationMs: durationMs ?? this.durationMs,
      pagesRead: pagesRead ?? this.pagesRead,
      pageIndex: pageIndex ?? this.pageIndex,
      pageCount: pageCount ?? this.pageCount,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (publicationId.present) {
      map['publication_id'] = Variable<String>(publicationId.value);
    }
    if (generation.present) {
      map['generation'] = Variable<int>(generation.value);
    }
    if (startedAt.present) {
      map['started_at'] = Variable<DateTime>(startedAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (durationMs.present) {
      map['duration_ms'] = Variable<int>(durationMs.value);
    }
    if (pagesRead.present) {
      map['pages_read'] = Variable<int>(pagesRead.value);
    }
    if (pageIndex.present) {
      map['page_index'] = Variable<int>(pageIndex.value);
    }
    if (pageCount.present) {
      map['page_count'] = Variable<int>(pageCount.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('StoredReadingSessionsCompanion(')
          ..write('id: $id, ')
          ..write('publicationId: $publicationId, ')
          ..write('generation: $generation, ')
          ..write('startedAt: $startedAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('durationMs: $durationMs, ')
          ..write('pagesRead: $pagesRead, ')
          ..write('pageIndex: $pageIndex, ')
          ..write('pageCount: $pageCount, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $StoredReadingStatisticsStatesTable extends StoredReadingStatisticsStates
    with
        TableInfo<
          $StoredReadingStatisticsStatesTable,
          StoredReadingStatisticsState
        > {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $StoredReadingStatisticsStatesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _generationMeta = const VerificationMeta(
    'generation',
  );
  @override
  late final GeneratedColumn<int> generation = GeneratedColumn<int>(
    'generation',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, generation];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'stored_reading_statistics_states';
  @override
  VerificationContext validateIntegrity(
    Insertable<StoredReadingStatisticsState> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('generation')) {
      context.handle(
        _generationMeta,
        generation.isAcceptableOrUnknown(data['generation']!, _generationMeta),
      );
    } else if (isInserting) {
      context.missing(_generationMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  StoredReadingStatisticsState map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return StoredReadingStatisticsState(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      generation: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}generation'],
      )!,
    );
  }

  @override
  $StoredReadingStatisticsStatesTable createAlias(String alias) {
    return $StoredReadingStatisticsStatesTable(attachedDatabase, alias);
  }
}

class StoredReadingStatisticsState extends DataClass
    implements Insertable<StoredReadingStatisticsState> {
  final int id;
  final int generation;
  const StoredReadingStatisticsState({
    required this.id,
    required this.generation,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['generation'] = Variable<int>(generation);
    return map;
  }

  StoredReadingStatisticsStatesCompanion toCompanion(bool nullToAbsent) {
    return StoredReadingStatisticsStatesCompanion(
      id: Value(id),
      generation: Value(generation),
    );
  }

  factory StoredReadingStatisticsState.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return StoredReadingStatisticsState(
      id: serializer.fromJson<int>(json['id']),
      generation: serializer.fromJson<int>(json['generation']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'generation': serializer.toJson<int>(generation),
    };
  }

  StoredReadingStatisticsState copyWith({int? id, int? generation}) =>
      StoredReadingStatisticsState(
        id: id ?? this.id,
        generation: generation ?? this.generation,
      );
  StoredReadingStatisticsState copyWithCompanion(
    StoredReadingStatisticsStatesCompanion data,
  ) {
    return StoredReadingStatisticsState(
      id: data.id.present ? data.id.value : this.id,
      generation: data.generation.present
          ? data.generation.value
          : this.generation,
    );
  }

  @override
  String toString() {
    return (StringBuffer('StoredReadingStatisticsState(')
          ..write('id: $id, ')
          ..write('generation: $generation')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, generation);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StoredReadingStatisticsState &&
          other.id == this.id &&
          other.generation == this.generation);
}

class StoredReadingStatisticsStatesCompanion
    extends UpdateCompanion<StoredReadingStatisticsState> {
  final Value<int> id;
  final Value<int> generation;
  const StoredReadingStatisticsStatesCompanion({
    this.id = const Value.absent(),
    this.generation = const Value.absent(),
  });
  StoredReadingStatisticsStatesCompanion.insert({
    this.id = const Value.absent(),
    required int generation,
  }) : generation = Value(generation);
  static Insertable<StoredReadingStatisticsState> custom({
    Expression<int>? id,
    Expression<int>? generation,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (generation != null) 'generation': generation,
    });
  }

  StoredReadingStatisticsStatesCompanion copyWith({
    Value<int>? id,
    Value<int>? generation,
  }) {
    return StoredReadingStatisticsStatesCompanion(
      id: id ?? this.id,
      generation: generation ?? this.generation,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (generation.present) {
      map['generation'] = Variable<int>(generation.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('StoredReadingStatisticsStatesCompanion(')
          ..write('id: $id, ')
          ..write('generation: $generation')
          ..write(')'))
        .toString();
  }
}

class $StoredAudioTracksTable extends StoredAudioTracks
    with TableInfo<$StoredAudioTracksTable, StoredAudioTrack> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $StoredAudioTracksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _assetIdMeta = const VerificationMeta(
    'assetId',
  );
  @override
  late final GeneratedColumn<String> assetId = GeneratedColumn<String>(
    'asset_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _publicationIdMeta = const VerificationMeta(
    'publicationId',
  );
  @override
  late final GeneratedColumn<String> publicationId = GeneratedColumn<String>(
    'publication_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceLocationMeta = const VerificationMeta(
    'sourceLocation',
  );
  @override
  late final GeneratedColumn<String> sourceLocation = GeneratedColumn<String>(
    'source_location',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _revisionMeta = const VerificationMeta(
    'revision',
  );
  @override
  late final GeneratedColumn<String> revision = GeneratedColumn<String>(
    'revision',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sortIndexMeta = const VerificationMeta(
    'sortIndex',
  );
  @override
  late final GeneratedColumn<int> sortIndex = GeneratedColumn<int>(
    'sort_index',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _durationMsMeta = const VerificationMeta(
    'durationMs',
  );
  @override
  late final GeneratedColumn<int> durationMs = GeneratedColumn<int>(
    'duration_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _positionMsMeta = const VerificationMeta(
    'positionMs',
  );
  @override
  late final GeneratedColumn<int> positionMs = GeneratedColumn<int>(
    'position_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _rateMeta = const VerificationMeta('rate');
  @override
  late final GeneratedColumn<double> rate = GeneratedColumn<double>(
    'rate',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    assetId,
    publicationId,
    title,
    sourceLocation,
    revision,
    sortIndex,
    durationMs,
    positionMs,
    rate,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'stored_audio_tracks';
  @override
  VerificationContext validateIntegrity(
    Insertable<StoredAudioTrack> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('asset_id')) {
      context.handle(
        _assetIdMeta,
        assetId.isAcceptableOrUnknown(data['asset_id']!, _assetIdMeta),
      );
    }
    if (data.containsKey('publication_id')) {
      context.handle(
        _publicationIdMeta,
        publicationId.isAcceptableOrUnknown(
          data['publication_id']!,
          _publicationIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_publicationIdMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('source_location')) {
      context.handle(
        _sourceLocationMeta,
        sourceLocation.isAcceptableOrUnknown(
          data['source_location']!,
          _sourceLocationMeta,
        ),
      );
    }
    if (data.containsKey('revision')) {
      context.handle(
        _revisionMeta,
        revision.isAcceptableOrUnknown(data['revision']!, _revisionMeta),
      );
    } else if (isInserting) {
      context.missing(_revisionMeta);
    }
    if (data.containsKey('sort_index')) {
      context.handle(
        _sortIndexMeta,
        sortIndex.isAcceptableOrUnknown(data['sort_index']!, _sortIndexMeta),
      );
    } else if (isInserting) {
      context.missing(_sortIndexMeta);
    }
    if (data.containsKey('duration_ms')) {
      context.handle(
        _durationMsMeta,
        durationMs.isAcceptableOrUnknown(data['duration_ms']!, _durationMsMeta),
      );
    } else if (isInserting) {
      context.missing(_durationMsMeta);
    }
    if (data.containsKey('position_ms')) {
      context.handle(
        _positionMsMeta,
        positionMs.isAcceptableOrUnknown(data['position_ms']!, _positionMsMeta),
      );
    }
    if (data.containsKey('rate')) {
      context.handle(
        _rateMeta,
        rate.isAcceptableOrUnknown(data['rate']!, _rateMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
    {publicationId, revision},
  ];
  @override
  StoredAudioTrack map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return StoredAudioTrack(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      assetId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}asset_id'],
      ),
      publicationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}publication_id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      sourceLocation: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_location'],
      ),
      revision: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}revision'],
      )!,
      sortIndex: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_index'],
      )!,
      durationMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_ms'],
      )!,
      positionMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position_ms'],
      )!,
      rate: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}rate'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $StoredAudioTracksTable createAlias(String alias) {
    return $StoredAudioTracksTable(attachedDatabase, alias);
  }
}

class StoredAudioTrack extends DataClass
    implements Insertable<StoredAudioTrack> {
  final String id;
  final String? assetId;
  final String publicationId;
  final String title;
  final String? sourceLocation;
  final String revision;
  final int sortIndex;
  final int durationMs;
  final int positionMs;
  final double rate;
  final DateTime createdAt;
  final DateTime updatedAt;
  const StoredAudioTrack({
    required this.id,
    this.assetId,
    required this.publicationId,
    required this.title,
    this.sourceLocation,
    required this.revision,
    required this.sortIndex,
    required this.durationMs,
    required this.positionMs,
    required this.rate,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    if (!nullToAbsent || assetId != null) {
      map['asset_id'] = Variable<String>(assetId);
    }
    map['publication_id'] = Variable<String>(publicationId);
    map['title'] = Variable<String>(title);
    if (!nullToAbsent || sourceLocation != null) {
      map['source_location'] = Variable<String>(sourceLocation);
    }
    map['revision'] = Variable<String>(revision);
    map['sort_index'] = Variable<int>(sortIndex);
    map['duration_ms'] = Variable<int>(durationMs);
    map['position_ms'] = Variable<int>(positionMs);
    map['rate'] = Variable<double>(rate);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  StoredAudioTracksCompanion toCompanion(bool nullToAbsent) {
    return StoredAudioTracksCompanion(
      id: Value(id),
      assetId: assetId == null && nullToAbsent
          ? const Value.absent()
          : Value(assetId),
      publicationId: Value(publicationId),
      title: Value(title),
      sourceLocation: sourceLocation == null && nullToAbsent
          ? const Value.absent()
          : Value(sourceLocation),
      revision: Value(revision),
      sortIndex: Value(sortIndex),
      durationMs: Value(durationMs),
      positionMs: Value(positionMs),
      rate: Value(rate),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory StoredAudioTrack.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return StoredAudioTrack(
      id: serializer.fromJson<String>(json['id']),
      assetId: serializer.fromJson<String?>(json['assetId']),
      publicationId: serializer.fromJson<String>(json['publicationId']),
      title: serializer.fromJson<String>(json['title']),
      sourceLocation: serializer.fromJson<String?>(json['sourceLocation']),
      revision: serializer.fromJson<String>(json['revision']),
      sortIndex: serializer.fromJson<int>(json['sortIndex']),
      durationMs: serializer.fromJson<int>(json['durationMs']),
      positionMs: serializer.fromJson<int>(json['positionMs']),
      rate: serializer.fromJson<double>(json['rate']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'assetId': serializer.toJson<String?>(assetId),
      'publicationId': serializer.toJson<String>(publicationId),
      'title': serializer.toJson<String>(title),
      'sourceLocation': serializer.toJson<String?>(sourceLocation),
      'revision': serializer.toJson<String>(revision),
      'sortIndex': serializer.toJson<int>(sortIndex),
      'durationMs': serializer.toJson<int>(durationMs),
      'positionMs': serializer.toJson<int>(positionMs),
      'rate': serializer.toJson<double>(rate),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  StoredAudioTrack copyWith({
    String? id,
    Value<String?> assetId = const Value.absent(),
    String? publicationId,
    String? title,
    Value<String?> sourceLocation = const Value.absent(),
    String? revision,
    int? sortIndex,
    int? durationMs,
    int? positionMs,
    double? rate,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => StoredAudioTrack(
    id: id ?? this.id,
    assetId: assetId.present ? assetId.value : this.assetId,
    publicationId: publicationId ?? this.publicationId,
    title: title ?? this.title,
    sourceLocation: sourceLocation.present
        ? sourceLocation.value
        : this.sourceLocation,
    revision: revision ?? this.revision,
    sortIndex: sortIndex ?? this.sortIndex,
    durationMs: durationMs ?? this.durationMs,
    positionMs: positionMs ?? this.positionMs,
    rate: rate ?? this.rate,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  StoredAudioTrack copyWithCompanion(StoredAudioTracksCompanion data) {
    return StoredAudioTrack(
      id: data.id.present ? data.id.value : this.id,
      assetId: data.assetId.present ? data.assetId.value : this.assetId,
      publicationId: data.publicationId.present
          ? data.publicationId.value
          : this.publicationId,
      title: data.title.present ? data.title.value : this.title,
      sourceLocation: data.sourceLocation.present
          ? data.sourceLocation.value
          : this.sourceLocation,
      revision: data.revision.present ? data.revision.value : this.revision,
      sortIndex: data.sortIndex.present ? data.sortIndex.value : this.sortIndex,
      durationMs: data.durationMs.present
          ? data.durationMs.value
          : this.durationMs,
      positionMs: data.positionMs.present
          ? data.positionMs.value
          : this.positionMs,
      rate: data.rate.present ? data.rate.value : this.rate,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('StoredAudioTrack(')
          ..write('id: $id, ')
          ..write('assetId: $assetId, ')
          ..write('publicationId: $publicationId, ')
          ..write('title: $title, ')
          ..write('sourceLocation: $sourceLocation, ')
          ..write('revision: $revision, ')
          ..write('sortIndex: $sortIndex, ')
          ..write('durationMs: $durationMs, ')
          ..write('positionMs: $positionMs, ')
          ..write('rate: $rate, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    assetId,
    publicationId,
    title,
    sourceLocation,
    revision,
    sortIndex,
    durationMs,
    positionMs,
    rate,
    createdAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StoredAudioTrack &&
          other.id == this.id &&
          other.assetId == this.assetId &&
          other.publicationId == this.publicationId &&
          other.title == this.title &&
          other.sourceLocation == this.sourceLocation &&
          other.revision == this.revision &&
          other.sortIndex == this.sortIndex &&
          other.durationMs == this.durationMs &&
          other.positionMs == this.positionMs &&
          other.rate == this.rate &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class StoredAudioTracksCompanion extends UpdateCompanion<StoredAudioTrack> {
  final Value<String> id;
  final Value<String?> assetId;
  final Value<String> publicationId;
  final Value<String> title;
  final Value<String?> sourceLocation;
  final Value<String> revision;
  final Value<int> sortIndex;
  final Value<int> durationMs;
  final Value<int> positionMs;
  final Value<double> rate;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const StoredAudioTracksCompanion({
    this.id = const Value.absent(),
    this.assetId = const Value.absent(),
    this.publicationId = const Value.absent(),
    this.title = const Value.absent(),
    this.sourceLocation = const Value.absent(),
    this.revision = const Value.absent(),
    this.sortIndex = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.positionMs = const Value.absent(),
    this.rate = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  StoredAudioTracksCompanion.insert({
    required String id,
    this.assetId = const Value.absent(),
    required String publicationId,
    required String title,
    this.sourceLocation = const Value.absent(),
    required String revision,
    required int sortIndex,
    required int durationMs,
    this.positionMs = const Value.absent(),
    this.rate = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       publicationId = Value(publicationId),
       title = Value(title),
       revision = Value(revision),
       sortIndex = Value(sortIndex),
       durationMs = Value(durationMs),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<StoredAudioTrack> custom({
    Expression<String>? id,
    Expression<String>? assetId,
    Expression<String>? publicationId,
    Expression<String>? title,
    Expression<String>? sourceLocation,
    Expression<String>? revision,
    Expression<int>? sortIndex,
    Expression<int>? durationMs,
    Expression<int>? positionMs,
    Expression<double>? rate,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (assetId != null) 'asset_id': assetId,
      if (publicationId != null) 'publication_id': publicationId,
      if (title != null) 'title': title,
      if (sourceLocation != null) 'source_location': sourceLocation,
      if (revision != null) 'revision': revision,
      if (sortIndex != null) 'sort_index': sortIndex,
      if (durationMs != null) 'duration_ms': durationMs,
      if (positionMs != null) 'position_ms': positionMs,
      if (rate != null) 'rate': rate,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  StoredAudioTracksCompanion copyWith({
    Value<String>? id,
    Value<String?>? assetId,
    Value<String>? publicationId,
    Value<String>? title,
    Value<String?>? sourceLocation,
    Value<String>? revision,
    Value<int>? sortIndex,
    Value<int>? durationMs,
    Value<int>? positionMs,
    Value<double>? rate,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return StoredAudioTracksCompanion(
      id: id ?? this.id,
      assetId: assetId ?? this.assetId,
      publicationId: publicationId ?? this.publicationId,
      title: title ?? this.title,
      sourceLocation: sourceLocation ?? this.sourceLocation,
      revision: revision ?? this.revision,
      sortIndex: sortIndex ?? this.sortIndex,
      durationMs: durationMs ?? this.durationMs,
      positionMs: positionMs ?? this.positionMs,
      rate: rate ?? this.rate,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (assetId.present) {
      map['asset_id'] = Variable<String>(assetId.value);
    }
    if (publicationId.present) {
      map['publication_id'] = Variable<String>(publicationId.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (sourceLocation.present) {
      map['source_location'] = Variable<String>(sourceLocation.value);
    }
    if (revision.present) {
      map['revision'] = Variable<String>(revision.value);
    }
    if (sortIndex.present) {
      map['sort_index'] = Variable<int>(sortIndex.value);
    }
    if (durationMs.present) {
      map['duration_ms'] = Variable<int>(durationMs.value);
    }
    if (positionMs.present) {
      map['position_ms'] = Variable<int>(positionMs.value);
    }
    if (rate.present) {
      map['rate'] = Variable<double>(rate.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('StoredAudioTracksCompanion(')
          ..write('id: $id, ')
          ..write('assetId: $assetId, ')
          ..write('publicationId: $publicationId, ')
          ..write('title: $title, ')
          ..write('sourceLocation: $sourceLocation, ')
          ..write('revision: $revision, ')
          ..write('sortIndex: $sortIndex, ')
          ..write('durationMs: $durationMs, ')
          ..write('positionMs: $positionMs, ')
          ..write('rate: $rate, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $StoredPublicationVersionsTable extends StoredPublicationVersions
    with TableInfo<$StoredPublicationVersionsTable, StoredPublicationVersion> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $StoredPublicationVersionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _publicationIdMeta = const VerificationMeta(
    'publicationId',
  );
  @override
  late final GeneratedColumn<String> publicationId = GeneratedColumn<String>(
    'publication_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL REFERENCES stored_publications(id)',
  );
  static const VerificationMeta _formatMeta = const VerificationMeta('format');
  @override
  late final GeneratedColumn<String> format = GeneratedColumn<String>(
    'format',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceSha256Meta = const VerificationMeta(
    'sourceSha256',
  );
  @override
  late final GeneratedColumn<String> sourceSha256 = GeneratedColumn<String>(
    'source_sha256',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _locationMeta = const VerificationMeta(
    'location',
  );
  @override
  late final GeneratedColumn<String> location = GeneratedColumn<String>(
    'location',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _fileNameMeta = const VerificationMeta(
    'fileName',
  );
  @override
  late final GeneratedColumn<String> fileName = GeneratedColumn<String>(
    'file_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _byteLengthMeta = const VerificationMeta(
    'byteLength',
  );
  @override
  late final GeneratedColumn<int> byteLength = GeneratedColumn<int>(
    'byte_length',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sequenceMeta = const VerificationMeta(
    'sequence',
  );
  @override
  late final GeneratedColumn<int> sequence = GeneratedColumn<int>(
    'sequence',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _sourceLocationMeta = const VerificationMeta(
    'sourceLocation',
  );
  @override
  late final GeneratedColumn<String> sourceLocation = GeneratedColumn<String>(
    'source_location',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _structureJsonMeta = const VerificationMeta(
    'structureJson',
  );
  @override
  late final GeneratedColumn<String> structureJson = GeneratedColumn<String>(
    'structure_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('{}'),
  );
  static const VerificationMeta _retainedMeta = const VerificationMeta(
    'retained',
  );
  @override
  late final GeneratedColumn<bool> retained = GeneratedColumn<bool>(
    'retained',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("retained" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    publicationId,
    format,
    sourceSha256,
    location,
    fileName,
    byteLength,
    sequence,
    sourceLocation,
    structureJson,
    retained,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'stored_publication_versions';
  @override
  VerificationContext validateIntegrity(
    Insertable<StoredPublicationVersion> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('publication_id')) {
      context.handle(
        _publicationIdMeta,
        publicationId.isAcceptableOrUnknown(
          data['publication_id']!,
          _publicationIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_publicationIdMeta);
    }
    if (data.containsKey('format')) {
      context.handle(
        _formatMeta,
        format.isAcceptableOrUnknown(data['format']!, _formatMeta),
      );
    } else if (isInserting) {
      context.missing(_formatMeta);
    }
    if (data.containsKey('source_sha256')) {
      context.handle(
        _sourceSha256Meta,
        sourceSha256.isAcceptableOrUnknown(
          data['source_sha256']!,
          _sourceSha256Meta,
        ),
      );
    } else if (isInserting) {
      context.missing(_sourceSha256Meta);
    }
    if (data.containsKey('location')) {
      context.handle(
        _locationMeta,
        location.isAcceptableOrUnknown(data['location']!, _locationMeta),
      );
    }
    if (data.containsKey('file_name')) {
      context.handle(
        _fileNameMeta,
        fileName.isAcceptableOrUnknown(data['file_name']!, _fileNameMeta),
      );
    } else if (isInserting) {
      context.missing(_fileNameMeta);
    }
    if (data.containsKey('byte_length')) {
      context.handle(
        _byteLengthMeta,
        byteLength.isAcceptableOrUnknown(data['byte_length']!, _byteLengthMeta),
      );
    } else if (isInserting) {
      context.missing(_byteLengthMeta);
    }
    if (data.containsKey('sequence')) {
      context.handle(
        _sequenceMeta,
        sequence.isAcceptableOrUnknown(data['sequence']!, _sequenceMeta),
      );
    }
    if (data.containsKey('source_location')) {
      context.handle(
        _sourceLocationMeta,
        sourceLocation.isAcceptableOrUnknown(
          data['source_location']!,
          _sourceLocationMeta,
        ),
      );
    }
    if (data.containsKey('structure_json')) {
      context.handle(
        _structureJsonMeta,
        structureJson.isAcceptableOrUnknown(
          data['structure_json']!,
          _structureJsonMeta,
        ),
      );
    }
    if (data.containsKey('retained')) {
      context.handle(
        _retainedMeta,
        retained.isAcceptableOrUnknown(data['retained']!, _retainedMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
    {publicationId, sourceSha256},
  ];
  @override
  StoredPublicationVersion map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return StoredPublicationVersion(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      publicationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}publication_id'],
      )!,
      format: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}format'],
      )!,
      sourceSha256: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_sha256'],
      )!,
      location: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}location'],
      ),
      fileName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}file_name'],
      )!,
      byteLength: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}byte_length'],
      )!,
      sequence: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sequence'],
      )!,
      sourceLocation: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_location'],
      ),
      structureJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}structure_json'],
      )!,
      retained: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}retained'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $StoredPublicationVersionsTable createAlias(String alias) {
    return $StoredPublicationVersionsTable(attachedDatabase, alias);
  }
}

class StoredPublicationVersion extends DataClass
    implements Insertable<StoredPublicationVersion> {
  final String id;
  final String publicationId;
  final String format;
  final String sourceSha256;
  final String? location;
  final String fileName;
  final int byteLength;
  final int sequence;
  final String? sourceLocation;
  final String structureJson;
  final bool retained;
  final DateTime createdAt;
  const StoredPublicationVersion({
    required this.id,
    required this.publicationId,
    required this.format,
    required this.sourceSha256,
    this.location,
    required this.fileName,
    required this.byteLength,
    required this.sequence,
    this.sourceLocation,
    required this.structureJson,
    required this.retained,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['publication_id'] = Variable<String>(publicationId);
    map['format'] = Variable<String>(format);
    map['source_sha256'] = Variable<String>(sourceSha256);
    if (!nullToAbsent || location != null) {
      map['location'] = Variable<String>(location);
    }
    map['file_name'] = Variable<String>(fileName);
    map['byte_length'] = Variable<int>(byteLength);
    map['sequence'] = Variable<int>(sequence);
    if (!nullToAbsent || sourceLocation != null) {
      map['source_location'] = Variable<String>(sourceLocation);
    }
    map['structure_json'] = Variable<String>(structureJson);
    map['retained'] = Variable<bool>(retained);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  StoredPublicationVersionsCompanion toCompanion(bool nullToAbsent) {
    return StoredPublicationVersionsCompanion(
      id: Value(id),
      publicationId: Value(publicationId),
      format: Value(format),
      sourceSha256: Value(sourceSha256),
      location: location == null && nullToAbsent
          ? const Value.absent()
          : Value(location),
      fileName: Value(fileName),
      byteLength: Value(byteLength),
      sequence: Value(sequence),
      sourceLocation: sourceLocation == null && nullToAbsent
          ? const Value.absent()
          : Value(sourceLocation),
      structureJson: Value(structureJson),
      retained: Value(retained),
      createdAt: Value(createdAt),
    );
  }

  factory StoredPublicationVersion.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return StoredPublicationVersion(
      id: serializer.fromJson<String>(json['id']),
      publicationId: serializer.fromJson<String>(json['publicationId']),
      format: serializer.fromJson<String>(json['format']),
      sourceSha256: serializer.fromJson<String>(json['sourceSha256']),
      location: serializer.fromJson<String?>(json['location']),
      fileName: serializer.fromJson<String>(json['fileName']),
      byteLength: serializer.fromJson<int>(json['byteLength']),
      sequence: serializer.fromJson<int>(json['sequence']),
      sourceLocation: serializer.fromJson<String?>(json['sourceLocation']),
      structureJson: serializer.fromJson<String>(json['structureJson']),
      retained: serializer.fromJson<bool>(json['retained']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'publicationId': serializer.toJson<String>(publicationId),
      'format': serializer.toJson<String>(format),
      'sourceSha256': serializer.toJson<String>(sourceSha256),
      'location': serializer.toJson<String?>(location),
      'fileName': serializer.toJson<String>(fileName),
      'byteLength': serializer.toJson<int>(byteLength),
      'sequence': serializer.toJson<int>(sequence),
      'sourceLocation': serializer.toJson<String?>(sourceLocation),
      'structureJson': serializer.toJson<String>(structureJson),
      'retained': serializer.toJson<bool>(retained),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  StoredPublicationVersion copyWith({
    String? id,
    String? publicationId,
    String? format,
    String? sourceSha256,
    Value<String?> location = const Value.absent(),
    String? fileName,
    int? byteLength,
    int? sequence,
    Value<String?> sourceLocation = const Value.absent(),
    String? structureJson,
    bool? retained,
    DateTime? createdAt,
  }) => StoredPublicationVersion(
    id: id ?? this.id,
    publicationId: publicationId ?? this.publicationId,
    format: format ?? this.format,
    sourceSha256: sourceSha256 ?? this.sourceSha256,
    location: location.present ? location.value : this.location,
    fileName: fileName ?? this.fileName,
    byteLength: byteLength ?? this.byteLength,
    sequence: sequence ?? this.sequence,
    sourceLocation: sourceLocation.present
        ? sourceLocation.value
        : this.sourceLocation,
    structureJson: structureJson ?? this.structureJson,
    retained: retained ?? this.retained,
    createdAt: createdAt ?? this.createdAt,
  );
  StoredPublicationVersion copyWithCompanion(
    StoredPublicationVersionsCompanion data,
  ) {
    return StoredPublicationVersion(
      id: data.id.present ? data.id.value : this.id,
      publicationId: data.publicationId.present
          ? data.publicationId.value
          : this.publicationId,
      format: data.format.present ? data.format.value : this.format,
      sourceSha256: data.sourceSha256.present
          ? data.sourceSha256.value
          : this.sourceSha256,
      location: data.location.present ? data.location.value : this.location,
      fileName: data.fileName.present ? data.fileName.value : this.fileName,
      byteLength: data.byteLength.present
          ? data.byteLength.value
          : this.byteLength,
      sequence: data.sequence.present ? data.sequence.value : this.sequence,
      sourceLocation: data.sourceLocation.present
          ? data.sourceLocation.value
          : this.sourceLocation,
      structureJson: data.structureJson.present
          ? data.structureJson.value
          : this.structureJson,
      retained: data.retained.present ? data.retained.value : this.retained,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('StoredPublicationVersion(')
          ..write('id: $id, ')
          ..write('publicationId: $publicationId, ')
          ..write('format: $format, ')
          ..write('sourceSha256: $sourceSha256, ')
          ..write('location: $location, ')
          ..write('fileName: $fileName, ')
          ..write('byteLength: $byteLength, ')
          ..write('sequence: $sequence, ')
          ..write('sourceLocation: $sourceLocation, ')
          ..write('structureJson: $structureJson, ')
          ..write('retained: $retained, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    publicationId,
    format,
    sourceSha256,
    location,
    fileName,
    byteLength,
    sequence,
    sourceLocation,
    structureJson,
    retained,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StoredPublicationVersion &&
          other.id == this.id &&
          other.publicationId == this.publicationId &&
          other.format == this.format &&
          other.sourceSha256 == this.sourceSha256 &&
          other.location == this.location &&
          other.fileName == this.fileName &&
          other.byteLength == this.byteLength &&
          other.sequence == this.sequence &&
          other.sourceLocation == this.sourceLocation &&
          other.structureJson == this.structureJson &&
          other.retained == this.retained &&
          other.createdAt == this.createdAt);
}

class StoredPublicationVersionsCompanion
    extends UpdateCompanion<StoredPublicationVersion> {
  final Value<String> id;
  final Value<String> publicationId;
  final Value<String> format;
  final Value<String> sourceSha256;
  final Value<String?> location;
  final Value<String> fileName;
  final Value<int> byteLength;
  final Value<int> sequence;
  final Value<String?> sourceLocation;
  final Value<String> structureJson;
  final Value<bool> retained;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const StoredPublicationVersionsCompanion({
    this.id = const Value.absent(),
    this.publicationId = const Value.absent(),
    this.format = const Value.absent(),
    this.sourceSha256 = const Value.absent(),
    this.location = const Value.absent(),
    this.fileName = const Value.absent(),
    this.byteLength = const Value.absent(),
    this.sequence = const Value.absent(),
    this.sourceLocation = const Value.absent(),
    this.structureJson = const Value.absent(),
    this.retained = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  StoredPublicationVersionsCompanion.insert({
    required String id,
    required String publicationId,
    required String format,
    required String sourceSha256,
    this.location = const Value.absent(),
    required String fileName,
    required int byteLength,
    this.sequence = const Value.absent(),
    this.sourceLocation = const Value.absent(),
    this.structureJson = const Value.absent(),
    this.retained = const Value.absent(),
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       publicationId = Value(publicationId),
       format = Value(format),
       sourceSha256 = Value(sourceSha256),
       fileName = Value(fileName),
       byteLength = Value(byteLength),
       createdAt = Value(createdAt);
  static Insertable<StoredPublicationVersion> custom({
    Expression<String>? id,
    Expression<String>? publicationId,
    Expression<String>? format,
    Expression<String>? sourceSha256,
    Expression<String>? location,
    Expression<String>? fileName,
    Expression<int>? byteLength,
    Expression<int>? sequence,
    Expression<String>? sourceLocation,
    Expression<String>? structureJson,
    Expression<bool>? retained,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (publicationId != null) 'publication_id': publicationId,
      if (format != null) 'format': format,
      if (sourceSha256 != null) 'source_sha256': sourceSha256,
      if (location != null) 'location': location,
      if (fileName != null) 'file_name': fileName,
      if (byteLength != null) 'byte_length': byteLength,
      if (sequence != null) 'sequence': sequence,
      if (sourceLocation != null) 'source_location': sourceLocation,
      if (structureJson != null) 'structure_json': structureJson,
      if (retained != null) 'retained': retained,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  StoredPublicationVersionsCompanion copyWith({
    Value<String>? id,
    Value<String>? publicationId,
    Value<String>? format,
    Value<String>? sourceSha256,
    Value<String?>? location,
    Value<String>? fileName,
    Value<int>? byteLength,
    Value<int>? sequence,
    Value<String?>? sourceLocation,
    Value<String>? structureJson,
    Value<bool>? retained,
    Value<DateTime>? createdAt,
    Value<int>? rowid,
  }) {
    return StoredPublicationVersionsCompanion(
      id: id ?? this.id,
      publicationId: publicationId ?? this.publicationId,
      format: format ?? this.format,
      sourceSha256: sourceSha256 ?? this.sourceSha256,
      location: location ?? this.location,
      fileName: fileName ?? this.fileName,
      byteLength: byteLength ?? this.byteLength,
      sequence: sequence ?? this.sequence,
      sourceLocation: sourceLocation ?? this.sourceLocation,
      structureJson: structureJson ?? this.structureJson,
      retained: retained ?? this.retained,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (publicationId.present) {
      map['publication_id'] = Variable<String>(publicationId.value);
    }
    if (format.present) {
      map['format'] = Variable<String>(format.value);
    }
    if (sourceSha256.present) {
      map['source_sha256'] = Variable<String>(sourceSha256.value);
    }
    if (location.present) {
      map['location'] = Variable<String>(location.value);
    }
    if (fileName.present) {
      map['file_name'] = Variable<String>(fileName.value);
    }
    if (byteLength.present) {
      map['byte_length'] = Variable<int>(byteLength.value);
    }
    if (sequence.present) {
      map['sequence'] = Variable<int>(sequence.value);
    }
    if (sourceLocation.present) {
      map['source_location'] = Variable<String>(sourceLocation.value);
    }
    if (structureJson.present) {
      map['structure_json'] = Variable<String>(structureJson.value);
    }
    if (retained.present) {
      map['retained'] = Variable<bool>(retained.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('StoredPublicationVersionsCompanion(')
          ..write('id: $id, ')
          ..write('publicationId: $publicationId, ')
          ..write('format: $format, ')
          ..write('sourceSha256: $sourceSha256, ')
          ..write('location: $location, ')
          ..write('fileName: $fileName, ')
          ..write('byteLength: $byteLength, ')
          ..write('sequence: $sequence, ')
          ..write('sourceLocation: $sourceLocation, ')
          ..write('structureJson: $structureJson, ')
          ..write('retained: $retained, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $StoredPublicationVersionHeadsTable extends StoredPublicationVersionHeads
    with
        TableInfo<
          $StoredPublicationVersionHeadsTable,
          StoredPublicationVersionHead
        > {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $StoredPublicationVersionHeadsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _publicationIdMeta = const VerificationMeta(
    'publicationId',
  );
  @override
  late final GeneratedColumn<String> publicationId = GeneratedColumn<String>(
    'publication_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL REFERENCES stored_publications(id)',
  );
  static const VerificationMeta _versionIdMeta = const VerificationMeta(
    'versionId',
  );
  @override
  late final GeneratedColumn<String> versionId = GeneratedColumn<String>(
    'version_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL REFERENCES stored_publication_versions(id)',
  );
  static const VerificationMeta _generationMeta = const VerificationMeta(
    'generation',
  );
  @override
  late final GeneratedColumn<int> generation = GeneratedColumn<int>(
    'generation',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [publicationId, versionId, generation];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'stored_publication_version_heads';
  @override
  VerificationContext validateIntegrity(
    Insertable<StoredPublicationVersionHead> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('publication_id')) {
      context.handle(
        _publicationIdMeta,
        publicationId.isAcceptableOrUnknown(
          data['publication_id']!,
          _publicationIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_publicationIdMeta);
    }
    if (data.containsKey('version_id')) {
      context.handle(
        _versionIdMeta,
        versionId.isAcceptableOrUnknown(data['version_id']!, _versionIdMeta),
      );
    } else if (isInserting) {
      context.missing(_versionIdMeta);
    }
    if (data.containsKey('generation')) {
      context.handle(
        _generationMeta,
        generation.isAcceptableOrUnknown(data['generation']!, _generationMeta),
      );
    } else if (isInserting) {
      context.missing(_generationMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {publicationId};
  @override
  StoredPublicationVersionHead map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return StoredPublicationVersionHead(
      publicationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}publication_id'],
      )!,
      versionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}version_id'],
      )!,
      generation: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}generation'],
      )!,
    );
  }

  @override
  $StoredPublicationVersionHeadsTable createAlias(String alias) {
    return $StoredPublicationVersionHeadsTable(attachedDatabase, alias);
  }
}

class StoredPublicationVersionHead extends DataClass
    implements Insertable<StoredPublicationVersionHead> {
  final String publicationId;
  final String versionId;
  final int generation;
  const StoredPublicationVersionHead({
    required this.publicationId,
    required this.versionId,
    required this.generation,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['publication_id'] = Variable<String>(publicationId);
    map['version_id'] = Variable<String>(versionId);
    map['generation'] = Variable<int>(generation);
    return map;
  }

  StoredPublicationVersionHeadsCompanion toCompanion(bool nullToAbsent) {
    return StoredPublicationVersionHeadsCompanion(
      publicationId: Value(publicationId),
      versionId: Value(versionId),
      generation: Value(generation),
    );
  }

  factory StoredPublicationVersionHead.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return StoredPublicationVersionHead(
      publicationId: serializer.fromJson<String>(json['publicationId']),
      versionId: serializer.fromJson<String>(json['versionId']),
      generation: serializer.fromJson<int>(json['generation']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'publicationId': serializer.toJson<String>(publicationId),
      'versionId': serializer.toJson<String>(versionId),
      'generation': serializer.toJson<int>(generation),
    };
  }

  StoredPublicationVersionHead copyWith({
    String? publicationId,
    String? versionId,
    int? generation,
  }) => StoredPublicationVersionHead(
    publicationId: publicationId ?? this.publicationId,
    versionId: versionId ?? this.versionId,
    generation: generation ?? this.generation,
  );
  StoredPublicationVersionHead copyWithCompanion(
    StoredPublicationVersionHeadsCompanion data,
  ) {
    return StoredPublicationVersionHead(
      publicationId: data.publicationId.present
          ? data.publicationId.value
          : this.publicationId,
      versionId: data.versionId.present ? data.versionId.value : this.versionId,
      generation: data.generation.present
          ? data.generation.value
          : this.generation,
    );
  }

  @override
  String toString() {
    return (StringBuffer('StoredPublicationVersionHead(')
          ..write('publicationId: $publicationId, ')
          ..write('versionId: $versionId, ')
          ..write('generation: $generation')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(publicationId, versionId, generation);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StoredPublicationVersionHead &&
          other.publicationId == this.publicationId &&
          other.versionId == this.versionId &&
          other.generation == this.generation);
}

class StoredPublicationVersionHeadsCompanion
    extends UpdateCompanion<StoredPublicationVersionHead> {
  final Value<String> publicationId;
  final Value<String> versionId;
  final Value<int> generation;
  final Value<int> rowid;
  const StoredPublicationVersionHeadsCompanion({
    this.publicationId = const Value.absent(),
    this.versionId = const Value.absent(),
    this.generation = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  StoredPublicationVersionHeadsCompanion.insert({
    required String publicationId,
    required String versionId,
    required int generation,
    this.rowid = const Value.absent(),
  }) : publicationId = Value(publicationId),
       versionId = Value(versionId),
       generation = Value(generation);
  static Insertable<StoredPublicationVersionHead> custom({
    Expression<String>? publicationId,
    Expression<String>? versionId,
    Expression<int>? generation,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (publicationId != null) 'publication_id': publicationId,
      if (versionId != null) 'version_id': versionId,
      if (generation != null) 'generation': generation,
      if (rowid != null) 'rowid': rowid,
    });
  }

  StoredPublicationVersionHeadsCompanion copyWith({
    Value<String>? publicationId,
    Value<String>? versionId,
    Value<int>? generation,
    Value<int>? rowid,
  }) {
    return StoredPublicationVersionHeadsCompanion(
      publicationId: publicationId ?? this.publicationId,
      versionId: versionId ?? this.versionId,
      generation: generation ?? this.generation,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (publicationId.present) {
      map['publication_id'] = Variable<String>(publicationId.value);
    }
    if (versionId.present) {
      map['version_id'] = Variable<String>(versionId.value);
    }
    if (generation.present) {
      map['generation'] = Variable<int>(generation.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('StoredPublicationVersionHeadsCompanion(')
          ..write('publicationId: $publicationId, ')
          ..write('versionId: $versionId, ')
          ..write('generation: $generation, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $StoredVersionProgressesTable extends StoredVersionProgresses
    with TableInfo<$StoredVersionProgressesTable, StoredVersionProgressesData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $StoredVersionProgressesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _publicationIdMeta = const VerificationMeta(
    'publicationId',
  );
  @override
  late final GeneratedColumn<String> publicationId = GeneratedColumn<String>(
    'publication_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL REFERENCES stored_publications(id)',
  );
  static const VerificationMeta _versionIdMeta = const VerificationMeta(
    'versionId',
  );
  @override
  late final GeneratedColumn<String> versionId = GeneratedColumn<String>(
    'version_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL REFERENCES stored_publication_versions(id)',
  );
  static const VerificationMeta _locatorTypeMeta = const VerificationMeta(
    'locatorType',
  );
  @override
  late final GeneratedColumn<String> locatorType = GeneratedColumn<String>(
    'locator_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _locatorValueMeta = const VerificationMeta(
    'locatorValue',
  );
  @override
  late final GeneratedColumn<String> locatorValue = GeneratedColumn<String>(
    'locator_value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _progressionMeta = const VerificationMeta(
    'progression',
  );
  @override
  late final GeneratedColumn<double> progression = GeneratedColumn<double>(
    'progression',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    publicationId,
    versionId,
    locatorType,
    locatorValue,
    progression,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'stored_version_progresses';
  @override
  VerificationContext validateIntegrity(
    Insertable<StoredVersionProgressesData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('publication_id')) {
      context.handle(
        _publicationIdMeta,
        publicationId.isAcceptableOrUnknown(
          data['publication_id']!,
          _publicationIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_publicationIdMeta);
    }
    if (data.containsKey('version_id')) {
      context.handle(
        _versionIdMeta,
        versionId.isAcceptableOrUnknown(data['version_id']!, _versionIdMeta),
      );
    } else if (isInserting) {
      context.missing(_versionIdMeta);
    }
    if (data.containsKey('locator_type')) {
      context.handle(
        _locatorTypeMeta,
        locatorType.isAcceptableOrUnknown(
          data['locator_type']!,
          _locatorTypeMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_locatorTypeMeta);
    }
    if (data.containsKey('locator_value')) {
      context.handle(
        _locatorValueMeta,
        locatorValue.isAcceptableOrUnknown(
          data['locator_value']!,
          _locatorValueMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_locatorValueMeta);
    }
    if (data.containsKey('progression')) {
      context.handle(
        _progressionMeta,
        progression.isAcceptableOrUnknown(
          data['progression']!,
          _progressionMeta,
        ),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {publicationId, versionId};
  @override
  StoredVersionProgressesData map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return StoredVersionProgressesData(
      publicationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}publication_id'],
      )!,
      versionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}version_id'],
      )!,
      locatorType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}locator_type'],
      )!,
      locatorValue: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}locator_value'],
      )!,
      progression: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}progression'],
      ),
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $StoredVersionProgressesTable createAlias(String alias) {
    return $StoredVersionProgressesTable(attachedDatabase, alias);
  }
}

class StoredVersionProgressesData extends DataClass
    implements Insertable<StoredVersionProgressesData> {
  final String publicationId;
  final String versionId;
  final String locatorType;
  final String locatorValue;
  final double? progression;
  final DateTime updatedAt;
  const StoredVersionProgressesData({
    required this.publicationId,
    required this.versionId,
    required this.locatorType,
    required this.locatorValue,
    this.progression,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['publication_id'] = Variable<String>(publicationId);
    map['version_id'] = Variable<String>(versionId);
    map['locator_type'] = Variable<String>(locatorType);
    map['locator_value'] = Variable<String>(locatorValue);
    if (!nullToAbsent || progression != null) {
      map['progression'] = Variable<double>(progression);
    }
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  StoredVersionProgressesCompanion toCompanion(bool nullToAbsent) {
    return StoredVersionProgressesCompanion(
      publicationId: Value(publicationId),
      versionId: Value(versionId),
      locatorType: Value(locatorType),
      locatorValue: Value(locatorValue),
      progression: progression == null && nullToAbsent
          ? const Value.absent()
          : Value(progression),
      updatedAt: Value(updatedAt),
    );
  }

  factory StoredVersionProgressesData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return StoredVersionProgressesData(
      publicationId: serializer.fromJson<String>(json['publicationId']),
      versionId: serializer.fromJson<String>(json['versionId']),
      locatorType: serializer.fromJson<String>(json['locatorType']),
      locatorValue: serializer.fromJson<String>(json['locatorValue']),
      progression: serializer.fromJson<double?>(json['progression']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'publicationId': serializer.toJson<String>(publicationId),
      'versionId': serializer.toJson<String>(versionId),
      'locatorType': serializer.toJson<String>(locatorType),
      'locatorValue': serializer.toJson<String>(locatorValue),
      'progression': serializer.toJson<double?>(progression),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  StoredVersionProgressesData copyWith({
    String? publicationId,
    String? versionId,
    String? locatorType,
    String? locatorValue,
    Value<double?> progression = const Value.absent(),
    DateTime? updatedAt,
  }) => StoredVersionProgressesData(
    publicationId: publicationId ?? this.publicationId,
    versionId: versionId ?? this.versionId,
    locatorType: locatorType ?? this.locatorType,
    locatorValue: locatorValue ?? this.locatorValue,
    progression: progression.present ? progression.value : this.progression,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  StoredVersionProgressesData copyWithCompanion(
    StoredVersionProgressesCompanion data,
  ) {
    return StoredVersionProgressesData(
      publicationId: data.publicationId.present
          ? data.publicationId.value
          : this.publicationId,
      versionId: data.versionId.present ? data.versionId.value : this.versionId,
      locatorType: data.locatorType.present
          ? data.locatorType.value
          : this.locatorType,
      locatorValue: data.locatorValue.present
          ? data.locatorValue.value
          : this.locatorValue,
      progression: data.progression.present
          ? data.progression.value
          : this.progression,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('StoredVersionProgressesData(')
          ..write('publicationId: $publicationId, ')
          ..write('versionId: $versionId, ')
          ..write('locatorType: $locatorType, ')
          ..write('locatorValue: $locatorValue, ')
          ..write('progression: $progression, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    publicationId,
    versionId,
    locatorType,
    locatorValue,
    progression,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StoredVersionProgressesData &&
          other.publicationId == this.publicationId &&
          other.versionId == this.versionId &&
          other.locatorType == this.locatorType &&
          other.locatorValue == this.locatorValue &&
          other.progression == this.progression &&
          other.updatedAt == this.updatedAt);
}

class StoredVersionProgressesCompanion
    extends UpdateCompanion<StoredVersionProgressesData> {
  final Value<String> publicationId;
  final Value<String> versionId;
  final Value<String> locatorType;
  final Value<String> locatorValue;
  final Value<double?> progression;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const StoredVersionProgressesCompanion({
    this.publicationId = const Value.absent(),
    this.versionId = const Value.absent(),
    this.locatorType = const Value.absent(),
    this.locatorValue = const Value.absent(),
    this.progression = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  StoredVersionProgressesCompanion.insert({
    required String publicationId,
    required String versionId,
    required String locatorType,
    required String locatorValue,
    this.progression = const Value.absent(),
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : publicationId = Value(publicationId),
       versionId = Value(versionId),
       locatorType = Value(locatorType),
       locatorValue = Value(locatorValue),
       updatedAt = Value(updatedAt);
  static Insertable<StoredVersionProgressesData> custom({
    Expression<String>? publicationId,
    Expression<String>? versionId,
    Expression<String>? locatorType,
    Expression<String>? locatorValue,
    Expression<double>? progression,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (publicationId != null) 'publication_id': publicationId,
      if (versionId != null) 'version_id': versionId,
      if (locatorType != null) 'locator_type': locatorType,
      if (locatorValue != null) 'locator_value': locatorValue,
      if (progression != null) 'progression': progression,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  StoredVersionProgressesCompanion copyWith({
    Value<String>? publicationId,
    Value<String>? versionId,
    Value<String>? locatorType,
    Value<String>? locatorValue,
    Value<double?>? progression,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return StoredVersionProgressesCompanion(
      publicationId: publicationId ?? this.publicationId,
      versionId: versionId ?? this.versionId,
      locatorType: locatorType ?? this.locatorType,
      locatorValue: locatorValue ?? this.locatorValue,
      progression: progression ?? this.progression,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (publicationId.present) {
      map['publication_id'] = Variable<String>(publicationId.value);
    }
    if (versionId.present) {
      map['version_id'] = Variable<String>(versionId.value);
    }
    if (locatorType.present) {
      map['locator_type'] = Variable<String>(locatorType.value);
    }
    if (locatorValue.present) {
      map['locator_value'] = Variable<String>(locatorValue.value);
    }
    if (progression.present) {
      map['progression'] = Variable<double>(progression.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('StoredVersionProgressesCompanion(')
          ..write('publicationId: $publicationId, ')
          ..write('versionId: $versionId, ')
          ..write('locatorType: $locatorType, ')
          ..write('locatorValue: $locatorValue, ')
          ..write('progression: $progression, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $StoredAnnotationVersionBindingsTable
    extends StoredAnnotationVersionBindings
    with
        TableInfo<
          $StoredAnnotationVersionBindingsTable,
          StoredAnnotationVersionBinding
        > {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $StoredAnnotationVersionBindingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _publicationIdMeta = const VerificationMeta(
    'publicationId',
  );
  @override
  late final GeneratedColumn<String> publicationId = GeneratedColumn<String>(
    'publication_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL REFERENCES stored_publications(id)',
  );
  static const VerificationMeta _annotationIdMeta = const VerificationMeta(
    'annotationId',
  );
  @override
  late final GeneratedColumn<String> annotationId = GeneratedColumn<String>(
    'annotation_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _versionIdMeta = const VerificationMeta(
    'versionId',
  );
  @override
  late final GeneratedColumn<String> versionId = GeneratedColumn<String>(
    'version_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL REFERENCES stored_publication_versions(id)',
  );
  static const VerificationMeta _locatorTypeMeta = const VerificationMeta(
    'locatorType',
  );
  @override
  late final GeneratedColumn<String> locatorType = GeneratedColumn<String>(
    'locator_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _locatorValueMeta = const VerificationMeta(
    'locatorValue',
  );
  @override
  late final GeneratedColumn<String> locatorValue = GeneratedColumn<String>(
    'locator_value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _quoteMeta = const VerificationMeta('quote');
  @override
  late final GeneratedColumn<String> quote = GeneratedColumn<String>(
    'quote',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _anchorProofMeta = const VerificationMeta(
    'anchorProof',
  );
  @override
  late final GeneratedColumn<String> anchorProof = GeneratedColumn<String>(
    'anchor_proof',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _originalJsonMeta = const VerificationMeta(
    'originalJson',
  );
  @override
  late final GeneratedColumn<String> originalJson = GeneratedColumn<String>(
    'original_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _previousIdMeta = const VerificationMeta(
    'previousId',
  );
  @override
  late final GeneratedColumn<String> previousId = GeneratedColumn<String>(
    'previous_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _revokedAtMeta = const VerificationMeta(
    'revokedAt',
  );
  @override
  late final GeneratedColumn<DateTime> revokedAt = GeneratedColumn<DateTime>(
    'revoked_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    publicationId,
    annotationId,
    versionId,
    locatorType,
    locatorValue,
    quote,
    anchorProof,
    originalJson,
    previousId,
    createdAt,
    revokedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'stored_annotation_version_bindings';
  @override
  VerificationContext validateIntegrity(
    Insertable<StoredAnnotationVersionBinding> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('publication_id')) {
      context.handle(
        _publicationIdMeta,
        publicationId.isAcceptableOrUnknown(
          data['publication_id']!,
          _publicationIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_publicationIdMeta);
    }
    if (data.containsKey('annotation_id')) {
      context.handle(
        _annotationIdMeta,
        annotationId.isAcceptableOrUnknown(
          data['annotation_id']!,
          _annotationIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_annotationIdMeta);
    }
    if (data.containsKey('version_id')) {
      context.handle(
        _versionIdMeta,
        versionId.isAcceptableOrUnknown(data['version_id']!, _versionIdMeta),
      );
    } else if (isInserting) {
      context.missing(_versionIdMeta);
    }
    if (data.containsKey('locator_type')) {
      context.handle(
        _locatorTypeMeta,
        locatorType.isAcceptableOrUnknown(
          data['locator_type']!,
          _locatorTypeMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_locatorTypeMeta);
    }
    if (data.containsKey('locator_value')) {
      context.handle(
        _locatorValueMeta,
        locatorValue.isAcceptableOrUnknown(
          data['locator_value']!,
          _locatorValueMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_locatorValueMeta);
    }
    if (data.containsKey('quote')) {
      context.handle(
        _quoteMeta,
        quote.isAcceptableOrUnknown(data['quote']!, _quoteMeta),
      );
    } else if (isInserting) {
      context.missing(_quoteMeta);
    }
    if (data.containsKey('anchor_proof')) {
      context.handle(
        _anchorProofMeta,
        anchorProof.isAcceptableOrUnknown(
          data['anchor_proof']!,
          _anchorProofMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_anchorProofMeta);
    }
    if (data.containsKey('original_json')) {
      context.handle(
        _originalJsonMeta,
        originalJson.isAcceptableOrUnknown(
          data['original_json']!,
          _originalJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_originalJsonMeta);
    }
    if (data.containsKey('previous_id')) {
      context.handle(
        _previousIdMeta,
        previousId.isAcceptableOrUnknown(data['previous_id']!, _previousIdMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('revoked_at')) {
      context.handle(
        _revokedAtMeta,
        revokedAt.isAcceptableOrUnknown(data['revoked_at']!, _revokedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  StoredAnnotationVersionBinding map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return StoredAnnotationVersionBinding(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      publicationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}publication_id'],
      )!,
      annotationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}annotation_id'],
      )!,
      versionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}version_id'],
      )!,
      locatorType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}locator_type'],
      )!,
      locatorValue: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}locator_value'],
      )!,
      quote: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}quote'],
      )!,
      anchorProof: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}anchor_proof'],
      )!,
      originalJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}original_json'],
      )!,
      previousId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}previous_id'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      revokedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}revoked_at'],
      ),
    );
  }

  @override
  $StoredAnnotationVersionBindingsTable createAlias(String alias) {
    return $StoredAnnotationVersionBindingsTable(attachedDatabase, alias);
  }
}

class StoredAnnotationVersionBinding extends DataClass
    implements Insertable<StoredAnnotationVersionBinding> {
  final String id;
  final String publicationId;
  final String annotationId;
  final String versionId;
  final String locatorType;
  final String locatorValue;
  final String quote;
  final String anchorProof;
  final String originalJson;
  final String? previousId;
  final DateTime createdAt;
  final DateTime? revokedAt;
  const StoredAnnotationVersionBinding({
    required this.id,
    required this.publicationId,
    required this.annotationId,
    required this.versionId,
    required this.locatorType,
    required this.locatorValue,
    required this.quote,
    required this.anchorProof,
    required this.originalJson,
    this.previousId,
    required this.createdAt,
    this.revokedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['publication_id'] = Variable<String>(publicationId);
    map['annotation_id'] = Variable<String>(annotationId);
    map['version_id'] = Variable<String>(versionId);
    map['locator_type'] = Variable<String>(locatorType);
    map['locator_value'] = Variable<String>(locatorValue);
    map['quote'] = Variable<String>(quote);
    map['anchor_proof'] = Variable<String>(anchorProof);
    map['original_json'] = Variable<String>(originalJson);
    if (!nullToAbsent || previousId != null) {
      map['previous_id'] = Variable<String>(previousId);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    if (!nullToAbsent || revokedAt != null) {
      map['revoked_at'] = Variable<DateTime>(revokedAt);
    }
    return map;
  }

  StoredAnnotationVersionBindingsCompanion toCompanion(bool nullToAbsent) {
    return StoredAnnotationVersionBindingsCompanion(
      id: Value(id),
      publicationId: Value(publicationId),
      annotationId: Value(annotationId),
      versionId: Value(versionId),
      locatorType: Value(locatorType),
      locatorValue: Value(locatorValue),
      quote: Value(quote),
      anchorProof: Value(anchorProof),
      originalJson: Value(originalJson),
      previousId: previousId == null && nullToAbsent
          ? const Value.absent()
          : Value(previousId),
      createdAt: Value(createdAt),
      revokedAt: revokedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(revokedAt),
    );
  }

  factory StoredAnnotationVersionBinding.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return StoredAnnotationVersionBinding(
      id: serializer.fromJson<String>(json['id']),
      publicationId: serializer.fromJson<String>(json['publicationId']),
      annotationId: serializer.fromJson<String>(json['annotationId']),
      versionId: serializer.fromJson<String>(json['versionId']),
      locatorType: serializer.fromJson<String>(json['locatorType']),
      locatorValue: serializer.fromJson<String>(json['locatorValue']),
      quote: serializer.fromJson<String>(json['quote']),
      anchorProof: serializer.fromJson<String>(json['anchorProof']),
      originalJson: serializer.fromJson<String>(json['originalJson']),
      previousId: serializer.fromJson<String?>(json['previousId']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      revokedAt: serializer.fromJson<DateTime?>(json['revokedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'publicationId': serializer.toJson<String>(publicationId),
      'annotationId': serializer.toJson<String>(annotationId),
      'versionId': serializer.toJson<String>(versionId),
      'locatorType': serializer.toJson<String>(locatorType),
      'locatorValue': serializer.toJson<String>(locatorValue),
      'quote': serializer.toJson<String>(quote),
      'anchorProof': serializer.toJson<String>(anchorProof),
      'originalJson': serializer.toJson<String>(originalJson),
      'previousId': serializer.toJson<String?>(previousId),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'revokedAt': serializer.toJson<DateTime?>(revokedAt),
    };
  }

  StoredAnnotationVersionBinding copyWith({
    String? id,
    String? publicationId,
    String? annotationId,
    String? versionId,
    String? locatorType,
    String? locatorValue,
    String? quote,
    String? anchorProof,
    String? originalJson,
    Value<String?> previousId = const Value.absent(),
    DateTime? createdAt,
    Value<DateTime?> revokedAt = const Value.absent(),
  }) => StoredAnnotationVersionBinding(
    id: id ?? this.id,
    publicationId: publicationId ?? this.publicationId,
    annotationId: annotationId ?? this.annotationId,
    versionId: versionId ?? this.versionId,
    locatorType: locatorType ?? this.locatorType,
    locatorValue: locatorValue ?? this.locatorValue,
    quote: quote ?? this.quote,
    anchorProof: anchorProof ?? this.anchorProof,
    originalJson: originalJson ?? this.originalJson,
    previousId: previousId.present ? previousId.value : this.previousId,
    createdAt: createdAt ?? this.createdAt,
    revokedAt: revokedAt.present ? revokedAt.value : this.revokedAt,
  );
  StoredAnnotationVersionBinding copyWithCompanion(
    StoredAnnotationVersionBindingsCompanion data,
  ) {
    return StoredAnnotationVersionBinding(
      id: data.id.present ? data.id.value : this.id,
      publicationId: data.publicationId.present
          ? data.publicationId.value
          : this.publicationId,
      annotationId: data.annotationId.present
          ? data.annotationId.value
          : this.annotationId,
      versionId: data.versionId.present ? data.versionId.value : this.versionId,
      locatorType: data.locatorType.present
          ? data.locatorType.value
          : this.locatorType,
      locatorValue: data.locatorValue.present
          ? data.locatorValue.value
          : this.locatorValue,
      quote: data.quote.present ? data.quote.value : this.quote,
      anchorProof: data.anchorProof.present
          ? data.anchorProof.value
          : this.anchorProof,
      originalJson: data.originalJson.present
          ? data.originalJson.value
          : this.originalJson,
      previousId: data.previousId.present
          ? data.previousId.value
          : this.previousId,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      revokedAt: data.revokedAt.present ? data.revokedAt.value : this.revokedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('StoredAnnotationVersionBinding(')
          ..write('id: $id, ')
          ..write('publicationId: $publicationId, ')
          ..write('annotationId: $annotationId, ')
          ..write('versionId: $versionId, ')
          ..write('locatorType: $locatorType, ')
          ..write('locatorValue: $locatorValue, ')
          ..write('quote: $quote, ')
          ..write('anchorProof: $anchorProof, ')
          ..write('originalJson: $originalJson, ')
          ..write('previousId: $previousId, ')
          ..write('createdAt: $createdAt, ')
          ..write('revokedAt: $revokedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    publicationId,
    annotationId,
    versionId,
    locatorType,
    locatorValue,
    quote,
    anchorProof,
    originalJson,
    previousId,
    createdAt,
    revokedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StoredAnnotationVersionBinding &&
          other.id == this.id &&
          other.publicationId == this.publicationId &&
          other.annotationId == this.annotationId &&
          other.versionId == this.versionId &&
          other.locatorType == this.locatorType &&
          other.locatorValue == this.locatorValue &&
          other.quote == this.quote &&
          other.anchorProof == this.anchorProof &&
          other.originalJson == this.originalJson &&
          other.previousId == this.previousId &&
          other.createdAt == this.createdAt &&
          other.revokedAt == this.revokedAt);
}

class StoredAnnotationVersionBindingsCompanion
    extends UpdateCompanion<StoredAnnotationVersionBinding> {
  final Value<String> id;
  final Value<String> publicationId;
  final Value<String> annotationId;
  final Value<String> versionId;
  final Value<String> locatorType;
  final Value<String> locatorValue;
  final Value<String> quote;
  final Value<String> anchorProof;
  final Value<String> originalJson;
  final Value<String?> previousId;
  final Value<DateTime> createdAt;
  final Value<DateTime?> revokedAt;
  final Value<int> rowid;
  const StoredAnnotationVersionBindingsCompanion({
    this.id = const Value.absent(),
    this.publicationId = const Value.absent(),
    this.annotationId = const Value.absent(),
    this.versionId = const Value.absent(),
    this.locatorType = const Value.absent(),
    this.locatorValue = const Value.absent(),
    this.quote = const Value.absent(),
    this.anchorProof = const Value.absent(),
    this.originalJson = const Value.absent(),
    this.previousId = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.revokedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  StoredAnnotationVersionBindingsCompanion.insert({
    required String id,
    required String publicationId,
    required String annotationId,
    required String versionId,
    required String locatorType,
    required String locatorValue,
    required String quote,
    required String anchorProof,
    required String originalJson,
    this.previousId = const Value.absent(),
    required DateTime createdAt,
    this.revokedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       publicationId = Value(publicationId),
       annotationId = Value(annotationId),
       versionId = Value(versionId),
       locatorType = Value(locatorType),
       locatorValue = Value(locatorValue),
       quote = Value(quote),
       anchorProof = Value(anchorProof),
       originalJson = Value(originalJson),
       createdAt = Value(createdAt);
  static Insertable<StoredAnnotationVersionBinding> custom({
    Expression<String>? id,
    Expression<String>? publicationId,
    Expression<String>? annotationId,
    Expression<String>? versionId,
    Expression<String>? locatorType,
    Expression<String>? locatorValue,
    Expression<String>? quote,
    Expression<String>? anchorProof,
    Expression<String>? originalJson,
    Expression<String>? previousId,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? revokedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (publicationId != null) 'publication_id': publicationId,
      if (annotationId != null) 'annotation_id': annotationId,
      if (versionId != null) 'version_id': versionId,
      if (locatorType != null) 'locator_type': locatorType,
      if (locatorValue != null) 'locator_value': locatorValue,
      if (quote != null) 'quote': quote,
      if (anchorProof != null) 'anchor_proof': anchorProof,
      if (originalJson != null) 'original_json': originalJson,
      if (previousId != null) 'previous_id': previousId,
      if (createdAt != null) 'created_at': createdAt,
      if (revokedAt != null) 'revoked_at': revokedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  StoredAnnotationVersionBindingsCompanion copyWith({
    Value<String>? id,
    Value<String>? publicationId,
    Value<String>? annotationId,
    Value<String>? versionId,
    Value<String>? locatorType,
    Value<String>? locatorValue,
    Value<String>? quote,
    Value<String>? anchorProof,
    Value<String>? originalJson,
    Value<String?>? previousId,
    Value<DateTime>? createdAt,
    Value<DateTime?>? revokedAt,
    Value<int>? rowid,
  }) {
    return StoredAnnotationVersionBindingsCompanion(
      id: id ?? this.id,
      publicationId: publicationId ?? this.publicationId,
      annotationId: annotationId ?? this.annotationId,
      versionId: versionId ?? this.versionId,
      locatorType: locatorType ?? this.locatorType,
      locatorValue: locatorValue ?? this.locatorValue,
      quote: quote ?? this.quote,
      anchorProof: anchorProof ?? this.anchorProof,
      originalJson: originalJson ?? this.originalJson,
      previousId: previousId ?? this.previousId,
      createdAt: createdAt ?? this.createdAt,
      revokedAt: revokedAt ?? this.revokedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (publicationId.present) {
      map['publication_id'] = Variable<String>(publicationId.value);
    }
    if (annotationId.present) {
      map['annotation_id'] = Variable<String>(annotationId.value);
    }
    if (versionId.present) {
      map['version_id'] = Variable<String>(versionId.value);
    }
    if (locatorType.present) {
      map['locator_type'] = Variable<String>(locatorType.value);
    }
    if (locatorValue.present) {
      map['locator_value'] = Variable<String>(locatorValue.value);
    }
    if (quote.present) {
      map['quote'] = Variable<String>(quote.value);
    }
    if (anchorProof.present) {
      map['anchor_proof'] = Variable<String>(anchorProof.value);
    }
    if (originalJson.present) {
      map['original_json'] = Variable<String>(originalJson.value);
    }
    if (previousId.present) {
      map['previous_id'] = Variable<String>(previousId.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (revokedAt.present) {
      map['revoked_at'] = Variable<DateTime>(revokedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('StoredAnnotationVersionBindingsCompanion(')
          ..write('id: $id, ')
          ..write('publicationId: $publicationId, ')
          ..write('annotationId: $annotationId, ')
          ..write('versionId: $versionId, ')
          ..write('locatorType: $locatorType, ')
          ..write('locatorValue: $locatorValue, ')
          ..write('quote: $quote, ')
          ..write('anchorProof: $anchorProof, ')
          ..write('originalJson: $originalJson, ')
          ..write('previousId: $previousId, ')
          ..write('createdAt: $createdAt, ')
          ..write('revokedAt: $revokedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $StoredPublicationVersionOperationsTable
    extends StoredPublicationVersionOperations
    with
        TableInfo<
          $StoredPublicationVersionOperationsTable,
          StoredPublicationVersionOperation
        > {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $StoredPublicationVersionOperationsTable(
    this.attachedDatabase, [
    this._alias,
  ]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _publicationIdMeta = const VerificationMeta(
    'publicationId',
  );
  @override
  late final GeneratedColumn<String> publicationId = GeneratedColumn<String>(
    'publication_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL REFERENCES stored_publications(id)',
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _stateMeta = const VerificationMeta('state');
  @override
  late final GeneratedColumn<String> state = GeneratedColumn<String>(
    'state',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadJsonMeta = const VerificationMeta(
    'payloadJson',
  );
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
    'payload_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    publicationId,
    kind,
    state,
    payloadJson,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'stored_publication_version_operations';
  @override
  VerificationContext validateIntegrity(
    Insertable<StoredPublicationVersionOperation> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('publication_id')) {
      context.handle(
        _publicationIdMeta,
        publicationId.isAcceptableOrUnknown(
          data['publication_id']!,
          _publicationIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_publicationIdMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('state')) {
      context.handle(
        _stateMeta,
        state.isAcceptableOrUnknown(data['state']!, _stateMeta),
      );
    } else if (isInserting) {
      context.missing(_stateMeta);
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  StoredPublicationVersionOperation map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return StoredPublicationVersionOperation(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      publicationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}publication_id'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      state: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}state'],
      )!,
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $StoredPublicationVersionOperationsTable createAlias(String alias) {
    return $StoredPublicationVersionOperationsTable(attachedDatabase, alias);
  }
}

class StoredPublicationVersionOperation extends DataClass
    implements Insertable<StoredPublicationVersionOperation> {
  final String id;
  final String publicationId;
  final String kind;
  final String state;
  final String payloadJson;
  final DateTime createdAt;
  const StoredPublicationVersionOperation({
    required this.id,
    required this.publicationId,
    required this.kind,
    required this.state,
    required this.payloadJson,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['publication_id'] = Variable<String>(publicationId);
    map['kind'] = Variable<String>(kind);
    map['state'] = Variable<String>(state);
    map['payload_json'] = Variable<String>(payloadJson);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  StoredPublicationVersionOperationsCompanion toCompanion(bool nullToAbsent) {
    return StoredPublicationVersionOperationsCompanion(
      id: Value(id),
      publicationId: Value(publicationId),
      kind: Value(kind),
      state: Value(state),
      payloadJson: Value(payloadJson),
      createdAt: Value(createdAt),
    );
  }

  factory StoredPublicationVersionOperation.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return StoredPublicationVersionOperation(
      id: serializer.fromJson<String>(json['id']),
      publicationId: serializer.fromJson<String>(json['publicationId']),
      kind: serializer.fromJson<String>(json['kind']),
      state: serializer.fromJson<String>(json['state']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'publicationId': serializer.toJson<String>(publicationId),
      'kind': serializer.toJson<String>(kind),
      'state': serializer.toJson<String>(state),
      'payloadJson': serializer.toJson<String>(payloadJson),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  StoredPublicationVersionOperation copyWith({
    String? id,
    String? publicationId,
    String? kind,
    String? state,
    String? payloadJson,
    DateTime? createdAt,
  }) => StoredPublicationVersionOperation(
    id: id ?? this.id,
    publicationId: publicationId ?? this.publicationId,
    kind: kind ?? this.kind,
    state: state ?? this.state,
    payloadJson: payloadJson ?? this.payloadJson,
    createdAt: createdAt ?? this.createdAt,
  );
  StoredPublicationVersionOperation copyWithCompanion(
    StoredPublicationVersionOperationsCompanion data,
  ) {
    return StoredPublicationVersionOperation(
      id: data.id.present ? data.id.value : this.id,
      publicationId: data.publicationId.present
          ? data.publicationId.value
          : this.publicationId,
      kind: data.kind.present ? data.kind.value : this.kind,
      state: data.state.present ? data.state.value : this.state,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('StoredPublicationVersionOperation(')
          ..write('id: $id, ')
          ..write('publicationId: $publicationId, ')
          ..write('kind: $kind, ')
          ..write('state: $state, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, publicationId, kind, state, payloadJson, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StoredPublicationVersionOperation &&
          other.id == this.id &&
          other.publicationId == this.publicationId &&
          other.kind == this.kind &&
          other.state == this.state &&
          other.payloadJson == this.payloadJson &&
          other.createdAt == this.createdAt);
}

class StoredPublicationVersionOperationsCompanion
    extends UpdateCompanion<StoredPublicationVersionOperation> {
  final Value<String> id;
  final Value<String> publicationId;
  final Value<String> kind;
  final Value<String> state;
  final Value<String> payloadJson;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const StoredPublicationVersionOperationsCompanion({
    this.id = const Value.absent(),
    this.publicationId = const Value.absent(),
    this.kind = const Value.absent(),
    this.state = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  StoredPublicationVersionOperationsCompanion.insert({
    required String id,
    required String publicationId,
    required String kind,
    required String state,
    required String payloadJson,
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       publicationId = Value(publicationId),
       kind = Value(kind),
       state = Value(state),
       payloadJson = Value(payloadJson),
       createdAt = Value(createdAt);
  static Insertable<StoredPublicationVersionOperation> custom({
    Expression<String>? id,
    Expression<String>? publicationId,
    Expression<String>? kind,
    Expression<String>? state,
    Expression<String>? payloadJson,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (publicationId != null) 'publication_id': publicationId,
      if (kind != null) 'kind': kind,
      if (state != null) 'state': state,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  StoredPublicationVersionOperationsCompanion copyWith({
    Value<String>? id,
    Value<String>? publicationId,
    Value<String>? kind,
    Value<String>? state,
    Value<String>? payloadJson,
    Value<DateTime>? createdAt,
    Value<int>? rowid,
  }) {
    return StoredPublicationVersionOperationsCompanion(
      id: id ?? this.id,
      publicationId: publicationId ?? this.publicationId,
      kind: kind ?? this.kind,
      state: state ?? this.state,
      payloadJson: payloadJson ?? this.payloadJson,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (publicationId.present) {
      map['publication_id'] = Variable<String>(publicationId.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (state.present) {
      map['state'] = Variable<String>(state.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('StoredPublicationVersionOperationsCompanion(')
          ..write('id: $id, ')
          ..write('publicationId: $publicationId, ')
          ..write('kind: $kind, ')
          ..write('state: $state, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$LocalDatabase extends GeneratedDatabase {
  _$LocalDatabase(QueryExecutor e) : super(e);
  $LocalDatabaseManager get managers => $LocalDatabaseManager(this);
  late final $StoredLibrarySourcesTable storedLibrarySources =
      $StoredLibrarySourcesTable(this);
  late final $StoredPublicationsTable storedPublications =
      $StoredPublicationsTable(this);
  late final $StoredReadingProgressesTable storedReadingProgresses =
      $StoredReadingProgressesTable(this);
  late final $StoredKavitaSyncsTable storedKavitaSyncs =
      $StoredKavitaSyncsTable(this);
  late final $StoredReadingBookmarksTable storedReadingBookmarks =
      $StoredReadingBookmarksTable(this);
  late final $StoredReadingAnnotationsTable storedReadingAnnotations =
      $StoredReadingAnnotationsTable(this);
  late final $StoredPublicationAssetsTable storedPublicationAssets =
      $StoredPublicationAssetsTable(this);
  late final $StoredBookCollectionsTable storedBookCollections =
      $StoredBookCollectionsTable(this);
  late final $StoredCollectionPublicationsTable storedCollectionPublications =
      $StoredCollectionPublicationsTable(this);
  late final $StoredBackupRestoresTable storedBackupRestores =
      $StoredBackupRestoresTable(this);
  late final $StoredReadingSessionsTable storedReadingSessions =
      $StoredReadingSessionsTable(this);
  late final $StoredReadingStatisticsStatesTable storedReadingStatisticsStates =
      $StoredReadingStatisticsStatesTable(this);
  late final $StoredAudioTracksTable storedAudioTracks =
      $StoredAudioTracksTable(this);
  late final $StoredPublicationVersionsTable storedPublicationVersions =
      $StoredPublicationVersionsTable(this);
  late final $StoredPublicationVersionHeadsTable storedPublicationVersionHeads =
      $StoredPublicationVersionHeadsTable(this);
  late final $StoredVersionProgressesTable storedVersionProgresses =
      $StoredVersionProgressesTable(this);
  late final $StoredAnnotationVersionBindingsTable
  storedAnnotationVersionBindings = $StoredAnnotationVersionBindingsTable(this);
  late final $StoredPublicationVersionOperationsTable
  storedPublicationVersionOperations = $StoredPublicationVersionOperationsTable(
    this,
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    storedLibrarySources,
    storedPublications,
    storedReadingProgresses,
    storedKavitaSyncs,
    storedReadingBookmarks,
    storedReadingAnnotations,
    storedPublicationAssets,
    storedBookCollections,
    storedCollectionPublications,
    storedBackupRestores,
    storedReadingSessions,
    storedReadingStatisticsStates,
    storedAudioTracks,
    storedPublicationVersions,
    storedPublicationVersionHeads,
    storedVersionProgresses,
    storedAnnotationVersionBindings,
    storedPublicationVersionOperations,
  ];
  @override
  StreamQueryUpdateRules get streamUpdateRules => const StreamQueryUpdateRules([
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'stored_publications',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('stored_kavita_syncs', kind: UpdateKind.delete)],
    ),
  ]);
}

typedef $$StoredLibrarySourcesTableCreateCompanionBuilder =
    StoredLibrarySourcesCompanion Function({
      required String id,
      required String kind,
      required String name,
      Value<String?> endpoint,
      Value<String?> pluginManifest,
      required DateTime createdAt,
      Value<int> rowid,
    });
typedef $$StoredLibrarySourcesTableUpdateCompanionBuilder =
    StoredLibrarySourcesCompanion Function({
      Value<String> id,
      Value<String> kind,
      Value<String> name,
      Value<String?> endpoint,
      Value<String?> pluginManifest,
      Value<DateTime> createdAt,
      Value<int> rowid,
    });

class $$StoredLibrarySourcesTableFilterComposer
    extends Composer<_$LocalDatabase, $StoredLibrarySourcesTable> {
  $$StoredLibrarySourcesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get endpoint => $composableBuilder(
    column: $table.endpoint,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get pluginManifest => $composableBuilder(
    column: $table.pluginManifest,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$StoredLibrarySourcesTableOrderingComposer
    extends Composer<_$LocalDatabase, $StoredLibrarySourcesTable> {
  $$StoredLibrarySourcesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get endpoint => $composableBuilder(
    column: $table.endpoint,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get pluginManifest => $composableBuilder(
    column: $table.pluginManifest,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$StoredLibrarySourcesTableAnnotationComposer
    extends Composer<_$LocalDatabase, $StoredLibrarySourcesTable> {
  $$StoredLibrarySourcesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get endpoint =>
      $composableBuilder(column: $table.endpoint, builder: (column) => column);

  GeneratedColumn<String> get pluginManifest => $composableBuilder(
    column: $table.pluginManifest,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$StoredLibrarySourcesTableTableManager
    extends
        RootTableManager<
          _$LocalDatabase,
          $StoredLibrarySourcesTable,
          StoredLibrarySource,
          $$StoredLibrarySourcesTableFilterComposer,
          $$StoredLibrarySourcesTableOrderingComposer,
          $$StoredLibrarySourcesTableAnnotationComposer,
          $$StoredLibrarySourcesTableCreateCompanionBuilder,
          $$StoredLibrarySourcesTableUpdateCompanionBuilder,
          (
            StoredLibrarySource,
            BaseReferences<
              _$LocalDatabase,
              $StoredLibrarySourcesTable,
              StoredLibrarySource
            >,
          ),
          StoredLibrarySource,
          PrefetchHooks Function()
        > {
  $$StoredLibrarySourcesTableTableManager(
    _$LocalDatabase db,
    $StoredLibrarySourcesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$StoredLibrarySourcesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$StoredLibrarySourcesTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$StoredLibrarySourcesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> endpoint = const Value.absent(),
                Value<String?> pluginManifest = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => StoredLibrarySourcesCompanion(
                id: id,
                kind: kind,
                name: name,
                endpoint: endpoint,
                pluginManifest: pluginManifest,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String kind,
                required String name,
                Value<String?> endpoint = const Value.absent(),
                Value<String?> pluginManifest = const Value.absent(),
                required DateTime createdAt,
                Value<int> rowid = const Value.absent(),
              }) => StoredLibrarySourcesCompanion.insert(
                id: id,
                kind: kind,
                name: name,
                endpoint: endpoint,
                pluginManifest: pluginManifest,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$StoredLibrarySourcesTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDatabase,
      $StoredLibrarySourcesTable,
      StoredLibrarySource,
      $$StoredLibrarySourcesTableFilterComposer,
      $$StoredLibrarySourcesTableOrderingComposer,
      $$StoredLibrarySourcesTableAnnotationComposer,
      $$StoredLibrarySourcesTableCreateCompanionBuilder,
      $$StoredLibrarySourcesTableUpdateCompanionBuilder,
      (
        StoredLibrarySource,
        BaseReferences<
          _$LocalDatabase,
          $StoredLibrarySourcesTable,
          StoredLibrarySource
        >,
      ),
      StoredLibrarySource,
      PrefetchHooks Function()
    >;
typedef $$StoredPublicationsTableCreateCompanionBuilder =
    StoredPublicationsCompanion Function({
      required String id,
      required String sourceId,
      required String title,
      Value<String> authorsJson,
      required String format,
      Value<String?> description,
      Value<String?> coverUri,
      Value<DateTime?> publishedAt,
      Value<String> tagsJson,
      Value<String> metadataJson,
      Value<String> userMetadataJson,
      required DateTime createdAt,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$StoredPublicationsTableUpdateCompanionBuilder =
    StoredPublicationsCompanion Function({
      Value<String> id,
      Value<String> sourceId,
      Value<String> title,
      Value<String> authorsJson,
      Value<String> format,
      Value<String?> description,
      Value<String?> coverUri,
      Value<DateTime?> publishedAt,
      Value<String> tagsJson,
      Value<String> metadataJson,
      Value<String> userMetadataJson,
      Value<DateTime> createdAt,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

final class $$StoredPublicationsTableReferences
    extends
        BaseReferences<
          _$LocalDatabase,
          $StoredPublicationsTable,
          StoredPublication
        > {
  $$StoredPublicationsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static MultiTypedResultKey<$StoredKavitaSyncsTable, List<StoredKavitaSync>>
  _storedKavitaSyncsRefsTable(_$LocalDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.storedKavitaSyncs,
        aliasName: $_aliasNameGenerator(
          db.storedPublications.id,
          db.storedKavitaSyncs.publicationId,
        ),
      );

  $$StoredKavitaSyncsTableProcessedTableManager get storedKavitaSyncsRefs {
    final manager = $$StoredKavitaSyncsTableTableManager(
      $_db,
      $_db.storedKavitaSyncs,
    ).filter((f) => f.publicationId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _storedKavitaSyncsRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<
    $StoredPublicationVersionsTable,
    List<StoredPublicationVersion>
  >
  _storedPublicationVersionsRefsTable(_$LocalDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.storedPublicationVersions,
        aliasName: $_aliasNameGenerator(
          db.storedPublications.id,
          db.storedPublicationVersions.publicationId,
        ),
      );

  $$StoredPublicationVersionsTableProcessedTableManager
  get storedPublicationVersionsRefs {
    final manager = $$StoredPublicationVersionsTableTableManager(
      $_db,
      $_db.storedPublicationVersions,
    ).filter((f) => f.publicationId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _storedPublicationVersionsRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<
    $StoredPublicationVersionHeadsTable,
    List<StoredPublicationVersionHead>
  >
  _storedPublicationVersionHeadsRefsTable(_$LocalDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.storedPublicationVersionHeads,
        aliasName: $_aliasNameGenerator(
          db.storedPublications.id,
          db.storedPublicationVersionHeads.publicationId,
        ),
      );

  $$StoredPublicationVersionHeadsTableProcessedTableManager
  get storedPublicationVersionHeadsRefs {
    final manager = $$StoredPublicationVersionHeadsTableTableManager(
      $_db,
      $_db.storedPublicationVersionHeads,
    ).filter((f) => f.publicationId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _storedPublicationVersionHeadsRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<
    $StoredVersionProgressesTable,
    List<StoredVersionProgressesData>
  >
  _storedVersionProgressesRefsTable(_$LocalDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.storedVersionProgresses,
        aliasName: $_aliasNameGenerator(
          db.storedPublications.id,
          db.storedVersionProgresses.publicationId,
        ),
      );

  $$StoredVersionProgressesTableProcessedTableManager
  get storedVersionProgressesRefs {
    final manager = $$StoredVersionProgressesTableTableManager(
      $_db,
      $_db.storedVersionProgresses,
    ).filter((f) => f.publicationId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _storedVersionProgressesRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<
    $StoredAnnotationVersionBindingsTable,
    List<StoredAnnotationVersionBinding>
  >
  _storedAnnotationVersionBindingsRefsTable(_$LocalDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.storedAnnotationVersionBindings,
        aliasName: $_aliasNameGenerator(
          db.storedPublications.id,
          db.storedAnnotationVersionBindings.publicationId,
        ),
      );

  $$StoredAnnotationVersionBindingsTableProcessedTableManager
  get storedAnnotationVersionBindingsRefs {
    final manager = $$StoredAnnotationVersionBindingsTableTableManager(
      $_db,
      $_db.storedAnnotationVersionBindings,
    ).filter((f) => f.publicationId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _storedAnnotationVersionBindingsRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<
    $StoredPublicationVersionOperationsTable,
    List<StoredPublicationVersionOperation>
  >
  _storedPublicationVersionOperationsRefsTable(_$LocalDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.storedPublicationVersionOperations,
        aliasName: $_aliasNameGenerator(
          db.storedPublications.id,
          db.storedPublicationVersionOperations.publicationId,
        ),
      );

  $$StoredPublicationVersionOperationsTableProcessedTableManager
  get storedPublicationVersionOperationsRefs {
    final manager = $$StoredPublicationVersionOperationsTableTableManager(
      $_db,
      $_db.storedPublicationVersionOperations,
    ).filter((f) => f.publicationId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _storedPublicationVersionOperationsRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$StoredPublicationsTableFilterComposer
    extends Composer<_$LocalDatabase, $StoredPublicationsTable> {
  $$StoredPublicationsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get authorsJson => $composableBuilder(
    column: $table.authorsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get format => $composableBuilder(
    column: $table.format,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get coverUri => $composableBuilder(
    column: $table.coverUri,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get publishedAt => $composableBuilder(
    column: $table.publishedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get tagsJson => $composableBuilder(
    column: $table.tagsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get metadataJson => $composableBuilder(
    column: $table.metadataJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get userMetadataJson => $composableBuilder(
    column: $table.userMetadataJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> storedKavitaSyncsRefs(
    Expression<bool> Function($$StoredKavitaSyncsTableFilterComposer f) f,
  ) {
    final $$StoredKavitaSyncsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.storedKavitaSyncs,
      getReferencedColumn: (t) => t.publicationId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$StoredKavitaSyncsTableFilterComposer(
            $db: $db,
            $table: $db.storedKavitaSyncs,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> storedPublicationVersionsRefs(
    Expression<bool> Function($$StoredPublicationVersionsTableFilterComposer f)
    f,
  ) {
    final $$StoredPublicationVersionsTableFilterComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.storedPublicationVersions,
          getReferencedColumn: (t) => t.publicationId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$StoredPublicationVersionsTableFilterComposer(
                $db: $db,
                $table: $db.storedPublicationVersions,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }

  Expression<bool> storedPublicationVersionHeadsRefs(
    Expression<bool> Function(
      $$StoredPublicationVersionHeadsTableFilterComposer f,
    )
    f,
  ) {
    final $$StoredPublicationVersionHeadsTableFilterComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.storedPublicationVersionHeads,
          getReferencedColumn: (t) => t.publicationId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$StoredPublicationVersionHeadsTableFilterComposer(
                $db: $db,
                $table: $db.storedPublicationVersionHeads,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }

  Expression<bool> storedVersionProgressesRefs(
    Expression<bool> Function($$StoredVersionProgressesTableFilterComposer f) f,
  ) {
    final $$StoredVersionProgressesTableFilterComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.storedVersionProgresses,
          getReferencedColumn: (t) => t.publicationId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$StoredVersionProgressesTableFilterComposer(
                $db: $db,
                $table: $db.storedVersionProgresses,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }

  Expression<bool> storedAnnotationVersionBindingsRefs(
    Expression<bool> Function(
      $$StoredAnnotationVersionBindingsTableFilterComposer f,
    )
    f,
  ) {
    final $$StoredAnnotationVersionBindingsTableFilterComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.storedAnnotationVersionBindings,
          getReferencedColumn: (t) => t.publicationId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$StoredAnnotationVersionBindingsTableFilterComposer(
                $db: $db,
                $table: $db.storedAnnotationVersionBindings,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }

  Expression<bool> storedPublicationVersionOperationsRefs(
    Expression<bool> Function(
      $$StoredPublicationVersionOperationsTableFilterComposer f,
    )
    f,
  ) {
    final $$StoredPublicationVersionOperationsTableFilterComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.storedPublicationVersionOperations,
          getReferencedColumn: (t) => t.publicationId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$StoredPublicationVersionOperationsTableFilterComposer(
                $db: $db,
                $table: $db.storedPublicationVersionOperations,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }
}

class $$StoredPublicationsTableOrderingComposer
    extends Composer<_$LocalDatabase, $StoredPublicationsTable> {
  $$StoredPublicationsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get authorsJson => $composableBuilder(
    column: $table.authorsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get format => $composableBuilder(
    column: $table.format,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get coverUri => $composableBuilder(
    column: $table.coverUri,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get publishedAt => $composableBuilder(
    column: $table.publishedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get tagsJson => $composableBuilder(
    column: $table.tagsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get metadataJson => $composableBuilder(
    column: $table.metadataJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get userMetadataJson => $composableBuilder(
    column: $table.userMetadataJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$StoredPublicationsTableAnnotationComposer
    extends Composer<_$LocalDatabase, $StoredPublicationsTable> {
  $$StoredPublicationsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get sourceId =>
      $composableBuilder(column: $table.sourceId, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get authorsJson => $composableBuilder(
    column: $table.authorsJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get format =>
      $composableBuilder(column: $table.format, builder: (column) => column);

  GeneratedColumn<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => column,
  );

  GeneratedColumn<String> get coverUri =>
      $composableBuilder(column: $table.coverUri, builder: (column) => column);

  GeneratedColumn<DateTime> get publishedAt => $composableBuilder(
    column: $table.publishedAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get tagsJson =>
      $composableBuilder(column: $table.tagsJson, builder: (column) => column);

  GeneratedColumn<String> get metadataJson => $composableBuilder(
    column: $table.metadataJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get userMetadataJson => $composableBuilder(
    column: $table.userMetadataJson,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  Expression<T> storedKavitaSyncsRefs<T extends Object>(
    Expression<T> Function($$StoredKavitaSyncsTableAnnotationComposer a) f,
  ) {
    final $$StoredKavitaSyncsTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.storedKavitaSyncs,
          getReferencedColumn: (t) => t.publicationId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$StoredKavitaSyncsTableAnnotationComposer(
                $db: $db,
                $table: $db.storedKavitaSyncs,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }

  Expression<T> storedPublicationVersionsRefs<T extends Object>(
    Expression<T> Function($$StoredPublicationVersionsTableAnnotationComposer a)
    f,
  ) {
    final $$StoredPublicationVersionsTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.storedPublicationVersions,
          getReferencedColumn: (t) => t.publicationId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$StoredPublicationVersionsTableAnnotationComposer(
                $db: $db,
                $table: $db.storedPublicationVersions,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }

  Expression<T> storedPublicationVersionHeadsRefs<T extends Object>(
    Expression<T> Function(
      $$StoredPublicationVersionHeadsTableAnnotationComposer a,
    )
    f,
  ) {
    final $$StoredPublicationVersionHeadsTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.storedPublicationVersionHeads,
          getReferencedColumn: (t) => t.publicationId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$StoredPublicationVersionHeadsTableAnnotationComposer(
                $db: $db,
                $table: $db.storedPublicationVersionHeads,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }

  Expression<T> storedVersionProgressesRefs<T extends Object>(
    Expression<T> Function($$StoredVersionProgressesTableAnnotationComposer a)
    f,
  ) {
    final $$StoredVersionProgressesTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.storedVersionProgresses,
          getReferencedColumn: (t) => t.publicationId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$StoredVersionProgressesTableAnnotationComposer(
                $db: $db,
                $table: $db.storedVersionProgresses,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }

  Expression<T> storedAnnotationVersionBindingsRefs<T extends Object>(
    Expression<T> Function(
      $$StoredAnnotationVersionBindingsTableAnnotationComposer a,
    )
    f,
  ) {
    final $$StoredAnnotationVersionBindingsTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.storedAnnotationVersionBindings,
          getReferencedColumn: (t) => t.publicationId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$StoredAnnotationVersionBindingsTableAnnotationComposer(
                $db: $db,
                $table: $db.storedAnnotationVersionBindings,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }

  Expression<T> storedPublicationVersionOperationsRefs<T extends Object>(
    Expression<T> Function(
      $$StoredPublicationVersionOperationsTableAnnotationComposer a,
    )
    f,
  ) {
    final $$StoredPublicationVersionOperationsTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.storedPublicationVersionOperations,
          getReferencedColumn: (t) => t.publicationId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$StoredPublicationVersionOperationsTableAnnotationComposer(
                $db: $db,
                $table: $db.storedPublicationVersionOperations,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }
}

class $$StoredPublicationsTableTableManager
    extends
        RootTableManager<
          _$LocalDatabase,
          $StoredPublicationsTable,
          StoredPublication,
          $$StoredPublicationsTableFilterComposer,
          $$StoredPublicationsTableOrderingComposer,
          $$StoredPublicationsTableAnnotationComposer,
          $$StoredPublicationsTableCreateCompanionBuilder,
          $$StoredPublicationsTableUpdateCompanionBuilder,
          (StoredPublication, $$StoredPublicationsTableReferences),
          StoredPublication,
          PrefetchHooks Function({
            bool storedKavitaSyncsRefs,
            bool storedPublicationVersionsRefs,
            bool storedPublicationVersionHeadsRefs,
            bool storedVersionProgressesRefs,
            bool storedAnnotationVersionBindingsRefs,
            bool storedPublicationVersionOperationsRefs,
          })
        > {
  $$StoredPublicationsTableTableManager(
    _$LocalDatabase db,
    $StoredPublicationsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$StoredPublicationsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$StoredPublicationsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$StoredPublicationsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> sourceId = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> authorsJson = const Value.absent(),
                Value<String> format = const Value.absent(),
                Value<String?> description = const Value.absent(),
                Value<String?> coverUri = const Value.absent(),
                Value<DateTime?> publishedAt = const Value.absent(),
                Value<String> tagsJson = const Value.absent(),
                Value<String> metadataJson = const Value.absent(),
                Value<String> userMetadataJson = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => StoredPublicationsCompanion(
                id: id,
                sourceId: sourceId,
                title: title,
                authorsJson: authorsJson,
                format: format,
                description: description,
                coverUri: coverUri,
                publishedAt: publishedAt,
                tagsJson: tagsJson,
                metadataJson: metadataJson,
                userMetadataJson: userMetadataJson,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String sourceId,
                required String title,
                Value<String> authorsJson = const Value.absent(),
                required String format,
                Value<String?> description = const Value.absent(),
                Value<String?> coverUri = const Value.absent(),
                Value<DateTime?> publishedAt = const Value.absent(),
                Value<String> tagsJson = const Value.absent(),
                Value<String> metadataJson = const Value.absent(),
                Value<String> userMetadataJson = const Value.absent(),
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => StoredPublicationsCompanion.insert(
                id: id,
                sourceId: sourceId,
                title: title,
                authorsJson: authorsJson,
                format: format,
                description: description,
                coverUri: coverUri,
                publishedAt: publishedAt,
                tagsJson: tagsJson,
                metadataJson: metadataJson,
                userMetadataJson: userMetadataJson,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$StoredPublicationsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                storedKavitaSyncsRefs = false,
                storedPublicationVersionsRefs = false,
                storedPublicationVersionHeadsRefs = false,
                storedVersionProgressesRefs = false,
                storedAnnotationVersionBindingsRefs = false,
                storedPublicationVersionOperationsRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (storedKavitaSyncsRefs) db.storedKavitaSyncs,
                    if (storedPublicationVersionsRefs)
                      db.storedPublicationVersions,
                    if (storedPublicationVersionHeadsRefs)
                      db.storedPublicationVersionHeads,
                    if (storedVersionProgressesRefs) db.storedVersionProgresses,
                    if (storedAnnotationVersionBindingsRefs)
                      db.storedAnnotationVersionBindings,
                    if (storedPublicationVersionOperationsRefs)
                      db.storedPublicationVersionOperations,
                  ],
                  addJoins: null,
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (storedKavitaSyncsRefs)
                        await $_getPrefetchedData<
                          StoredPublication,
                          $StoredPublicationsTable,
                          StoredKavitaSync
                        >(
                          currentTable: table,
                          referencedTable: $$StoredPublicationsTableReferences
                              ._storedKavitaSyncsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$StoredPublicationsTableReferences(
                                db,
                                table,
                                p0,
                              ).storedKavitaSyncsRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.publicationId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (storedPublicationVersionsRefs)
                        await $_getPrefetchedData<
                          StoredPublication,
                          $StoredPublicationsTable,
                          StoredPublicationVersion
                        >(
                          currentTable: table,
                          referencedTable: $$StoredPublicationsTableReferences
                              ._storedPublicationVersionsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$StoredPublicationsTableReferences(
                                db,
                                table,
                                p0,
                              ).storedPublicationVersionsRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.publicationId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (storedPublicationVersionHeadsRefs)
                        await $_getPrefetchedData<
                          StoredPublication,
                          $StoredPublicationsTable,
                          StoredPublicationVersionHead
                        >(
                          currentTable: table,
                          referencedTable: $$StoredPublicationsTableReferences
                              ._storedPublicationVersionHeadsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$StoredPublicationsTableReferences(
                                db,
                                table,
                                p0,
                              ).storedPublicationVersionHeadsRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.publicationId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (storedVersionProgressesRefs)
                        await $_getPrefetchedData<
                          StoredPublication,
                          $StoredPublicationsTable,
                          StoredVersionProgressesData
                        >(
                          currentTable: table,
                          referencedTable: $$StoredPublicationsTableReferences
                              ._storedVersionProgressesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$StoredPublicationsTableReferences(
                                db,
                                table,
                                p0,
                              ).storedVersionProgressesRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.publicationId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (storedAnnotationVersionBindingsRefs)
                        await $_getPrefetchedData<
                          StoredPublication,
                          $StoredPublicationsTable,
                          StoredAnnotationVersionBinding
                        >(
                          currentTable: table,
                          referencedTable: $$StoredPublicationsTableReferences
                              ._storedAnnotationVersionBindingsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$StoredPublicationsTableReferences(
                                db,
                                table,
                                p0,
                              ).storedAnnotationVersionBindingsRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.publicationId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (storedPublicationVersionOperationsRefs)
                        await $_getPrefetchedData<
                          StoredPublication,
                          $StoredPublicationsTable,
                          StoredPublicationVersionOperation
                        >(
                          currentTable: table,
                          referencedTable: $$StoredPublicationsTableReferences
                              ._storedPublicationVersionOperationsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$StoredPublicationsTableReferences(
                                db,
                                table,
                                p0,
                              ).storedPublicationVersionOperationsRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.publicationId == item.id,
                              ),
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$StoredPublicationsTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDatabase,
      $StoredPublicationsTable,
      StoredPublication,
      $$StoredPublicationsTableFilterComposer,
      $$StoredPublicationsTableOrderingComposer,
      $$StoredPublicationsTableAnnotationComposer,
      $$StoredPublicationsTableCreateCompanionBuilder,
      $$StoredPublicationsTableUpdateCompanionBuilder,
      (StoredPublication, $$StoredPublicationsTableReferences),
      StoredPublication,
      PrefetchHooks Function({
        bool storedKavitaSyncsRefs,
        bool storedPublicationVersionsRefs,
        bool storedPublicationVersionHeadsRefs,
        bool storedVersionProgressesRefs,
        bool storedAnnotationVersionBindingsRefs,
        bool storedPublicationVersionOperationsRefs,
      })
    >;
typedef $$StoredReadingProgressesTableCreateCompanionBuilder =
    StoredReadingProgressesCompanion Function({
      required String publicationId,
      required String locatorType,
      required String locatorValue,
      Value<double?> progression,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$StoredReadingProgressesTableUpdateCompanionBuilder =
    StoredReadingProgressesCompanion Function({
      Value<String> publicationId,
      Value<String> locatorType,
      Value<String> locatorValue,
      Value<double?> progression,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$StoredReadingProgressesTableFilterComposer
    extends Composer<_$LocalDatabase, $StoredReadingProgressesTable> {
  $$StoredReadingProgressesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get publicationId => $composableBuilder(
    column: $table.publicationId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get locatorType => $composableBuilder(
    column: $table.locatorType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get locatorValue => $composableBuilder(
    column: $table.locatorValue,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get progression => $composableBuilder(
    column: $table.progression,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$StoredReadingProgressesTableOrderingComposer
    extends Composer<_$LocalDatabase, $StoredReadingProgressesTable> {
  $$StoredReadingProgressesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get publicationId => $composableBuilder(
    column: $table.publicationId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get locatorType => $composableBuilder(
    column: $table.locatorType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get locatorValue => $composableBuilder(
    column: $table.locatorValue,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get progression => $composableBuilder(
    column: $table.progression,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$StoredReadingProgressesTableAnnotationComposer
    extends Composer<_$LocalDatabase, $StoredReadingProgressesTable> {
  $$StoredReadingProgressesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get publicationId => $composableBuilder(
    column: $table.publicationId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get locatorType => $composableBuilder(
    column: $table.locatorType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get locatorValue => $composableBuilder(
    column: $table.locatorValue,
    builder: (column) => column,
  );

  GeneratedColumn<double> get progression => $composableBuilder(
    column: $table.progression,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$StoredReadingProgressesTableTableManager
    extends
        RootTableManager<
          _$LocalDatabase,
          $StoredReadingProgressesTable,
          StoredReadingProgressesData,
          $$StoredReadingProgressesTableFilterComposer,
          $$StoredReadingProgressesTableOrderingComposer,
          $$StoredReadingProgressesTableAnnotationComposer,
          $$StoredReadingProgressesTableCreateCompanionBuilder,
          $$StoredReadingProgressesTableUpdateCompanionBuilder,
          (
            StoredReadingProgressesData,
            BaseReferences<
              _$LocalDatabase,
              $StoredReadingProgressesTable,
              StoredReadingProgressesData
            >,
          ),
          StoredReadingProgressesData,
          PrefetchHooks Function()
        > {
  $$StoredReadingProgressesTableTableManager(
    _$LocalDatabase db,
    $StoredReadingProgressesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$StoredReadingProgressesTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$StoredReadingProgressesTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$StoredReadingProgressesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> publicationId = const Value.absent(),
                Value<String> locatorType = const Value.absent(),
                Value<String> locatorValue = const Value.absent(),
                Value<double?> progression = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => StoredReadingProgressesCompanion(
                publicationId: publicationId,
                locatorType: locatorType,
                locatorValue: locatorValue,
                progression: progression,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String publicationId,
                required String locatorType,
                required String locatorValue,
                Value<double?> progression = const Value.absent(),
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => StoredReadingProgressesCompanion.insert(
                publicationId: publicationId,
                locatorType: locatorType,
                locatorValue: locatorValue,
                progression: progression,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$StoredReadingProgressesTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDatabase,
      $StoredReadingProgressesTable,
      StoredReadingProgressesData,
      $$StoredReadingProgressesTableFilterComposer,
      $$StoredReadingProgressesTableOrderingComposer,
      $$StoredReadingProgressesTableAnnotationComposer,
      $$StoredReadingProgressesTableCreateCompanionBuilder,
      $$StoredReadingProgressesTableUpdateCompanionBuilder,
      (
        StoredReadingProgressesData,
        BaseReferences<
          _$LocalDatabase,
          $StoredReadingProgressesTable,
          StoredReadingProgressesData
        >,
      ),
      StoredReadingProgressesData,
      PrefetchHooks Function()
    >;
typedef $$StoredKavitaSyncsTableCreateCompanionBuilder =
    StoredKavitaSyncsCompanion Function({
      required String publicationId,
      required String recordJson,
      Value<int> rowid,
    });
typedef $$StoredKavitaSyncsTableUpdateCompanionBuilder =
    StoredKavitaSyncsCompanion Function({
      Value<String> publicationId,
      Value<String> recordJson,
      Value<int> rowid,
    });

final class $$StoredKavitaSyncsTableReferences
    extends
        BaseReferences<
          _$LocalDatabase,
          $StoredKavitaSyncsTable,
          StoredKavitaSync
        > {
  $$StoredKavitaSyncsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $StoredPublicationsTable _publicationIdTable(_$LocalDatabase db) =>
      db.storedPublications.createAlias(
        $_aliasNameGenerator(
          db.storedKavitaSyncs.publicationId,
          db.storedPublications.id,
        ),
      );

  $$StoredPublicationsTableProcessedTableManager get publicationId {
    final $_column = $_itemColumn<String>('publication_id')!;

    final manager = $$StoredPublicationsTableTableManager(
      $_db,
      $_db.storedPublications,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_publicationIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$StoredKavitaSyncsTableFilterComposer
    extends Composer<_$LocalDatabase, $StoredKavitaSyncsTable> {
  $$StoredKavitaSyncsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get recordJson => $composableBuilder(
    column: $table.recordJson,
    builder: (column) => ColumnFilters(column),
  );

  $$StoredPublicationsTableFilterComposer get publicationId {
    final $$StoredPublicationsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.publicationId,
      referencedTable: $db.storedPublications,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$StoredPublicationsTableFilterComposer(
            $db: $db,
            $table: $db.storedPublications,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$StoredKavitaSyncsTableOrderingComposer
    extends Composer<_$LocalDatabase, $StoredKavitaSyncsTable> {
  $$StoredKavitaSyncsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get recordJson => $composableBuilder(
    column: $table.recordJson,
    builder: (column) => ColumnOrderings(column),
  );

  $$StoredPublicationsTableOrderingComposer get publicationId {
    final $$StoredPublicationsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.publicationId,
      referencedTable: $db.storedPublications,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$StoredPublicationsTableOrderingComposer(
            $db: $db,
            $table: $db.storedPublications,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$StoredKavitaSyncsTableAnnotationComposer
    extends Composer<_$LocalDatabase, $StoredKavitaSyncsTable> {
  $$StoredKavitaSyncsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get recordJson => $composableBuilder(
    column: $table.recordJson,
    builder: (column) => column,
  );

  $$StoredPublicationsTableAnnotationComposer get publicationId {
    final $$StoredPublicationsTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.publicationId,
          referencedTable: $db.storedPublications,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$StoredPublicationsTableAnnotationComposer(
                $db: $db,
                $table: $db.storedPublications,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }
}

class $$StoredKavitaSyncsTableTableManager
    extends
        RootTableManager<
          _$LocalDatabase,
          $StoredKavitaSyncsTable,
          StoredKavitaSync,
          $$StoredKavitaSyncsTableFilterComposer,
          $$StoredKavitaSyncsTableOrderingComposer,
          $$StoredKavitaSyncsTableAnnotationComposer,
          $$StoredKavitaSyncsTableCreateCompanionBuilder,
          $$StoredKavitaSyncsTableUpdateCompanionBuilder,
          (StoredKavitaSync, $$StoredKavitaSyncsTableReferences),
          StoredKavitaSync,
          PrefetchHooks Function({bool publicationId})
        > {
  $$StoredKavitaSyncsTableTableManager(
    _$LocalDatabase db,
    $StoredKavitaSyncsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$StoredKavitaSyncsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$StoredKavitaSyncsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$StoredKavitaSyncsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> publicationId = const Value.absent(),
                Value<String> recordJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => StoredKavitaSyncsCompanion(
                publicationId: publicationId,
                recordJson: recordJson,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String publicationId,
                required String recordJson,
                Value<int> rowid = const Value.absent(),
              }) => StoredKavitaSyncsCompanion.insert(
                publicationId: publicationId,
                recordJson: recordJson,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$StoredKavitaSyncsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({publicationId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (publicationId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.publicationId,
                                referencedTable:
                                    $$StoredKavitaSyncsTableReferences
                                        ._publicationIdTable(db),
                                referencedColumn:
                                    $$StoredKavitaSyncsTableReferences
                                        ._publicationIdTable(db)
                                        .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$StoredKavitaSyncsTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDatabase,
      $StoredKavitaSyncsTable,
      StoredKavitaSync,
      $$StoredKavitaSyncsTableFilterComposer,
      $$StoredKavitaSyncsTableOrderingComposer,
      $$StoredKavitaSyncsTableAnnotationComposer,
      $$StoredKavitaSyncsTableCreateCompanionBuilder,
      $$StoredKavitaSyncsTableUpdateCompanionBuilder,
      (StoredKavitaSync, $$StoredKavitaSyncsTableReferences),
      StoredKavitaSync,
      PrefetchHooks Function({bool publicationId})
    >;
typedef $$StoredReadingBookmarksTableCreateCompanionBuilder =
    StoredReadingBookmarksCompanion Function({
      required String id,
      required String publicationId,
      required String name,
      required String locatorType,
      required String locatorValue,
      required DateTime createdAt,
      Value<int> rowid,
    });
typedef $$StoredReadingBookmarksTableUpdateCompanionBuilder =
    StoredReadingBookmarksCompanion Function({
      Value<String> id,
      Value<String> publicationId,
      Value<String> name,
      Value<String> locatorType,
      Value<String> locatorValue,
      Value<DateTime> createdAt,
      Value<int> rowid,
    });

class $$StoredReadingBookmarksTableFilterComposer
    extends Composer<_$LocalDatabase, $StoredReadingBookmarksTable> {
  $$StoredReadingBookmarksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get publicationId => $composableBuilder(
    column: $table.publicationId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get locatorType => $composableBuilder(
    column: $table.locatorType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get locatorValue => $composableBuilder(
    column: $table.locatorValue,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$StoredReadingBookmarksTableOrderingComposer
    extends Composer<_$LocalDatabase, $StoredReadingBookmarksTable> {
  $$StoredReadingBookmarksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get publicationId => $composableBuilder(
    column: $table.publicationId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get locatorType => $composableBuilder(
    column: $table.locatorType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get locatorValue => $composableBuilder(
    column: $table.locatorValue,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$StoredReadingBookmarksTableAnnotationComposer
    extends Composer<_$LocalDatabase, $StoredReadingBookmarksTable> {
  $$StoredReadingBookmarksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get publicationId => $composableBuilder(
    column: $table.publicationId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get locatorType => $composableBuilder(
    column: $table.locatorType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get locatorValue => $composableBuilder(
    column: $table.locatorValue,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$StoredReadingBookmarksTableTableManager
    extends
        RootTableManager<
          _$LocalDatabase,
          $StoredReadingBookmarksTable,
          StoredReadingBookmark,
          $$StoredReadingBookmarksTableFilterComposer,
          $$StoredReadingBookmarksTableOrderingComposer,
          $$StoredReadingBookmarksTableAnnotationComposer,
          $$StoredReadingBookmarksTableCreateCompanionBuilder,
          $$StoredReadingBookmarksTableUpdateCompanionBuilder,
          (
            StoredReadingBookmark,
            BaseReferences<
              _$LocalDatabase,
              $StoredReadingBookmarksTable,
              StoredReadingBookmark
            >,
          ),
          StoredReadingBookmark,
          PrefetchHooks Function()
        > {
  $$StoredReadingBookmarksTableTableManager(
    _$LocalDatabase db,
    $StoredReadingBookmarksTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$StoredReadingBookmarksTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$StoredReadingBookmarksTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$StoredReadingBookmarksTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> publicationId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> locatorType = const Value.absent(),
                Value<String> locatorValue = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => StoredReadingBookmarksCompanion(
                id: id,
                publicationId: publicationId,
                name: name,
                locatorType: locatorType,
                locatorValue: locatorValue,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String publicationId,
                required String name,
                required String locatorType,
                required String locatorValue,
                required DateTime createdAt,
                Value<int> rowid = const Value.absent(),
              }) => StoredReadingBookmarksCompanion.insert(
                id: id,
                publicationId: publicationId,
                name: name,
                locatorType: locatorType,
                locatorValue: locatorValue,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$StoredReadingBookmarksTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDatabase,
      $StoredReadingBookmarksTable,
      StoredReadingBookmark,
      $$StoredReadingBookmarksTableFilterComposer,
      $$StoredReadingBookmarksTableOrderingComposer,
      $$StoredReadingBookmarksTableAnnotationComposer,
      $$StoredReadingBookmarksTableCreateCompanionBuilder,
      $$StoredReadingBookmarksTableUpdateCompanionBuilder,
      (
        StoredReadingBookmark,
        BaseReferences<
          _$LocalDatabase,
          $StoredReadingBookmarksTable,
          StoredReadingBookmark
        >,
      ),
      StoredReadingBookmark,
      PrefetchHooks Function()
    >;
typedef $$StoredReadingAnnotationsTableCreateCompanionBuilder =
    StoredReadingAnnotationsCompanion Function({
      required String id,
      required String publicationId,
      required String locatorType,
      required String locatorValue,
      required String quote,
      Value<String?> anchorProof,
      required String color,
      required String note,
      required DateTime createdAt,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$StoredReadingAnnotationsTableUpdateCompanionBuilder =
    StoredReadingAnnotationsCompanion Function({
      Value<String> id,
      Value<String> publicationId,
      Value<String> locatorType,
      Value<String> locatorValue,
      Value<String> quote,
      Value<String?> anchorProof,
      Value<String> color,
      Value<String> note,
      Value<DateTime> createdAt,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$StoredReadingAnnotationsTableFilterComposer
    extends Composer<_$LocalDatabase, $StoredReadingAnnotationsTable> {
  $$StoredReadingAnnotationsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get publicationId => $composableBuilder(
    column: $table.publicationId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get locatorType => $composableBuilder(
    column: $table.locatorType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get locatorValue => $composableBuilder(
    column: $table.locatorValue,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get quote => $composableBuilder(
    column: $table.quote,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get anchorProof => $composableBuilder(
    column: $table.anchorProof,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get color => $composableBuilder(
    column: $table.color,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$StoredReadingAnnotationsTableOrderingComposer
    extends Composer<_$LocalDatabase, $StoredReadingAnnotationsTable> {
  $$StoredReadingAnnotationsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get publicationId => $composableBuilder(
    column: $table.publicationId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get locatorType => $composableBuilder(
    column: $table.locatorType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get locatorValue => $composableBuilder(
    column: $table.locatorValue,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get quote => $composableBuilder(
    column: $table.quote,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get anchorProof => $composableBuilder(
    column: $table.anchorProof,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get color => $composableBuilder(
    column: $table.color,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$StoredReadingAnnotationsTableAnnotationComposer
    extends Composer<_$LocalDatabase, $StoredReadingAnnotationsTable> {
  $$StoredReadingAnnotationsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get publicationId => $composableBuilder(
    column: $table.publicationId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get locatorType => $composableBuilder(
    column: $table.locatorType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get locatorValue => $composableBuilder(
    column: $table.locatorValue,
    builder: (column) => column,
  );

  GeneratedColumn<String> get quote =>
      $composableBuilder(column: $table.quote, builder: (column) => column);

  GeneratedColumn<String> get anchorProof => $composableBuilder(
    column: $table.anchorProof,
    builder: (column) => column,
  );

  GeneratedColumn<String> get color =>
      $composableBuilder(column: $table.color, builder: (column) => column);

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$StoredReadingAnnotationsTableTableManager
    extends
        RootTableManager<
          _$LocalDatabase,
          $StoredReadingAnnotationsTable,
          StoredReadingAnnotation,
          $$StoredReadingAnnotationsTableFilterComposer,
          $$StoredReadingAnnotationsTableOrderingComposer,
          $$StoredReadingAnnotationsTableAnnotationComposer,
          $$StoredReadingAnnotationsTableCreateCompanionBuilder,
          $$StoredReadingAnnotationsTableUpdateCompanionBuilder,
          (
            StoredReadingAnnotation,
            BaseReferences<
              _$LocalDatabase,
              $StoredReadingAnnotationsTable,
              StoredReadingAnnotation
            >,
          ),
          StoredReadingAnnotation,
          PrefetchHooks Function()
        > {
  $$StoredReadingAnnotationsTableTableManager(
    _$LocalDatabase db,
    $StoredReadingAnnotationsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$StoredReadingAnnotationsTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$StoredReadingAnnotationsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$StoredReadingAnnotationsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> publicationId = const Value.absent(),
                Value<String> locatorType = const Value.absent(),
                Value<String> locatorValue = const Value.absent(),
                Value<String> quote = const Value.absent(),
                Value<String?> anchorProof = const Value.absent(),
                Value<String> color = const Value.absent(),
                Value<String> note = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => StoredReadingAnnotationsCompanion(
                id: id,
                publicationId: publicationId,
                locatorType: locatorType,
                locatorValue: locatorValue,
                quote: quote,
                anchorProof: anchorProof,
                color: color,
                note: note,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String publicationId,
                required String locatorType,
                required String locatorValue,
                required String quote,
                Value<String?> anchorProof = const Value.absent(),
                required String color,
                required String note,
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => StoredReadingAnnotationsCompanion.insert(
                id: id,
                publicationId: publicationId,
                locatorType: locatorType,
                locatorValue: locatorValue,
                quote: quote,
                anchorProof: anchorProof,
                color: color,
                note: note,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$StoredReadingAnnotationsTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDatabase,
      $StoredReadingAnnotationsTable,
      StoredReadingAnnotation,
      $$StoredReadingAnnotationsTableFilterComposer,
      $$StoredReadingAnnotationsTableOrderingComposer,
      $$StoredReadingAnnotationsTableAnnotationComposer,
      $$StoredReadingAnnotationsTableCreateCompanionBuilder,
      $$StoredReadingAnnotationsTableUpdateCompanionBuilder,
      (
        StoredReadingAnnotation,
        BaseReferences<
          _$LocalDatabase,
          $StoredReadingAnnotationsTable,
          StoredReadingAnnotation
        >,
      ),
      StoredReadingAnnotation,
      PrefetchHooks Function()
    >;
typedef $$StoredPublicationAssetsTableCreateCompanionBuilder =
    StoredPublicationAssetsCompanion Function({
      required String id,
      required String publicationId,
      required String kind,
      required String location,
      Value<String?> mediaType,
      required DateTime createdAt,
      Value<int> rowid,
    });
typedef $$StoredPublicationAssetsTableUpdateCompanionBuilder =
    StoredPublicationAssetsCompanion Function({
      Value<String> id,
      Value<String> publicationId,
      Value<String> kind,
      Value<String> location,
      Value<String?> mediaType,
      Value<DateTime> createdAt,
      Value<int> rowid,
    });

class $$StoredPublicationAssetsTableFilterComposer
    extends Composer<_$LocalDatabase, $StoredPublicationAssetsTable> {
  $$StoredPublicationAssetsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get publicationId => $composableBuilder(
    column: $table.publicationId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get location => $composableBuilder(
    column: $table.location,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get mediaType => $composableBuilder(
    column: $table.mediaType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$StoredPublicationAssetsTableOrderingComposer
    extends Composer<_$LocalDatabase, $StoredPublicationAssetsTable> {
  $$StoredPublicationAssetsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get publicationId => $composableBuilder(
    column: $table.publicationId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get location => $composableBuilder(
    column: $table.location,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get mediaType => $composableBuilder(
    column: $table.mediaType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$StoredPublicationAssetsTableAnnotationComposer
    extends Composer<_$LocalDatabase, $StoredPublicationAssetsTable> {
  $$StoredPublicationAssetsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get publicationId => $composableBuilder(
    column: $table.publicationId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get location =>
      $composableBuilder(column: $table.location, builder: (column) => column);

  GeneratedColumn<String> get mediaType =>
      $composableBuilder(column: $table.mediaType, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$StoredPublicationAssetsTableTableManager
    extends
        RootTableManager<
          _$LocalDatabase,
          $StoredPublicationAssetsTable,
          StoredPublicationAsset,
          $$StoredPublicationAssetsTableFilterComposer,
          $$StoredPublicationAssetsTableOrderingComposer,
          $$StoredPublicationAssetsTableAnnotationComposer,
          $$StoredPublicationAssetsTableCreateCompanionBuilder,
          $$StoredPublicationAssetsTableUpdateCompanionBuilder,
          (
            StoredPublicationAsset,
            BaseReferences<
              _$LocalDatabase,
              $StoredPublicationAssetsTable,
              StoredPublicationAsset
            >,
          ),
          StoredPublicationAsset,
          PrefetchHooks Function()
        > {
  $$StoredPublicationAssetsTableTableManager(
    _$LocalDatabase db,
    $StoredPublicationAssetsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$StoredPublicationAssetsTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$StoredPublicationAssetsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$StoredPublicationAssetsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> publicationId = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String> location = const Value.absent(),
                Value<String?> mediaType = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => StoredPublicationAssetsCompanion(
                id: id,
                publicationId: publicationId,
                kind: kind,
                location: location,
                mediaType: mediaType,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String publicationId,
                required String kind,
                required String location,
                Value<String?> mediaType = const Value.absent(),
                required DateTime createdAt,
                Value<int> rowid = const Value.absent(),
              }) => StoredPublicationAssetsCompanion.insert(
                id: id,
                publicationId: publicationId,
                kind: kind,
                location: location,
                mediaType: mediaType,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$StoredPublicationAssetsTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDatabase,
      $StoredPublicationAssetsTable,
      StoredPublicationAsset,
      $$StoredPublicationAssetsTableFilterComposer,
      $$StoredPublicationAssetsTableOrderingComposer,
      $$StoredPublicationAssetsTableAnnotationComposer,
      $$StoredPublicationAssetsTableCreateCompanionBuilder,
      $$StoredPublicationAssetsTableUpdateCompanionBuilder,
      (
        StoredPublicationAsset,
        BaseReferences<
          _$LocalDatabase,
          $StoredPublicationAssetsTable,
          StoredPublicationAsset
        >,
      ),
      StoredPublicationAsset,
      PrefetchHooks Function()
    >;
typedef $$StoredBookCollectionsTableCreateCompanionBuilder =
    StoredBookCollectionsCompanion Function({
      required String id,
      required String name,
      required String kind,
      Value<String?> description,
      Value<String?> coverUri,
      required DateTime createdAt,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$StoredBookCollectionsTableUpdateCompanionBuilder =
    StoredBookCollectionsCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<String> kind,
      Value<String?> description,
      Value<String?> coverUri,
      Value<DateTime> createdAt,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$StoredBookCollectionsTableFilterComposer
    extends Composer<_$LocalDatabase, $StoredBookCollectionsTable> {
  $$StoredBookCollectionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get coverUri => $composableBuilder(
    column: $table.coverUri,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$StoredBookCollectionsTableOrderingComposer
    extends Composer<_$LocalDatabase, $StoredBookCollectionsTable> {
  $$StoredBookCollectionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get coverUri => $composableBuilder(
    column: $table.coverUri,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$StoredBookCollectionsTableAnnotationComposer
    extends Composer<_$LocalDatabase, $StoredBookCollectionsTable> {
  $$StoredBookCollectionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => column,
  );

  GeneratedColumn<String> get coverUri =>
      $composableBuilder(column: $table.coverUri, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$StoredBookCollectionsTableTableManager
    extends
        RootTableManager<
          _$LocalDatabase,
          $StoredBookCollectionsTable,
          StoredBookCollection,
          $$StoredBookCollectionsTableFilterComposer,
          $$StoredBookCollectionsTableOrderingComposer,
          $$StoredBookCollectionsTableAnnotationComposer,
          $$StoredBookCollectionsTableCreateCompanionBuilder,
          $$StoredBookCollectionsTableUpdateCompanionBuilder,
          (
            StoredBookCollection,
            BaseReferences<
              _$LocalDatabase,
              $StoredBookCollectionsTable,
              StoredBookCollection
            >,
          ),
          StoredBookCollection,
          PrefetchHooks Function()
        > {
  $$StoredBookCollectionsTableTableManager(
    _$LocalDatabase db,
    $StoredBookCollectionsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$StoredBookCollectionsTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$StoredBookCollectionsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$StoredBookCollectionsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String?> description = const Value.absent(),
                Value<String?> coverUri = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => StoredBookCollectionsCompanion(
                id: id,
                name: name,
                kind: kind,
                description: description,
                coverUri: coverUri,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                required String kind,
                Value<String?> description = const Value.absent(),
                Value<String?> coverUri = const Value.absent(),
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => StoredBookCollectionsCompanion.insert(
                id: id,
                name: name,
                kind: kind,
                description: description,
                coverUri: coverUri,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$StoredBookCollectionsTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDatabase,
      $StoredBookCollectionsTable,
      StoredBookCollection,
      $$StoredBookCollectionsTableFilterComposer,
      $$StoredBookCollectionsTableOrderingComposer,
      $$StoredBookCollectionsTableAnnotationComposer,
      $$StoredBookCollectionsTableCreateCompanionBuilder,
      $$StoredBookCollectionsTableUpdateCompanionBuilder,
      (
        StoredBookCollection,
        BaseReferences<
          _$LocalDatabase,
          $StoredBookCollectionsTable,
          StoredBookCollection
        >,
      ),
      StoredBookCollection,
      PrefetchHooks Function()
    >;
typedef $$StoredCollectionPublicationsTableCreateCompanionBuilder =
    StoredCollectionPublicationsCompanion Function({
      required String collectionId,
      required String publicationId,
      required DateTime createdAt,
      Value<int> rowid,
    });
typedef $$StoredCollectionPublicationsTableUpdateCompanionBuilder =
    StoredCollectionPublicationsCompanion Function({
      Value<String> collectionId,
      Value<String> publicationId,
      Value<DateTime> createdAt,
      Value<int> rowid,
    });

class $$StoredCollectionPublicationsTableFilterComposer
    extends Composer<_$LocalDatabase, $StoredCollectionPublicationsTable> {
  $$StoredCollectionPublicationsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get collectionId => $composableBuilder(
    column: $table.collectionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get publicationId => $composableBuilder(
    column: $table.publicationId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$StoredCollectionPublicationsTableOrderingComposer
    extends Composer<_$LocalDatabase, $StoredCollectionPublicationsTable> {
  $$StoredCollectionPublicationsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get collectionId => $composableBuilder(
    column: $table.collectionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get publicationId => $composableBuilder(
    column: $table.publicationId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$StoredCollectionPublicationsTableAnnotationComposer
    extends Composer<_$LocalDatabase, $StoredCollectionPublicationsTable> {
  $$StoredCollectionPublicationsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get collectionId => $composableBuilder(
    column: $table.collectionId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get publicationId => $composableBuilder(
    column: $table.publicationId,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$StoredCollectionPublicationsTableTableManager
    extends
        RootTableManager<
          _$LocalDatabase,
          $StoredCollectionPublicationsTable,
          StoredCollectionPublication,
          $$StoredCollectionPublicationsTableFilterComposer,
          $$StoredCollectionPublicationsTableOrderingComposer,
          $$StoredCollectionPublicationsTableAnnotationComposer,
          $$StoredCollectionPublicationsTableCreateCompanionBuilder,
          $$StoredCollectionPublicationsTableUpdateCompanionBuilder,
          (
            StoredCollectionPublication,
            BaseReferences<
              _$LocalDatabase,
              $StoredCollectionPublicationsTable,
              StoredCollectionPublication
            >,
          ),
          StoredCollectionPublication,
          PrefetchHooks Function()
        > {
  $$StoredCollectionPublicationsTableTableManager(
    _$LocalDatabase db,
    $StoredCollectionPublicationsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$StoredCollectionPublicationsTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$StoredCollectionPublicationsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$StoredCollectionPublicationsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> collectionId = const Value.absent(),
                Value<String> publicationId = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => StoredCollectionPublicationsCompanion(
                collectionId: collectionId,
                publicationId: publicationId,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String collectionId,
                required String publicationId,
                required DateTime createdAt,
                Value<int> rowid = const Value.absent(),
              }) => StoredCollectionPublicationsCompanion.insert(
                collectionId: collectionId,
                publicationId: publicationId,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$StoredCollectionPublicationsTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDatabase,
      $StoredCollectionPublicationsTable,
      StoredCollectionPublication,
      $$StoredCollectionPublicationsTableFilterComposer,
      $$StoredCollectionPublicationsTableOrderingComposer,
      $$StoredCollectionPublicationsTableAnnotationComposer,
      $$StoredCollectionPublicationsTableCreateCompanionBuilder,
      $$StoredCollectionPublicationsTableUpdateCompanionBuilder,
      (
        StoredCollectionPublication,
        BaseReferences<
          _$LocalDatabase,
          $StoredCollectionPublicationsTable,
          StoredCollectionPublication
        >,
      ),
      StoredCollectionPublication,
      PrefetchHooks Function()
    >;
typedef $$StoredBackupRestoresTableCreateCompanionBuilder =
    StoredBackupRestoresCompanion Function({
      required String id,
      required String pendingJson,
      required DateTime createdAt,
      Value<int> rowid,
    });
typedef $$StoredBackupRestoresTableUpdateCompanionBuilder =
    StoredBackupRestoresCompanion Function({
      Value<String> id,
      Value<String> pendingJson,
      Value<DateTime> createdAt,
      Value<int> rowid,
    });

class $$StoredBackupRestoresTableFilterComposer
    extends Composer<_$LocalDatabase, $StoredBackupRestoresTable> {
  $$StoredBackupRestoresTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get pendingJson => $composableBuilder(
    column: $table.pendingJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$StoredBackupRestoresTableOrderingComposer
    extends Composer<_$LocalDatabase, $StoredBackupRestoresTable> {
  $$StoredBackupRestoresTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get pendingJson => $composableBuilder(
    column: $table.pendingJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$StoredBackupRestoresTableAnnotationComposer
    extends Composer<_$LocalDatabase, $StoredBackupRestoresTable> {
  $$StoredBackupRestoresTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get pendingJson => $composableBuilder(
    column: $table.pendingJson,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$StoredBackupRestoresTableTableManager
    extends
        RootTableManager<
          _$LocalDatabase,
          $StoredBackupRestoresTable,
          StoredBackupRestore,
          $$StoredBackupRestoresTableFilterComposer,
          $$StoredBackupRestoresTableOrderingComposer,
          $$StoredBackupRestoresTableAnnotationComposer,
          $$StoredBackupRestoresTableCreateCompanionBuilder,
          $$StoredBackupRestoresTableUpdateCompanionBuilder,
          (
            StoredBackupRestore,
            BaseReferences<
              _$LocalDatabase,
              $StoredBackupRestoresTable,
              StoredBackupRestore
            >,
          ),
          StoredBackupRestore,
          PrefetchHooks Function()
        > {
  $$StoredBackupRestoresTableTableManager(
    _$LocalDatabase db,
    $StoredBackupRestoresTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$StoredBackupRestoresTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$StoredBackupRestoresTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$StoredBackupRestoresTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> pendingJson = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => StoredBackupRestoresCompanion(
                id: id,
                pendingJson: pendingJson,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String pendingJson,
                required DateTime createdAt,
                Value<int> rowid = const Value.absent(),
              }) => StoredBackupRestoresCompanion.insert(
                id: id,
                pendingJson: pendingJson,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$StoredBackupRestoresTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDatabase,
      $StoredBackupRestoresTable,
      StoredBackupRestore,
      $$StoredBackupRestoresTableFilterComposer,
      $$StoredBackupRestoresTableOrderingComposer,
      $$StoredBackupRestoresTableAnnotationComposer,
      $$StoredBackupRestoresTableCreateCompanionBuilder,
      $$StoredBackupRestoresTableUpdateCompanionBuilder,
      (
        StoredBackupRestore,
        BaseReferences<
          _$LocalDatabase,
          $StoredBackupRestoresTable,
          StoredBackupRestore
        >,
      ),
      StoredBackupRestore,
      PrefetchHooks Function()
    >;
typedef $$StoredReadingSessionsTableCreateCompanionBuilder =
    StoredReadingSessionsCompanion Function({
      required String id,
      required String publicationId,
      required int generation,
      required DateTime startedAt,
      required DateTime updatedAt,
      required int durationMs,
      required int pagesRead,
      Value<int?> pageIndex,
      Value<int?> pageCount,
      Value<int> rowid,
    });
typedef $$StoredReadingSessionsTableUpdateCompanionBuilder =
    StoredReadingSessionsCompanion Function({
      Value<String> id,
      Value<String> publicationId,
      Value<int> generation,
      Value<DateTime> startedAt,
      Value<DateTime> updatedAt,
      Value<int> durationMs,
      Value<int> pagesRead,
      Value<int?> pageIndex,
      Value<int?> pageCount,
      Value<int> rowid,
    });

class $$StoredReadingSessionsTableFilterComposer
    extends Composer<_$LocalDatabase, $StoredReadingSessionsTable> {
  $$StoredReadingSessionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get publicationId => $composableBuilder(
    column: $table.publicationId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get generation => $composableBuilder(
    column: $table.generation,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get pagesRead => $composableBuilder(
    column: $table.pagesRead,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get pageIndex => $composableBuilder(
    column: $table.pageIndex,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get pageCount => $composableBuilder(
    column: $table.pageCount,
    builder: (column) => ColumnFilters(column),
  );
}

class $$StoredReadingSessionsTableOrderingComposer
    extends Composer<_$LocalDatabase, $StoredReadingSessionsTable> {
  $$StoredReadingSessionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get publicationId => $composableBuilder(
    column: $table.publicationId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get generation => $composableBuilder(
    column: $table.generation,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get pagesRead => $composableBuilder(
    column: $table.pagesRead,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get pageIndex => $composableBuilder(
    column: $table.pageIndex,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get pageCount => $composableBuilder(
    column: $table.pageCount,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$StoredReadingSessionsTableAnnotationComposer
    extends Composer<_$LocalDatabase, $StoredReadingSessionsTable> {
  $$StoredReadingSessionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get publicationId => $composableBuilder(
    column: $table.publicationId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get generation => $composableBuilder(
    column: $table.generation,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get startedAt =>
      $composableBuilder(column: $table.startedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get pagesRead =>
      $composableBuilder(column: $table.pagesRead, builder: (column) => column);

  GeneratedColumn<int> get pageIndex =>
      $composableBuilder(column: $table.pageIndex, builder: (column) => column);

  GeneratedColumn<int> get pageCount =>
      $composableBuilder(column: $table.pageCount, builder: (column) => column);
}

class $$StoredReadingSessionsTableTableManager
    extends
        RootTableManager<
          _$LocalDatabase,
          $StoredReadingSessionsTable,
          StoredReadingSession,
          $$StoredReadingSessionsTableFilterComposer,
          $$StoredReadingSessionsTableOrderingComposer,
          $$StoredReadingSessionsTableAnnotationComposer,
          $$StoredReadingSessionsTableCreateCompanionBuilder,
          $$StoredReadingSessionsTableUpdateCompanionBuilder,
          (
            StoredReadingSession,
            BaseReferences<
              _$LocalDatabase,
              $StoredReadingSessionsTable,
              StoredReadingSession
            >,
          ),
          StoredReadingSession,
          PrefetchHooks Function()
        > {
  $$StoredReadingSessionsTableTableManager(
    _$LocalDatabase db,
    $StoredReadingSessionsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$StoredReadingSessionsTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$StoredReadingSessionsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$StoredReadingSessionsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> publicationId = const Value.absent(),
                Value<int> generation = const Value.absent(),
                Value<DateTime> startedAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> durationMs = const Value.absent(),
                Value<int> pagesRead = const Value.absent(),
                Value<int?> pageIndex = const Value.absent(),
                Value<int?> pageCount = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => StoredReadingSessionsCompanion(
                id: id,
                publicationId: publicationId,
                generation: generation,
                startedAt: startedAt,
                updatedAt: updatedAt,
                durationMs: durationMs,
                pagesRead: pagesRead,
                pageIndex: pageIndex,
                pageCount: pageCount,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String publicationId,
                required int generation,
                required DateTime startedAt,
                required DateTime updatedAt,
                required int durationMs,
                required int pagesRead,
                Value<int?> pageIndex = const Value.absent(),
                Value<int?> pageCount = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => StoredReadingSessionsCompanion.insert(
                id: id,
                publicationId: publicationId,
                generation: generation,
                startedAt: startedAt,
                updatedAt: updatedAt,
                durationMs: durationMs,
                pagesRead: pagesRead,
                pageIndex: pageIndex,
                pageCount: pageCount,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$StoredReadingSessionsTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDatabase,
      $StoredReadingSessionsTable,
      StoredReadingSession,
      $$StoredReadingSessionsTableFilterComposer,
      $$StoredReadingSessionsTableOrderingComposer,
      $$StoredReadingSessionsTableAnnotationComposer,
      $$StoredReadingSessionsTableCreateCompanionBuilder,
      $$StoredReadingSessionsTableUpdateCompanionBuilder,
      (
        StoredReadingSession,
        BaseReferences<
          _$LocalDatabase,
          $StoredReadingSessionsTable,
          StoredReadingSession
        >,
      ),
      StoredReadingSession,
      PrefetchHooks Function()
    >;
typedef $$StoredReadingStatisticsStatesTableCreateCompanionBuilder =
    StoredReadingStatisticsStatesCompanion Function({
      Value<int> id,
      required int generation,
    });
typedef $$StoredReadingStatisticsStatesTableUpdateCompanionBuilder =
    StoredReadingStatisticsStatesCompanion Function({
      Value<int> id,
      Value<int> generation,
    });

class $$StoredReadingStatisticsStatesTableFilterComposer
    extends Composer<_$LocalDatabase, $StoredReadingStatisticsStatesTable> {
  $$StoredReadingStatisticsStatesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get generation => $composableBuilder(
    column: $table.generation,
    builder: (column) => ColumnFilters(column),
  );
}

class $$StoredReadingStatisticsStatesTableOrderingComposer
    extends Composer<_$LocalDatabase, $StoredReadingStatisticsStatesTable> {
  $$StoredReadingStatisticsStatesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get generation => $composableBuilder(
    column: $table.generation,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$StoredReadingStatisticsStatesTableAnnotationComposer
    extends Composer<_$LocalDatabase, $StoredReadingStatisticsStatesTable> {
  $$StoredReadingStatisticsStatesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get generation => $composableBuilder(
    column: $table.generation,
    builder: (column) => column,
  );
}

class $$StoredReadingStatisticsStatesTableTableManager
    extends
        RootTableManager<
          _$LocalDatabase,
          $StoredReadingStatisticsStatesTable,
          StoredReadingStatisticsState,
          $$StoredReadingStatisticsStatesTableFilterComposer,
          $$StoredReadingStatisticsStatesTableOrderingComposer,
          $$StoredReadingStatisticsStatesTableAnnotationComposer,
          $$StoredReadingStatisticsStatesTableCreateCompanionBuilder,
          $$StoredReadingStatisticsStatesTableUpdateCompanionBuilder,
          (
            StoredReadingStatisticsState,
            BaseReferences<
              _$LocalDatabase,
              $StoredReadingStatisticsStatesTable,
              StoredReadingStatisticsState
            >,
          ),
          StoredReadingStatisticsState,
          PrefetchHooks Function()
        > {
  $$StoredReadingStatisticsStatesTableTableManager(
    _$LocalDatabase db,
    $StoredReadingStatisticsStatesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$StoredReadingStatisticsStatesTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$StoredReadingStatisticsStatesTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$StoredReadingStatisticsStatesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> generation = const Value.absent(),
              }) => StoredReadingStatisticsStatesCompanion(
                id: id,
                generation: generation,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int generation,
              }) => StoredReadingStatisticsStatesCompanion.insert(
                id: id,
                generation: generation,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$StoredReadingStatisticsStatesTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDatabase,
      $StoredReadingStatisticsStatesTable,
      StoredReadingStatisticsState,
      $$StoredReadingStatisticsStatesTableFilterComposer,
      $$StoredReadingStatisticsStatesTableOrderingComposer,
      $$StoredReadingStatisticsStatesTableAnnotationComposer,
      $$StoredReadingStatisticsStatesTableCreateCompanionBuilder,
      $$StoredReadingStatisticsStatesTableUpdateCompanionBuilder,
      (
        StoredReadingStatisticsState,
        BaseReferences<
          _$LocalDatabase,
          $StoredReadingStatisticsStatesTable,
          StoredReadingStatisticsState
        >,
      ),
      StoredReadingStatisticsState,
      PrefetchHooks Function()
    >;
typedef $$StoredAudioTracksTableCreateCompanionBuilder =
    StoredAudioTracksCompanion Function({
      required String id,
      Value<String?> assetId,
      required String publicationId,
      required String title,
      Value<String?> sourceLocation,
      required String revision,
      required int sortIndex,
      required int durationMs,
      Value<int> positionMs,
      Value<double> rate,
      required DateTime createdAt,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$StoredAudioTracksTableUpdateCompanionBuilder =
    StoredAudioTracksCompanion Function({
      Value<String> id,
      Value<String?> assetId,
      Value<String> publicationId,
      Value<String> title,
      Value<String?> sourceLocation,
      Value<String> revision,
      Value<int> sortIndex,
      Value<int> durationMs,
      Value<int> positionMs,
      Value<double> rate,
      Value<DateTime> createdAt,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$StoredAudioTracksTableFilterComposer
    extends Composer<_$LocalDatabase, $StoredAudioTracksTable> {
  $$StoredAudioTracksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get assetId => $composableBuilder(
    column: $table.assetId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get publicationId => $composableBuilder(
    column: $table.publicationId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceLocation => $composableBuilder(
    column: $table.sourceLocation,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get revision => $composableBuilder(
    column: $table.revision,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sortIndex => $composableBuilder(
    column: $table.sortIndex,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get positionMs => $composableBuilder(
    column: $table.positionMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get rate => $composableBuilder(
    column: $table.rate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$StoredAudioTracksTableOrderingComposer
    extends Composer<_$LocalDatabase, $StoredAudioTracksTable> {
  $$StoredAudioTracksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get assetId => $composableBuilder(
    column: $table.assetId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get publicationId => $composableBuilder(
    column: $table.publicationId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceLocation => $composableBuilder(
    column: $table.sourceLocation,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get revision => $composableBuilder(
    column: $table.revision,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sortIndex => $composableBuilder(
    column: $table.sortIndex,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get positionMs => $composableBuilder(
    column: $table.positionMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get rate => $composableBuilder(
    column: $table.rate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$StoredAudioTracksTableAnnotationComposer
    extends Composer<_$LocalDatabase, $StoredAudioTracksTable> {
  $$StoredAudioTracksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get assetId =>
      $composableBuilder(column: $table.assetId, builder: (column) => column);

  GeneratedColumn<String> get publicationId => $composableBuilder(
    column: $table.publicationId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get sourceLocation => $composableBuilder(
    column: $table.sourceLocation,
    builder: (column) => column,
  );

  GeneratedColumn<String> get revision =>
      $composableBuilder(column: $table.revision, builder: (column) => column);

  GeneratedColumn<int> get sortIndex =>
      $composableBuilder(column: $table.sortIndex, builder: (column) => column);

  GeneratedColumn<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get positionMs => $composableBuilder(
    column: $table.positionMs,
    builder: (column) => column,
  );

  GeneratedColumn<double> get rate =>
      $composableBuilder(column: $table.rate, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$StoredAudioTracksTableTableManager
    extends
        RootTableManager<
          _$LocalDatabase,
          $StoredAudioTracksTable,
          StoredAudioTrack,
          $$StoredAudioTracksTableFilterComposer,
          $$StoredAudioTracksTableOrderingComposer,
          $$StoredAudioTracksTableAnnotationComposer,
          $$StoredAudioTracksTableCreateCompanionBuilder,
          $$StoredAudioTracksTableUpdateCompanionBuilder,
          (
            StoredAudioTrack,
            BaseReferences<
              _$LocalDatabase,
              $StoredAudioTracksTable,
              StoredAudioTrack
            >,
          ),
          StoredAudioTrack,
          PrefetchHooks Function()
        > {
  $$StoredAudioTracksTableTableManager(
    _$LocalDatabase db,
    $StoredAudioTracksTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$StoredAudioTracksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$StoredAudioTracksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$StoredAudioTracksTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String?> assetId = const Value.absent(),
                Value<String> publicationId = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String?> sourceLocation = const Value.absent(),
                Value<String> revision = const Value.absent(),
                Value<int> sortIndex = const Value.absent(),
                Value<int> durationMs = const Value.absent(),
                Value<int> positionMs = const Value.absent(),
                Value<double> rate = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => StoredAudioTracksCompanion(
                id: id,
                assetId: assetId,
                publicationId: publicationId,
                title: title,
                sourceLocation: sourceLocation,
                revision: revision,
                sortIndex: sortIndex,
                durationMs: durationMs,
                positionMs: positionMs,
                rate: rate,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<String?> assetId = const Value.absent(),
                required String publicationId,
                required String title,
                Value<String?> sourceLocation = const Value.absent(),
                required String revision,
                required int sortIndex,
                required int durationMs,
                Value<int> positionMs = const Value.absent(),
                Value<double> rate = const Value.absent(),
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => StoredAudioTracksCompanion.insert(
                id: id,
                assetId: assetId,
                publicationId: publicationId,
                title: title,
                sourceLocation: sourceLocation,
                revision: revision,
                sortIndex: sortIndex,
                durationMs: durationMs,
                positionMs: positionMs,
                rate: rate,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$StoredAudioTracksTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDatabase,
      $StoredAudioTracksTable,
      StoredAudioTrack,
      $$StoredAudioTracksTableFilterComposer,
      $$StoredAudioTracksTableOrderingComposer,
      $$StoredAudioTracksTableAnnotationComposer,
      $$StoredAudioTracksTableCreateCompanionBuilder,
      $$StoredAudioTracksTableUpdateCompanionBuilder,
      (
        StoredAudioTrack,
        BaseReferences<
          _$LocalDatabase,
          $StoredAudioTracksTable,
          StoredAudioTrack
        >,
      ),
      StoredAudioTrack,
      PrefetchHooks Function()
    >;
typedef $$StoredPublicationVersionsTableCreateCompanionBuilder =
    StoredPublicationVersionsCompanion Function({
      required String id,
      required String publicationId,
      required String format,
      required String sourceSha256,
      Value<String?> location,
      required String fileName,
      required int byteLength,
      Value<int> sequence,
      Value<String?> sourceLocation,
      Value<String> structureJson,
      Value<bool> retained,
      required DateTime createdAt,
      Value<int> rowid,
    });
typedef $$StoredPublicationVersionsTableUpdateCompanionBuilder =
    StoredPublicationVersionsCompanion Function({
      Value<String> id,
      Value<String> publicationId,
      Value<String> format,
      Value<String> sourceSha256,
      Value<String?> location,
      Value<String> fileName,
      Value<int> byteLength,
      Value<int> sequence,
      Value<String?> sourceLocation,
      Value<String> structureJson,
      Value<bool> retained,
      Value<DateTime> createdAt,
      Value<int> rowid,
    });

final class $$StoredPublicationVersionsTableReferences
    extends
        BaseReferences<
          _$LocalDatabase,
          $StoredPublicationVersionsTable,
          StoredPublicationVersion
        > {
  $$StoredPublicationVersionsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $StoredPublicationsTable _publicationIdTable(_$LocalDatabase db) =>
      db.storedPublications.createAlias(
        $_aliasNameGenerator(
          db.storedPublicationVersions.publicationId,
          db.storedPublications.id,
        ),
      );

  $$StoredPublicationsTableProcessedTableManager get publicationId {
    final $_column = $_itemColumn<String>('publication_id')!;

    final manager = $$StoredPublicationsTableTableManager(
      $_db,
      $_db.storedPublications,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_publicationIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<
    $StoredPublicationVersionHeadsTable,
    List<StoredPublicationVersionHead>
  >
  _storedPublicationVersionHeadsRefsTable(_$LocalDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.storedPublicationVersionHeads,
        aliasName: $_aliasNameGenerator(
          db.storedPublicationVersions.id,
          db.storedPublicationVersionHeads.versionId,
        ),
      );

  $$StoredPublicationVersionHeadsTableProcessedTableManager
  get storedPublicationVersionHeadsRefs {
    final manager = $$StoredPublicationVersionHeadsTableTableManager(
      $_db,
      $_db.storedPublicationVersionHeads,
    ).filter((f) => f.versionId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _storedPublicationVersionHeadsRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<
    $StoredVersionProgressesTable,
    List<StoredVersionProgressesData>
  >
  _storedVersionProgressesRefsTable(_$LocalDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.storedVersionProgresses,
        aliasName: $_aliasNameGenerator(
          db.storedPublicationVersions.id,
          db.storedVersionProgresses.versionId,
        ),
      );

  $$StoredVersionProgressesTableProcessedTableManager
  get storedVersionProgressesRefs {
    final manager = $$StoredVersionProgressesTableTableManager(
      $_db,
      $_db.storedVersionProgresses,
    ).filter((f) => f.versionId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _storedVersionProgressesRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<
    $StoredAnnotationVersionBindingsTable,
    List<StoredAnnotationVersionBinding>
  >
  _storedAnnotationVersionBindingsRefsTable(_$LocalDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.storedAnnotationVersionBindings,
        aliasName: $_aliasNameGenerator(
          db.storedPublicationVersions.id,
          db.storedAnnotationVersionBindings.versionId,
        ),
      );

  $$StoredAnnotationVersionBindingsTableProcessedTableManager
  get storedAnnotationVersionBindingsRefs {
    final manager = $$StoredAnnotationVersionBindingsTableTableManager(
      $_db,
      $_db.storedAnnotationVersionBindings,
    ).filter((f) => f.versionId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _storedAnnotationVersionBindingsRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$StoredPublicationVersionsTableFilterComposer
    extends Composer<_$LocalDatabase, $StoredPublicationVersionsTable> {
  $$StoredPublicationVersionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get format => $composableBuilder(
    column: $table.format,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceSha256 => $composableBuilder(
    column: $table.sourceSha256,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get location => $composableBuilder(
    column: $table.location,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get fileName => $composableBuilder(
    column: $table.fileName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get byteLength => $composableBuilder(
    column: $table.byteLength,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sequence => $composableBuilder(
    column: $table.sequence,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceLocation => $composableBuilder(
    column: $table.sourceLocation,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get structureJson => $composableBuilder(
    column: $table.structureJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get retained => $composableBuilder(
    column: $table.retained,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  $$StoredPublicationsTableFilterComposer get publicationId {
    final $$StoredPublicationsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.publicationId,
      referencedTable: $db.storedPublications,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$StoredPublicationsTableFilterComposer(
            $db: $db,
            $table: $db.storedPublications,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> storedPublicationVersionHeadsRefs(
    Expression<bool> Function(
      $$StoredPublicationVersionHeadsTableFilterComposer f,
    )
    f,
  ) {
    final $$StoredPublicationVersionHeadsTableFilterComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.storedPublicationVersionHeads,
          getReferencedColumn: (t) => t.versionId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$StoredPublicationVersionHeadsTableFilterComposer(
                $db: $db,
                $table: $db.storedPublicationVersionHeads,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }

  Expression<bool> storedVersionProgressesRefs(
    Expression<bool> Function($$StoredVersionProgressesTableFilterComposer f) f,
  ) {
    final $$StoredVersionProgressesTableFilterComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.storedVersionProgresses,
          getReferencedColumn: (t) => t.versionId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$StoredVersionProgressesTableFilterComposer(
                $db: $db,
                $table: $db.storedVersionProgresses,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }

  Expression<bool> storedAnnotationVersionBindingsRefs(
    Expression<bool> Function(
      $$StoredAnnotationVersionBindingsTableFilterComposer f,
    )
    f,
  ) {
    final $$StoredAnnotationVersionBindingsTableFilterComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.storedAnnotationVersionBindings,
          getReferencedColumn: (t) => t.versionId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$StoredAnnotationVersionBindingsTableFilterComposer(
                $db: $db,
                $table: $db.storedAnnotationVersionBindings,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }
}

class $$StoredPublicationVersionsTableOrderingComposer
    extends Composer<_$LocalDatabase, $StoredPublicationVersionsTable> {
  $$StoredPublicationVersionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get format => $composableBuilder(
    column: $table.format,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceSha256 => $composableBuilder(
    column: $table.sourceSha256,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get location => $composableBuilder(
    column: $table.location,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fileName => $composableBuilder(
    column: $table.fileName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get byteLength => $composableBuilder(
    column: $table.byteLength,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sequence => $composableBuilder(
    column: $table.sequence,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceLocation => $composableBuilder(
    column: $table.sourceLocation,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get structureJson => $composableBuilder(
    column: $table.structureJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get retained => $composableBuilder(
    column: $table.retained,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$StoredPublicationsTableOrderingComposer get publicationId {
    final $$StoredPublicationsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.publicationId,
      referencedTable: $db.storedPublications,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$StoredPublicationsTableOrderingComposer(
            $db: $db,
            $table: $db.storedPublications,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$StoredPublicationVersionsTableAnnotationComposer
    extends Composer<_$LocalDatabase, $StoredPublicationVersionsTable> {
  $$StoredPublicationVersionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get format =>
      $composableBuilder(column: $table.format, builder: (column) => column);

  GeneratedColumn<String> get sourceSha256 => $composableBuilder(
    column: $table.sourceSha256,
    builder: (column) => column,
  );

  GeneratedColumn<String> get location =>
      $composableBuilder(column: $table.location, builder: (column) => column);

  GeneratedColumn<String> get fileName =>
      $composableBuilder(column: $table.fileName, builder: (column) => column);

  GeneratedColumn<int> get byteLength => $composableBuilder(
    column: $table.byteLength,
    builder: (column) => column,
  );

  GeneratedColumn<int> get sequence =>
      $composableBuilder(column: $table.sequence, builder: (column) => column);

  GeneratedColumn<String> get sourceLocation => $composableBuilder(
    column: $table.sourceLocation,
    builder: (column) => column,
  );

  GeneratedColumn<String> get structureJson => $composableBuilder(
    column: $table.structureJson,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get retained =>
      $composableBuilder(column: $table.retained, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  $$StoredPublicationsTableAnnotationComposer get publicationId {
    final $$StoredPublicationsTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.publicationId,
          referencedTable: $db.storedPublications,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$StoredPublicationsTableAnnotationComposer(
                $db: $db,
                $table: $db.storedPublications,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }

  Expression<T> storedPublicationVersionHeadsRefs<T extends Object>(
    Expression<T> Function(
      $$StoredPublicationVersionHeadsTableAnnotationComposer a,
    )
    f,
  ) {
    final $$StoredPublicationVersionHeadsTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.storedPublicationVersionHeads,
          getReferencedColumn: (t) => t.versionId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$StoredPublicationVersionHeadsTableAnnotationComposer(
                $db: $db,
                $table: $db.storedPublicationVersionHeads,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }

  Expression<T> storedVersionProgressesRefs<T extends Object>(
    Expression<T> Function($$StoredVersionProgressesTableAnnotationComposer a)
    f,
  ) {
    final $$StoredVersionProgressesTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.storedVersionProgresses,
          getReferencedColumn: (t) => t.versionId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$StoredVersionProgressesTableAnnotationComposer(
                $db: $db,
                $table: $db.storedVersionProgresses,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }

  Expression<T> storedAnnotationVersionBindingsRefs<T extends Object>(
    Expression<T> Function(
      $$StoredAnnotationVersionBindingsTableAnnotationComposer a,
    )
    f,
  ) {
    final $$StoredAnnotationVersionBindingsTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.storedAnnotationVersionBindings,
          getReferencedColumn: (t) => t.versionId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$StoredAnnotationVersionBindingsTableAnnotationComposer(
                $db: $db,
                $table: $db.storedAnnotationVersionBindings,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }
}

class $$StoredPublicationVersionsTableTableManager
    extends
        RootTableManager<
          _$LocalDatabase,
          $StoredPublicationVersionsTable,
          StoredPublicationVersion,
          $$StoredPublicationVersionsTableFilterComposer,
          $$StoredPublicationVersionsTableOrderingComposer,
          $$StoredPublicationVersionsTableAnnotationComposer,
          $$StoredPublicationVersionsTableCreateCompanionBuilder,
          $$StoredPublicationVersionsTableUpdateCompanionBuilder,
          (
            StoredPublicationVersion,
            $$StoredPublicationVersionsTableReferences,
          ),
          StoredPublicationVersion,
          PrefetchHooks Function({
            bool publicationId,
            bool storedPublicationVersionHeadsRefs,
            bool storedVersionProgressesRefs,
            bool storedAnnotationVersionBindingsRefs,
          })
        > {
  $$StoredPublicationVersionsTableTableManager(
    _$LocalDatabase db,
    $StoredPublicationVersionsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$StoredPublicationVersionsTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$StoredPublicationVersionsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$StoredPublicationVersionsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> publicationId = const Value.absent(),
                Value<String> format = const Value.absent(),
                Value<String> sourceSha256 = const Value.absent(),
                Value<String?> location = const Value.absent(),
                Value<String> fileName = const Value.absent(),
                Value<int> byteLength = const Value.absent(),
                Value<int> sequence = const Value.absent(),
                Value<String?> sourceLocation = const Value.absent(),
                Value<String> structureJson = const Value.absent(),
                Value<bool> retained = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => StoredPublicationVersionsCompanion(
                id: id,
                publicationId: publicationId,
                format: format,
                sourceSha256: sourceSha256,
                location: location,
                fileName: fileName,
                byteLength: byteLength,
                sequence: sequence,
                sourceLocation: sourceLocation,
                structureJson: structureJson,
                retained: retained,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String publicationId,
                required String format,
                required String sourceSha256,
                Value<String?> location = const Value.absent(),
                required String fileName,
                required int byteLength,
                Value<int> sequence = const Value.absent(),
                Value<String?> sourceLocation = const Value.absent(),
                Value<String> structureJson = const Value.absent(),
                Value<bool> retained = const Value.absent(),
                required DateTime createdAt,
                Value<int> rowid = const Value.absent(),
              }) => StoredPublicationVersionsCompanion.insert(
                id: id,
                publicationId: publicationId,
                format: format,
                sourceSha256: sourceSha256,
                location: location,
                fileName: fileName,
                byteLength: byteLength,
                sequence: sequence,
                sourceLocation: sourceLocation,
                structureJson: structureJson,
                retained: retained,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$StoredPublicationVersionsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                publicationId = false,
                storedPublicationVersionHeadsRefs = false,
                storedVersionProgressesRefs = false,
                storedAnnotationVersionBindingsRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (storedPublicationVersionHeadsRefs)
                      db.storedPublicationVersionHeads,
                    if (storedVersionProgressesRefs) db.storedVersionProgresses,
                    if (storedAnnotationVersionBindingsRefs)
                      db.storedAnnotationVersionBindings,
                  ],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (publicationId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.publicationId,
                                    referencedTable:
                                        $$StoredPublicationVersionsTableReferences
                                            ._publicationIdTable(db),
                                    referencedColumn:
                                        $$StoredPublicationVersionsTableReferences
                                            ._publicationIdTable(db)
                                            .id,
                                  )
                                  as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (storedPublicationVersionHeadsRefs)
                        await $_getPrefetchedData<
                          StoredPublicationVersion,
                          $StoredPublicationVersionsTable,
                          StoredPublicationVersionHead
                        >(
                          currentTable: table,
                          referencedTable:
                              $$StoredPublicationVersionsTableReferences
                                  ._storedPublicationVersionHeadsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$StoredPublicationVersionsTableReferences(
                                db,
                                table,
                                p0,
                              ).storedPublicationVersionHeadsRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.versionId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (storedVersionProgressesRefs)
                        await $_getPrefetchedData<
                          StoredPublicationVersion,
                          $StoredPublicationVersionsTable,
                          StoredVersionProgressesData
                        >(
                          currentTable: table,
                          referencedTable:
                              $$StoredPublicationVersionsTableReferences
                                  ._storedVersionProgressesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$StoredPublicationVersionsTableReferences(
                                db,
                                table,
                                p0,
                              ).storedVersionProgressesRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.versionId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (storedAnnotationVersionBindingsRefs)
                        await $_getPrefetchedData<
                          StoredPublicationVersion,
                          $StoredPublicationVersionsTable,
                          StoredAnnotationVersionBinding
                        >(
                          currentTable: table,
                          referencedTable:
                              $$StoredPublicationVersionsTableReferences
                                  ._storedAnnotationVersionBindingsRefsTable(
                                    db,
                                  ),
                          managerFromTypedResult: (p0) =>
                              $$StoredPublicationVersionsTableReferences(
                                db,
                                table,
                                p0,
                              ).storedAnnotationVersionBindingsRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.versionId == item.id,
                              ),
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$StoredPublicationVersionsTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDatabase,
      $StoredPublicationVersionsTable,
      StoredPublicationVersion,
      $$StoredPublicationVersionsTableFilterComposer,
      $$StoredPublicationVersionsTableOrderingComposer,
      $$StoredPublicationVersionsTableAnnotationComposer,
      $$StoredPublicationVersionsTableCreateCompanionBuilder,
      $$StoredPublicationVersionsTableUpdateCompanionBuilder,
      (StoredPublicationVersion, $$StoredPublicationVersionsTableReferences),
      StoredPublicationVersion,
      PrefetchHooks Function({
        bool publicationId,
        bool storedPublicationVersionHeadsRefs,
        bool storedVersionProgressesRefs,
        bool storedAnnotationVersionBindingsRefs,
      })
    >;
typedef $$StoredPublicationVersionHeadsTableCreateCompanionBuilder =
    StoredPublicationVersionHeadsCompanion Function({
      required String publicationId,
      required String versionId,
      required int generation,
      Value<int> rowid,
    });
typedef $$StoredPublicationVersionHeadsTableUpdateCompanionBuilder =
    StoredPublicationVersionHeadsCompanion Function({
      Value<String> publicationId,
      Value<String> versionId,
      Value<int> generation,
      Value<int> rowid,
    });

final class $$StoredPublicationVersionHeadsTableReferences
    extends
        BaseReferences<
          _$LocalDatabase,
          $StoredPublicationVersionHeadsTable,
          StoredPublicationVersionHead
        > {
  $$StoredPublicationVersionHeadsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $StoredPublicationsTable _publicationIdTable(_$LocalDatabase db) =>
      db.storedPublications.createAlias(
        $_aliasNameGenerator(
          db.storedPublicationVersionHeads.publicationId,
          db.storedPublications.id,
        ),
      );

  $$StoredPublicationsTableProcessedTableManager get publicationId {
    final $_column = $_itemColumn<String>('publication_id')!;

    final manager = $$StoredPublicationsTableTableManager(
      $_db,
      $_db.storedPublications,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_publicationIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $StoredPublicationVersionsTable _versionIdTable(_$LocalDatabase db) =>
      db.storedPublicationVersions.createAlias(
        $_aliasNameGenerator(
          db.storedPublicationVersionHeads.versionId,
          db.storedPublicationVersions.id,
        ),
      );

  $$StoredPublicationVersionsTableProcessedTableManager get versionId {
    final $_column = $_itemColumn<String>('version_id')!;

    final manager = $$StoredPublicationVersionsTableTableManager(
      $_db,
      $_db.storedPublicationVersions,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_versionIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$StoredPublicationVersionHeadsTableFilterComposer
    extends Composer<_$LocalDatabase, $StoredPublicationVersionHeadsTable> {
  $$StoredPublicationVersionHeadsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get generation => $composableBuilder(
    column: $table.generation,
    builder: (column) => ColumnFilters(column),
  );

  $$StoredPublicationsTableFilterComposer get publicationId {
    final $$StoredPublicationsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.publicationId,
      referencedTable: $db.storedPublications,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$StoredPublicationsTableFilterComposer(
            $db: $db,
            $table: $db.storedPublications,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$StoredPublicationVersionsTableFilterComposer get versionId {
    final $$StoredPublicationVersionsTableFilterComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.versionId,
          referencedTable: $db.storedPublicationVersions,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$StoredPublicationVersionsTableFilterComposer(
                $db: $db,
                $table: $db.storedPublicationVersions,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }
}

class $$StoredPublicationVersionHeadsTableOrderingComposer
    extends Composer<_$LocalDatabase, $StoredPublicationVersionHeadsTable> {
  $$StoredPublicationVersionHeadsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get generation => $composableBuilder(
    column: $table.generation,
    builder: (column) => ColumnOrderings(column),
  );

  $$StoredPublicationsTableOrderingComposer get publicationId {
    final $$StoredPublicationsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.publicationId,
      referencedTable: $db.storedPublications,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$StoredPublicationsTableOrderingComposer(
            $db: $db,
            $table: $db.storedPublications,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$StoredPublicationVersionsTableOrderingComposer get versionId {
    final $$StoredPublicationVersionsTableOrderingComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.versionId,
          referencedTable: $db.storedPublicationVersions,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$StoredPublicationVersionsTableOrderingComposer(
                $db: $db,
                $table: $db.storedPublicationVersions,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }
}

class $$StoredPublicationVersionHeadsTableAnnotationComposer
    extends Composer<_$LocalDatabase, $StoredPublicationVersionHeadsTable> {
  $$StoredPublicationVersionHeadsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get generation => $composableBuilder(
    column: $table.generation,
    builder: (column) => column,
  );

  $$StoredPublicationsTableAnnotationComposer get publicationId {
    final $$StoredPublicationsTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.publicationId,
          referencedTable: $db.storedPublications,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$StoredPublicationsTableAnnotationComposer(
                $db: $db,
                $table: $db.storedPublications,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }

  $$StoredPublicationVersionsTableAnnotationComposer get versionId {
    final $$StoredPublicationVersionsTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.versionId,
          referencedTable: $db.storedPublicationVersions,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$StoredPublicationVersionsTableAnnotationComposer(
                $db: $db,
                $table: $db.storedPublicationVersions,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }
}

class $$StoredPublicationVersionHeadsTableTableManager
    extends
        RootTableManager<
          _$LocalDatabase,
          $StoredPublicationVersionHeadsTable,
          StoredPublicationVersionHead,
          $$StoredPublicationVersionHeadsTableFilterComposer,
          $$StoredPublicationVersionHeadsTableOrderingComposer,
          $$StoredPublicationVersionHeadsTableAnnotationComposer,
          $$StoredPublicationVersionHeadsTableCreateCompanionBuilder,
          $$StoredPublicationVersionHeadsTableUpdateCompanionBuilder,
          (
            StoredPublicationVersionHead,
            $$StoredPublicationVersionHeadsTableReferences,
          ),
          StoredPublicationVersionHead,
          PrefetchHooks Function({bool publicationId, bool versionId})
        > {
  $$StoredPublicationVersionHeadsTableTableManager(
    _$LocalDatabase db,
    $StoredPublicationVersionHeadsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$StoredPublicationVersionHeadsTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$StoredPublicationVersionHeadsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$StoredPublicationVersionHeadsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> publicationId = const Value.absent(),
                Value<String> versionId = const Value.absent(),
                Value<int> generation = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => StoredPublicationVersionHeadsCompanion(
                publicationId: publicationId,
                versionId: versionId,
                generation: generation,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String publicationId,
                required String versionId,
                required int generation,
                Value<int> rowid = const Value.absent(),
              }) => StoredPublicationVersionHeadsCompanion.insert(
                publicationId: publicationId,
                versionId: versionId,
                generation: generation,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$StoredPublicationVersionHeadsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({publicationId = false, versionId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (publicationId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.publicationId,
                                referencedTable:
                                    $$StoredPublicationVersionHeadsTableReferences
                                        ._publicationIdTable(db),
                                referencedColumn:
                                    $$StoredPublicationVersionHeadsTableReferences
                                        ._publicationIdTable(db)
                                        .id,
                              )
                              as T;
                    }
                    if (versionId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.versionId,
                                referencedTable:
                                    $$StoredPublicationVersionHeadsTableReferences
                                        ._versionIdTable(db),
                                referencedColumn:
                                    $$StoredPublicationVersionHeadsTableReferences
                                        ._versionIdTable(db)
                                        .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$StoredPublicationVersionHeadsTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDatabase,
      $StoredPublicationVersionHeadsTable,
      StoredPublicationVersionHead,
      $$StoredPublicationVersionHeadsTableFilterComposer,
      $$StoredPublicationVersionHeadsTableOrderingComposer,
      $$StoredPublicationVersionHeadsTableAnnotationComposer,
      $$StoredPublicationVersionHeadsTableCreateCompanionBuilder,
      $$StoredPublicationVersionHeadsTableUpdateCompanionBuilder,
      (
        StoredPublicationVersionHead,
        $$StoredPublicationVersionHeadsTableReferences,
      ),
      StoredPublicationVersionHead,
      PrefetchHooks Function({bool publicationId, bool versionId})
    >;
typedef $$StoredVersionProgressesTableCreateCompanionBuilder =
    StoredVersionProgressesCompanion Function({
      required String publicationId,
      required String versionId,
      required String locatorType,
      required String locatorValue,
      Value<double?> progression,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$StoredVersionProgressesTableUpdateCompanionBuilder =
    StoredVersionProgressesCompanion Function({
      Value<String> publicationId,
      Value<String> versionId,
      Value<String> locatorType,
      Value<String> locatorValue,
      Value<double?> progression,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

final class $$StoredVersionProgressesTableReferences
    extends
        BaseReferences<
          _$LocalDatabase,
          $StoredVersionProgressesTable,
          StoredVersionProgressesData
        > {
  $$StoredVersionProgressesTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $StoredPublicationsTable _publicationIdTable(_$LocalDatabase db) =>
      db.storedPublications.createAlias(
        $_aliasNameGenerator(
          db.storedVersionProgresses.publicationId,
          db.storedPublications.id,
        ),
      );

  $$StoredPublicationsTableProcessedTableManager get publicationId {
    final $_column = $_itemColumn<String>('publication_id')!;

    final manager = $$StoredPublicationsTableTableManager(
      $_db,
      $_db.storedPublications,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_publicationIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $StoredPublicationVersionsTable _versionIdTable(_$LocalDatabase db) =>
      db.storedPublicationVersions.createAlias(
        $_aliasNameGenerator(
          db.storedVersionProgresses.versionId,
          db.storedPublicationVersions.id,
        ),
      );

  $$StoredPublicationVersionsTableProcessedTableManager get versionId {
    final $_column = $_itemColumn<String>('version_id')!;

    final manager = $$StoredPublicationVersionsTableTableManager(
      $_db,
      $_db.storedPublicationVersions,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_versionIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$StoredVersionProgressesTableFilterComposer
    extends Composer<_$LocalDatabase, $StoredVersionProgressesTable> {
  $$StoredVersionProgressesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get locatorType => $composableBuilder(
    column: $table.locatorType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get locatorValue => $composableBuilder(
    column: $table.locatorValue,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get progression => $composableBuilder(
    column: $table.progression,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  $$StoredPublicationsTableFilterComposer get publicationId {
    final $$StoredPublicationsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.publicationId,
      referencedTable: $db.storedPublications,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$StoredPublicationsTableFilterComposer(
            $db: $db,
            $table: $db.storedPublications,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$StoredPublicationVersionsTableFilterComposer get versionId {
    final $$StoredPublicationVersionsTableFilterComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.versionId,
          referencedTable: $db.storedPublicationVersions,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$StoredPublicationVersionsTableFilterComposer(
                $db: $db,
                $table: $db.storedPublicationVersions,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }
}

class $$StoredVersionProgressesTableOrderingComposer
    extends Composer<_$LocalDatabase, $StoredVersionProgressesTable> {
  $$StoredVersionProgressesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get locatorType => $composableBuilder(
    column: $table.locatorType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get locatorValue => $composableBuilder(
    column: $table.locatorValue,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get progression => $composableBuilder(
    column: $table.progression,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$StoredPublicationsTableOrderingComposer get publicationId {
    final $$StoredPublicationsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.publicationId,
      referencedTable: $db.storedPublications,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$StoredPublicationsTableOrderingComposer(
            $db: $db,
            $table: $db.storedPublications,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$StoredPublicationVersionsTableOrderingComposer get versionId {
    final $$StoredPublicationVersionsTableOrderingComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.versionId,
          referencedTable: $db.storedPublicationVersions,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$StoredPublicationVersionsTableOrderingComposer(
                $db: $db,
                $table: $db.storedPublicationVersions,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }
}

class $$StoredVersionProgressesTableAnnotationComposer
    extends Composer<_$LocalDatabase, $StoredVersionProgressesTable> {
  $$StoredVersionProgressesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get locatorType => $composableBuilder(
    column: $table.locatorType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get locatorValue => $composableBuilder(
    column: $table.locatorValue,
    builder: (column) => column,
  );

  GeneratedColumn<double> get progression => $composableBuilder(
    column: $table.progression,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  $$StoredPublicationsTableAnnotationComposer get publicationId {
    final $$StoredPublicationsTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.publicationId,
          referencedTable: $db.storedPublications,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$StoredPublicationsTableAnnotationComposer(
                $db: $db,
                $table: $db.storedPublications,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }

  $$StoredPublicationVersionsTableAnnotationComposer get versionId {
    final $$StoredPublicationVersionsTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.versionId,
          referencedTable: $db.storedPublicationVersions,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$StoredPublicationVersionsTableAnnotationComposer(
                $db: $db,
                $table: $db.storedPublicationVersions,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }
}

class $$StoredVersionProgressesTableTableManager
    extends
        RootTableManager<
          _$LocalDatabase,
          $StoredVersionProgressesTable,
          StoredVersionProgressesData,
          $$StoredVersionProgressesTableFilterComposer,
          $$StoredVersionProgressesTableOrderingComposer,
          $$StoredVersionProgressesTableAnnotationComposer,
          $$StoredVersionProgressesTableCreateCompanionBuilder,
          $$StoredVersionProgressesTableUpdateCompanionBuilder,
          (
            StoredVersionProgressesData,
            $$StoredVersionProgressesTableReferences,
          ),
          StoredVersionProgressesData,
          PrefetchHooks Function({bool publicationId, bool versionId})
        > {
  $$StoredVersionProgressesTableTableManager(
    _$LocalDatabase db,
    $StoredVersionProgressesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$StoredVersionProgressesTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$StoredVersionProgressesTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$StoredVersionProgressesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> publicationId = const Value.absent(),
                Value<String> versionId = const Value.absent(),
                Value<String> locatorType = const Value.absent(),
                Value<String> locatorValue = const Value.absent(),
                Value<double?> progression = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => StoredVersionProgressesCompanion(
                publicationId: publicationId,
                versionId: versionId,
                locatorType: locatorType,
                locatorValue: locatorValue,
                progression: progression,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String publicationId,
                required String versionId,
                required String locatorType,
                required String locatorValue,
                Value<double?> progression = const Value.absent(),
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => StoredVersionProgressesCompanion.insert(
                publicationId: publicationId,
                versionId: versionId,
                locatorType: locatorType,
                locatorValue: locatorValue,
                progression: progression,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$StoredVersionProgressesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({publicationId = false, versionId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (publicationId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.publicationId,
                                referencedTable:
                                    $$StoredVersionProgressesTableReferences
                                        ._publicationIdTable(db),
                                referencedColumn:
                                    $$StoredVersionProgressesTableReferences
                                        ._publicationIdTable(db)
                                        .id,
                              )
                              as T;
                    }
                    if (versionId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.versionId,
                                referencedTable:
                                    $$StoredVersionProgressesTableReferences
                                        ._versionIdTable(db),
                                referencedColumn:
                                    $$StoredVersionProgressesTableReferences
                                        ._versionIdTable(db)
                                        .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$StoredVersionProgressesTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDatabase,
      $StoredVersionProgressesTable,
      StoredVersionProgressesData,
      $$StoredVersionProgressesTableFilterComposer,
      $$StoredVersionProgressesTableOrderingComposer,
      $$StoredVersionProgressesTableAnnotationComposer,
      $$StoredVersionProgressesTableCreateCompanionBuilder,
      $$StoredVersionProgressesTableUpdateCompanionBuilder,
      (StoredVersionProgressesData, $$StoredVersionProgressesTableReferences),
      StoredVersionProgressesData,
      PrefetchHooks Function({bool publicationId, bool versionId})
    >;
typedef $$StoredAnnotationVersionBindingsTableCreateCompanionBuilder =
    StoredAnnotationVersionBindingsCompanion Function({
      required String id,
      required String publicationId,
      required String annotationId,
      required String versionId,
      required String locatorType,
      required String locatorValue,
      required String quote,
      required String anchorProof,
      required String originalJson,
      Value<String?> previousId,
      required DateTime createdAt,
      Value<DateTime?> revokedAt,
      Value<int> rowid,
    });
typedef $$StoredAnnotationVersionBindingsTableUpdateCompanionBuilder =
    StoredAnnotationVersionBindingsCompanion Function({
      Value<String> id,
      Value<String> publicationId,
      Value<String> annotationId,
      Value<String> versionId,
      Value<String> locatorType,
      Value<String> locatorValue,
      Value<String> quote,
      Value<String> anchorProof,
      Value<String> originalJson,
      Value<String?> previousId,
      Value<DateTime> createdAt,
      Value<DateTime?> revokedAt,
      Value<int> rowid,
    });

final class $$StoredAnnotationVersionBindingsTableReferences
    extends
        BaseReferences<
          _$LocalDatabase,
          $StoredAnnotationVersionBindingsTable,
          StoredAnnotationVersionBinding
        > {
  $$StoredAnnotationVersionBindingsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $StoredPublicationsTable _publicationIdTable(_$LocalDatabase db) =>
      db.storedPublications.createAlias(
        $_aliasNameGenerator(
          db.storedAnnotationVersionBindings.publicationId,
          db.storedPublications.id,
        ),
      );

  $$StoredPublicationsTableProcessedTableManager get publicationId {
    final $_column = $_itemColumn<String>('publication_id')!;

    final manager = $$StoredPublicationsTableTableManager(
      $_db,
      $_db.storedPublications,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_publicationIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $StoredPublicationVersionsTable _versionIdTable(_$LocalDatabase db) =>
      db.storedPublicationVersions.createAlias(
        $_aliasNameGenerator(
          db.storedAnnotationVersionBindings.versionId,
          db.storedPublicationVersions.id,
        ),
      );

  $$StoredPublicationVersionsTableProcessedTableManager get versionId {
    final $_column = $_itemColumn<String>('version_id')!;

    final manager = $$StoredPublicationVersionsTableTableManager(
      $_db,
      $_db.storedPublicationVersions,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_versionIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$StoredAnnotationVersionBindingsTableFilterComposer
    extends Composer<_$LocalDatabase, $StoredAnnotationVersionBindingsTable> {
  $$StoredAnnotationVersionBindingsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get annotationId => $composableBuilder(
    column: $table.annotationId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get locatorType => $composableBuilder(
    column: $table.locatorType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get locatorValue => $composableBuilder(
    column: $table.locatorValue,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get quote => $composableBuilder(
    column: $table.quote,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get anchorProof => $composableBuilder(
    column: $table.anchorProof,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get originalJson => $composableBuilder(
    column: $table.originalJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get previousId => $composableBuilder(
    column: $table.previousId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get revokedAt => $composableBuilder(
    column: $table.revokedAt,
    builder: (column) => ColumnFilters(column),
  );

  $$StoredPublicationsTableFilterComposer get publicationId {
    final $$StoredPublicationsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.publicationId,
      referencedTable: $db.storedPublications,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$StoredPublicationsTableFilterComposer(
            $db: $db,
            $table: $db.storedPublications,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$StoredPublicationVersionsTableFilterComposer get versionId {
    final $$StoredPublicationVersionsTableFilterComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.versionId,
          referencedTable: $db.storedPublicationVersions,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$StoredPublicationVersionsTableFilterComposer(
                $db: $db,
                $table: $db.storedPublicationVersions,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }
}

class $$StoredAnnotationVersionBindingsTableOrderingComposer
    extends Composer<_$LocalDatabase, $StoredAnnotationVersionBindingsTable> {
  $$StoredAnnotationVersionBindingsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get annotationId => $composableBuilder(
    column: $table.annotationId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get locatorType => $composableBuilder(
    column: $table.locatorType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get locatorValue => $composableBuilder(
    column: $table.locatorValue,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get quote => $composableBuilder(
    column: $table.quote,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get anchorProof => $composableBuilder(
    column: $table.anchorProof,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get originalJson => $composableBuilder(
    column: $table.originalJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get previousId => $composableBuilder(
    column: $table.previousId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get revokedAt => $composableBuilder(
    column: $table.revokedAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$StoredPublicationsTableOrderingComposer get publicationId {
    final $$StoredPublicationsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.publicationId,
      referencedTable: $db.storedPublications,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$StoredPublicationsTableOrderingComposer(
            $db: $db,
            $table: $db.storedPublications,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$StoredPublicationVersionsTableOrderingComposer get versionId {
    final $$StoredPublicationVersionsTableOrderingComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.versionId,
          referencedTable: $db.storedPublicationVersions,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$StoredPublicationVersionsTableOrderingComposer(
                $db: $db,
                $table: $db.storedPublicationVersions,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }
}

class $$StoredAnnotationVersionBindingsTableAnnotationComposer
    extends Composer<_$LocalDatabase, $StoredAnnotationVersionBindingsTable> {
  $$StoredAnnotationVersionBindingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get annotationId => $composableBuilder(
    column: $table.annotationId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get locatorType => $composableBuilder(
    column: $table.locatorType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get locatorValue => $composableBuilder(
    column: $table.locatorValue,
    builder: (column) => column,
  );

  GeneratedColumn<String> get quote =>
      $composableBuilder(column: $table.quote, builder: (column) => column);

  GeneratedColumn<String> get anchorProof => $composableBuilder(
    column: $table.anchorProof,
    builder: (column) => column,
  );

  GeneratedColumn<String> get originalJson => $composableBuilder(
    column: $table.originalJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get previousId => $composableBuilder(
    column: $table.previousId,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get revokedAt =>
      $composableBuilder(column: $table.revokedAt, builder: (column) => column);

  $$StoredPublicationsTableAnnotationComposer get publicationId {
    final $$StoredPublicationsTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.publicationId,
          referencedTable: $db.storedPublications,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$StoredPublicationsTableAnnotationComposer(
                $db: $db,
                $table: $db.storedPublications,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }

  $$StoredPublicationVersionsTableAnnotationComposer get versionId {
    final $$StoredPublicationVersionsTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.versionId,
          referencedTable: $db.storedPublicationVersions,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$StoredPublicationVersionsTableAnnotationComposer(
                $db: $db,
                $table: $db.storedPublicationVersions,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }
}

class $$StoredAnnotationVersionBindingsTableTableManager
    extends
        RootTableManager<
          _$LocalDatabase,
          $StoredAnnotationVersionBindingsTable,
          StoredAnnotationVersionBinding,
          $$StoredAnnotationVersionBindingsTableFilterComposer,
          $$StoredAnnotationVersionBindingsTableOrderingComposer,
          $$StoredAnnotationVersionBindingsTableAnnotationComposer,
          $$StoredAnnotationVersionBindingsTableCreateCompanionBuilder,
          $$StoredAnnotationVersionBindingsTableUpdateCompanionBuilder,
          (
            StoredAnnotationVersionBinding,
            $$StoredAnnotationVersionBindingsTableReferences,
          ),
          StoredAnnotationVersionBinding,
          PrefetchHooks Function({bool publicationId, bool versionId})
        > {
  $$StoredAnnotationVersionBindingsTableTableManager(
    _$LocalDatabase db,
    $StoredAnnotationVersionBindingsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$StoredAnnotationVersionBindingsTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$StoredAnnotationVersionBindingsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$StoredAnnotationVersionBindingsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> publicationId = const Value.absent(),
                Value<String> annotationId = const Value.absent(),
                Value<String> versionId = const Value.absent(),
                Value<String> locatorType = const Value.absent(),
                Value<String> locatorValue = const Value.absent(),
                Value<String> quote = const Value.absent(),
                Value<String> anchorProof = const Value.absent(),
                Value<String> originalJson = const Value.absent(),
                Value<String?> previousId = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime?> revokedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => StoredAnnotationVersionBindingsCompanion(
                id: id,
                publicationId: publicationId,
                annotationId: annotationId,
                versionId: versionId,
                locatorType: locatorType,
                locatorValue: locatorValue,
                quote: quote,
                anchorProof: anchorProof,
                originalJson: originalJson,
                previousId: previousId,
                createdAt: createdAt,
                revokedAt: revokedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String publicationId,
                required String annotationId,
                required String versionId,
                required String locatorType,
                required String locatorValue,
                required String quote,
                required String anchorProof,
                required String originalJson,
                Value<String?> previousId = const Value.absent(),
                required DateTime createdAt,
                Value<DateTime?> revokedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => StoredAnnotationVersionBindingsCompanion.insert(
                id: id,
                publicationId: publicationId,
                annotationId: annotationId,
                versionId: versionId,
                locatorType: locatorType,
                locatorValue: locatorValue,
                quote: quote,
                anchorProof: anchorProof,
                originalJson: originalJson,
                previousId: previousId,
                createdAt: createdAt,
                revokedAt: revokedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$StoredAnnotationVersionBindingsTableReferences(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({publicationId = false, versionId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (publicationId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.publicationId,
                                referencedTable:
                                    $$StoredAnnotationVersionBindingsTableReferences
                                        ._publicationIdTable(db),
                                referencedColumn:
                                    $$StoredAnnotationVersionBindingsTableReferences
                                        ._publicationIdTable(db)
                                        .id,
                              )
                              as T;
                    }
                    if (versionId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.versionId,
                                referencedTable:
                                    $$StoredAnnotationVersionBindingsTableReferences
                                        ._versionIdTable(db),
                                referencedColumn:
                                    $$StoredAnnotationVersionBindingsTableReferences
                                        ._versionIdTable(db)
                                        .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$StoredAnnotationVersionBindingsTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDatabase,
      $StoredAnnotationVersionBindingsTable,
      StoredAnnotationVersionBinding,
      $$StoredAnnotationVersionBindingsTableFilterComposer,
      $$StoredAnnotationVersionBindingsTableOrderingComposer,
      $$StoredAnnotationVersionBindingsTableAnnotationComposer,
      $$StoredAnnotationVersionBindingsTableCreateCompanionBuilder,
      $$StoredAnnotationVersionBindingsTableUpdateCompanionBuilder,
      (
        StoredAnnotationVersionBinding,
        $$StoredAnnotationVersionBindingsTableReferences,
      ),
      StoredAnnotationVersionBinding,
      PrefetchHooks Function({bool publicationId, bool versionId})
    >;
typedef $$StoredPublicationVersionOperationsTableCreateCompanionBuilder =
    StoredPublicationVersionOperationsCompanion Function({
      required String id,
      required String publicationId,
      required String kind,
      required String state,
      required String payloadJson,
      required DateTime createdAt,
      Value<int> rowid,
    });
typedef $$StoredPublicationVersionOperationsTableUpdateCompanionBuilder =
    StoredPublicationVersionOperationsCompanion Function({
      Value<String> id,
      Value<String> publicationId,
      Value<String> kind,
      Value<String> state,
      Value<String> payloadJson,
      Value<DateTime> createdAt,
      Value<int> rowid,
    });

final class $$StoredPublicationVersionOperationsTableReferences
    extends
        BaseReferences<
          _$LocalDatabase,
          $StoredPublicationVersionOperationsTable,
          StoredPublicationVersionOperation
        > {
  $$StoredPublicationVersionOperationsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $StoredPublicationsTable _publicationIdTable(_$LocalDatabase db) =>
      db.storedPublications.createAlias(
        $_aliasNameGenerator(
          db.storedPublicationVersionOperations.publicationId,
          db.storedPublications.id,
        ),
      );

  $$StoredPublicationsTableProcessedTableManager get publicationId {
    final $_column = $_itemColumn<String>('publication_id')!;

    final manager = $$StoredPublicationsTableTableManager(
      $_db,
      $_db.storedPublications,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_publicationIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$StoredPublicationVersionOperationsTableFilterComposer
    extends
        Composer<_$LocalDatabase, $StoredPublicationVersionOperationsTable> {
  $$StoredPublicationVersionOperationsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get state => $composableBuilder(
    column: $table.state,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  $$StoredPublicationsTableFilterComposer get publicationId {
    final $$StoredPublicationsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.publicationId,
      referencedTable: $db.storedPublications,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$StoredPublicationsTableFilterComposer(
            $db: $db,
            $table: $db.storedPublications,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$StoredPublicationVersionOperationsTableOrderingComposer
    extends
        Composer<_$LocalDatabase, $StoredPublicationVersionOperationsTable> {
  $$StoredPublicationVersionOperationsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get state => $composableBuilder(
    column: $table.state,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$StoredPublicationsTableOrderingComposer get publicationId {
    final $$StoredPublicationsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.publicationId,
      referencedTable: $db.storedPublications,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$StoredPublicationsTableOrderingComposer(
            $db: $db,
            $table: $db.storedPublications,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$StoredPublicationVersionOperationsTableAnnotationComposer
    extends
        Composer<_$LocalDatabase, $StoredPublicationVersionOperationsTable> {
  $$StoredPublicationVersionOperationsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get state =>
      $composableBuilder(column: $table.state, builder: (column) => column);

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  $$StoredPublicationsTableAnnotationComposer get publicationId {
    final $$StoredPublicationsTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.publicationId,
          referencedTable: $db.storedPublications,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$StoredPublicationsTableAnnotationComposer(
                $db: $db,
                $table: $db.storedPublications,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }
}

class $$StoredPublicationVersionOperationsTableTableManager
    extends
        RootTableManager<
          _$LocalDatabase,
          $StoredPublicationVersionOperationsTable,
          StoredPublicationVersionOperation,
          $$StoredPublicationVersionOperationsTableFilterComposer,
          $$StoredPublicationVersionOperationsTableOrderingComposer,
          $$StoredPublicationVersionOperationsTableAnnotationComposer,
          $$StoredPublicationVersionOperationsTableCreateCompanionBuilder,
          $$StoredPublicationVersionOperationsTableUpdateCompanionBuilder,
          (
            StoredPublicationVersionOperation,
            $$StoredPublicationVersionOperationsTableReferences,
          ),
          StoredPublicationVersionOperation,
          PrefetchHooks Function({bool publicationId})
        > {
  $$StoredPublicationVersionOperationsTableTableManager(
    _$LocalDatabase db,
    $StoredPublicationVersionOperationsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$StoredPublicationVersionOperationsTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$StoredPublicationVersionOperationsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$StoredPublicationVersionOperationsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> publicationId = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String> state = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => StoredPublicationVersionOperationsCompanion(
                id: id,
                publicationId: publicationId,
                kind: kind,
                state: state,
                payloadJson: payloadJson,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String publicationId,
                required String kind,
                required String state,
                required String payloadJson,
                required DateTime createdAt,
                Value<int> rowid = const Value.absent(),
              }) => StoredPublicationVersionOperationsCompanion.insert(
                id: id,
                publicationId: publicationId,
                kind: kind,
                state: state,
                payloadJson: payloadJson,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$StoredPublicationVersionOperationsTableReferences(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({publicationId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (publicationId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.publicationId,
                                referencedTable:
                                    $$StoredPublicationVersionOperationsTableReferences
                                        ._publicationIdTable(db),
                                referencedColumn:
                                    $$StoredPublicationVersionOperationsTableReferences
                                        ._publicationIdTable(db)
                                        .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$StoredPublicationVersionOperationsTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDatabase,
      $StoredPublicationVersionOperationsTable,
      StoredPublicationVersionOperation,
      $$StoredPublicationVersionOperationsTableFilterComposer,
      $$StoredPublicationVersionOperationsTableOrderingComposer,
      $$StoredPublicationVersionOperationsTableAnnotationComposer,
      $$StoredPublicationVersionOperationsTableCreateCompanionBuilder,
      $$StoredPublicationVersionOperationsTableUpdateCompanionBuilder,
      (
        StoredPublicationVersionOperation,
        $$StoredPublicationVersionOperationsTableReferences,
      ),
      StoredPublicationVersionOperation,
      PrefetchHooks Function({bool publicationId})
    >;

class $LocalDatabaseManager {
  final _$LocalDatabase _db;
  $LocalDatabaseManager(this._db);
  $$StoredLibrarySourcesTableTableManager get storedLibrarySources =>
      $$StoredLibrarySourcesTableTableManager(_db, _db.storedLibrarySources);
  $$StoredPublicationsTableTableManager get storedPublications =>
      $$StoredPublicationsTableTableManager(_db, _db.storedPublications);
  $$StoredReadingProgressesTableTableManager get storedReadingProgresses =>
      $$StoredReadingProgressesTableTableManager(
        _db,
        _db.storedReadingProgresses,
      );
  $$StoredKavitaSyncsTableTableManager get storedKavitaSyncs =>
      $$StoredKavitaSyncsTableTableManager(_db, _db.storedKavitaSyncs);
  $$StoredReadingBookmarksTableTableManager get storedReadingBookmarks =>
      $$StoredReadingBookmarksTableTableManager(
        _db,
        _db.storedReadingBookmarks,
      );
  $$StoredReadingAnnotationsTableTableManager get storedReadingAnnotations =>
      $$StoredReadingAnnotationsTableTableManager(
        _db,
        _db.storedReadingAnnotations,
      );
  $$StoredPublicationAssetsTableTableManager get storedPublicationAssets =>
      $$StoredPublicationAssetsTableTableManager(
        _db,
        _db.storedPublicationAssets,
      );
  $$StoredBookCollectionsTableTableManager get storedBookCollections =>
      $$StoredBookCollectionsTableTableManager(_db, _db.storedBookCollections);
  $$StoredCollectionPublicationsTableTableManager
  get storedCollectionPublications =>
      $$StoredCollectionPublicationsTableTableManager(
        _db,
        _db.storedCollectionPublications,
      );
  $$StoredBackupRestoresTableTableManager get storedBackupRestores =>
      $$StoredBackupRestoresTableTableManager(_db, _db.storedBackupRestores);
  $$StoredReadingSessionsTableTableManager get storedReadingSessions =>
      $$StoredReadingSessionsTableTableManager(_db, _db.storedReadingSessions);
  $$StoredReadingStatisticsStatesTableTableManager
  get storedReadingStatisticsStates =>
      $$StoredReadingStatisticsStatesTableTableManager(
        _db,
        _db.storedReadingStatisticsStates,
      );
  $$StoredAudioTracksTableTableManager get storedAudioTracks =>
      $$StoredAudioTracksTableTableManager(_db, _db.storedAudioTracks);
  $$StoredPublicationVersionsTableTableManager get storedPublicationVersions =>
      $$StoredPublicationVersionsTableTableManager(
        _db,
        _db.storedPublicationVersions,
      );
  $$StoredPublicationVersionHeadsTableTableManager
  get storedPublicationVersionHeads =>
      $$StoredPublicationVersionHeadsTableTableManager(
        _db,
        _db.storedPublicationVersionHeads,
      );
  $$StoredVersionProgressesTableTableManager get storedVersionProgresses =>
      $$StoredVersionProgressesTableTableManager(
        _db,
        _db.storedVersionProgresses,
      );
  $$StoredAnnotationVersionBindingsTableTableManager
  get storedAnnotationVersionBindings =>
      $$StoredAnnotationVersionBindingsTableTableManager(
        _db,
        _db.storedAnnotationVersionBindings,
      );
  $$StoredPublicationVersionOperationsTableTableManager
  get storedPublicationVersionOperations =>
      $$StoredPublicationVersionOperationsTableTableManager(
        _db,
        _db.storedPublicationVersionOperations,
      );
}
