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
  List<GeneratedColumn> get $columns => [id, kind, name, endpoint, createdAt];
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
  final DateTime createdAt;
  const StoredLibrarySource({
    required this.id,
    required this.kind,
    required this.name,
    this.endpoint,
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
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  StoredLibrarySource copyWith({
    String? id,
    String? kind,
    String? name,
    Value<String?> endpoint = const Value.absent(),
    DateTime? createdAt,
  }) => StoredLibrarySource(
    id: id ?? this.id,
    kind: kind ?? this.kind,
    name: name ?? this.name,
    endpoint: endpoint.present ? endpoint.value : this.endpoint,
    createdAt: createdAt ?? this.createdAt,
  );
  StoredLibrarySource copyWithCompanion(StoredLibrarySourcesCompanion data) {
    return StoredLibrarySource(
      id: data.id.present ? data.id.value : this.id,
      kind: data.kind.present ? data.kind.value : this.kind,
      name: data.name.present ? data.name.value : this.name,
      endpoint: data.endpoint.present ? data.endpoint.value : this.endpoint,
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
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, kind, name, endpoint, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StoredLibrarySource &&
          other.id == this.id &&
          other.kind == this.kind &&
          other.name == this.name &&
          other.endpoint == this.endpoint &&
          other.createdAt == this.createdAt);
}

class StoredLibrarySourcesCompanion
    extends UpdateCompanion<StoredLibrarySource> {
  final Value<String> id;
  final Value<String> kind;
  final Value<String> name;
  final Value<String?> endpoint;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const StoredLibrarySourcesCompanion({
    this.id = const Value.absent(),
    this.kind = const Value.absent(),
    this.name = const Value.absent(),
    this.endpoint = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  StoredLibrarySourcesCompanion.insert({
    required String id,
    required String kind,
    required String name,
    this.endpoint = const Value.absent(),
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
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (kind != null) 'kind': kind,
      if (name != null) 'name': name,
      if (endpoint != null) 'endpoint': endpoint,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  StoredLibrarySourcesCompanion copyWith({
    Value<String>? id,
    Value<String>? kind,
    Value<String>? name,
    Value<String?>? endpoint,
    Value<DateTime>? createdAt,
    Value<int>? rowid,
  }) {
    return StoredLibrarySourcesCompanion(
      id: id ?? this.id,
      kind: kind ?? this.kind,
      name: name ?? this.name,
      endpoint: endpoint ?? this.endpoint,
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

abstract class _$LocalDatabase extends GeneratedDatabase {
  _$LocalDatabase(QueryExecutor e) : super(e);
  $LocalDatabaseManager get managers => $LocalDatabaseManager(this);
  late final $StoredLibrarySourcesTable storedLibrarySources =
      $StoredLibrarySourcesTable(this);
  late final $StoredPublicationsTable storedPublications =
      $StoredPublicationsTable(this);
  late final $StoredReadingProgressesTable storedReadingProgresses =
      $StoredReadingProgressesTable(this);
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
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    storedLibrarySources,
    storedPublications,
    storedReadingProgresses,
    storedReadingBookmarks,
    storedReadingAnnotations,
    storedPublicationAssets,
    storedBookCollections,
    storedCollectionPublications,
    storedBackupRestores,
    storedReadingSessions,
    storedReadingStatisticsStates,
    storedAudioTracks,
  ];
}

typedef $$StoredLibrarySourcesTableCreateCompanionBuilder =
    StoredLibrarySourcesCompanion Function({
      required String id,
      required String kind,
      required String name,
      Value<String?> endpoint,
      required DateTime createdAt,
      Value<int> rowid,
    });
typedef $$StoredLibrarySourcesTableUpdateCompanionBuilder =
    StoredLibrarySourcesCompanion Function({
      Value<String> id,
      Value<String> kind,
      Value<String> name,
      Value<String?> endpoint,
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
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => StoredLibrarySourcesCompanion(
                id: id,
                kind: kind,
                name: name,
                endpoint: endpoint,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String kind,
                required String name,
                Value<String?> endpoint = const Value.absent(),
                required DateTime createdAt,
                Value<int> rowid = const Value.absent(),
              }) => StoredLibrarySourcesCompanion.insert(
                id: id,
                kind: kind,
                name: name,
                endpoint: endpoint,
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
          (
            StoredPublication,
            BaseReferences<
              _$LocalDatabase,
              $StoredPublicationsTable,
              StoredPublication
            >,
          ),
          StoredPublication,
          PrefetchHooks Function()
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
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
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
      (
        StoredPublication,
        BaseReferences<
          _$LocalDatabase,
          $StoredPublicationsTable,
          StoredPublication
        >,
      ),
      StoredPublication,
      PrefetchHooks Function()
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
}
