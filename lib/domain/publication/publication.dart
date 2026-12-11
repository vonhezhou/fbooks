import 'package:fbooks/domain/publication/publication_metadata.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/publication/publication_id.dart';

/// The file family determines which reader and reading locator can be used.
enum PublicationFormat {
  comicArchive,
  comicDirectory,
  epub,
  pdf,
  text,
  mobi,
  fb2,
  markdown,
  html,
  audio,
}

/// A user-visible publication independent of its database or file-system form.
class Publication {
  const Publication({
    required this.id,
    required this.source,
    required this._title,
    required this.format,
    this._authors = const [],
    this._description,
    this.coverUri,
    this._publishedAt,
    this._tags = const [],
    this.assets = const [],
    this.addedAt,
    this.lastReadAt,
    this._publisher,
    this._language,
    this._identifier,
    this._series,
    this._seriesNumber,
    this.userMetadata = const PublicationMetadataOverrides.empty(),
  });

  Object? metadataValue(PublicationMetadataField field) => switch (field) {
    PublicationMetadataField.title => title,
    PublicationMetadataField.authors => authors,
    PublicationMetadataField.description => description,
    PublicationMetadataField.publishedAt => publishedAt,
    PublicationMetadataField.tags => tags,
    PublicationMetadataField.publisher => publisher,
    PublicationMetadataField.language => language,
    PublicationMetadataField.identifier => identifier,
    PublicationMetadataField.series => series,
    PublicationMetadataField.seriesNumber => seriesNumber,
  };

  final PublicationMetadataOverrides userMetadata;
  int? get rating => userMetadata.rating;
  final String? _publisher, _language, _identifier, _series, _seriesNumber;
  String? get publisher =>
      userMetadata.resolve(PublicationMetadataField.publisher, _publisher);
  String? get language =>
      userMetadata.resolve(PublicationMetadataField.language, _language);
  String? get identifier =>
      userMetadata.resolve(PublicationMetadataField.identifier, _identifier);
  String? get series =>
      userMetadata.resolve(PublicationMetadataField.series, _series);
  String? get seriesNumber => userMetadata.resolve(
    PublicationMetadataField.seriesNumber,
    _seriesNumber,
  );

  // 资产修复、封面替换等流程复制来源值，避免把用户覆盖重新写成书源原值。
  Publication withoutMetadataOverrides() => Publication(
    id: id,
    source: source,
    title: _title,
    authors: _authors,
    format: format,
    description: _description,
    coverUri: coverUri,
    publishedAt: _publishedAt,
    tags: _tags,
    assets: assets,
    addedAt: addedAt,
    lastReadAt: lastReadAt,
    publisher: _publisher,
    language: _language,
    identifier: _identifier,
    series: _series,
    seriesNumber: _seriesNumber,
  );

  final PublicationId id;
  final LibrarySource source;
  final String _title;
  String get title =>
      userMetadata.resolve(PublicationMetadataField.title, _title);
  final List<String> _authors;
  List<String> get authors =>
      userMetadata.resolve(PublicationMetadataField.authors, _authors);
  final PublicationFormat format;
  final String? _description;
  String? get description =>
      userMetadata.resolve(PublicationMetadataField.description, _description);
  final Uri? coverUri;
  final DateTime? _publishedAt;
  DateTime? get publishedAt =>
      userMetadata.resolve(PublicationMetadataField.publishedAt, _publishedAt);
  final List<String> _tags;
  List<String> get tags =>
      userMetadata.resolve(PublicationMetadataField.tags, _tags);
  final List<PublicationAsset> assets;
  Publication withAssets(List<PublicationAsset> value) => Publication(
    id: id,
    source: source,
    title: _title,
    authors: _authors,
    format: format,
    description: _description,
    coverUri: coverUri,
    publishedAt: _publishedAt,
    tags: _tags,
    assets: value,
    addedAt: addedAt,
    lastReadAt: lastReadAt,
    publisher: _publisher,
    language: _language,
    identifier: _identifier,
    series: _series,
    seriesNumber: _seriesNumber,
    userMetadata: userMetadata,
  );
  final DateTime? addedAt;
  final DateTime? lastReadAt;
}
