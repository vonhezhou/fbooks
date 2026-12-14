import 'dart:convert';

import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/library/library_source_repository.dart';

import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/opds/opds_catalog.dart';
import 'package:fbooks/application/sources/source_catalog.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/publication/publication_repository.dart';
import 'package:uuid/uuid.dart';

class CatalogLibrary {
  CatalogLibrary(
    this._publications, {
    this._catalog,
    this.transaction,
    this._sources,
  });
  final PublicationRepository _publications;
  final SourceCatalog? _catalog;
  final LibrarySourceRepository? _sources;
  final Future<Publication> Function(Future<Publication> Function())?
  transaction;
  final _saving = <Uri, Future<Publication>>{};

  Future<Publication> add(CatalogBook book) async {
    final active = _saving[book.identity];
    if (active != null) return active;
    final operation =
        [
              LibrarySourceKind.kavita,
              LibrarySourceKind.plugin,
            ].contains(book.source.kind) &&
            transaction != null
        ? transaction!(() => _add(book))
        : _add(book);
    _saving[book.identity] = operation;
    try {
      return await operation;
    } finally {
      _saving.remove(book.identity);
    }
  }

  Future<Publication> _add(CatalogBook book) async {
    if ([
          LibrarySourceKind.kavita,
          LibrarySourceKind.plugin,
        ].contains(book.source.kind) &&
        _sources != null) {
      final current = (await _sources.listSources())
          .where((source) => source.id == book.source.id)
          .firstOrNull;
      if (current?.kind != book.source.kind ||
          current?.endpoint != book.source.endpoint ||
          current?.pluginManifest != book.source.pluginManifest) {
        throw StateError('Catalog source changed before adding original');
      }
    }
    final existing = await _publications.findByAssetLocation(book.identity);
    if (existing != null) {
      // 旧元数据可补在线入口，保留当前原件、覆盖元数据及阅读记录。
      if (book.source.kind == LibrarySourceKind.kavita &&
          book.canReadOnline &&
          !existing.assets.any(
            (a) => a.kind == PublicationAssetKind.remoteContent,
          )) {
        final updated = existing.withAssets([
          ...existing.assets,
          PublicationAsset(
            id: '${existing.id}:remote',
            publicationId: existing.id,
            kind: PublicationAssetKind.remoteContent,
            location: book.identity.replace(
              queryParameters: {'sourceKey': book.sourceKey!, 'key': book.key},
            ),
          ),
        ]);
        await _publications.save(updated);
        return updated;
      }
      return existing;
    }
    for (final acquisition
        in [
              LibrarySourceKind.kavita,
              LibrarySourceKind.plugin,
            ].contains(book.source.kind)
            ? const <OpdsAcquisition>[]
            : book.acquisitions) {
      final acquired = await _publications.findByAssetLocation(
        acquisition.href,
      );
      if (acquired?.source.id == book.source.id) return acquired!;
    }
    Publication? legacy;
    if (book.source.kind == LibrarySourceKind.mansou &&
        book.canReadOnline &&
        _catalog != null) {
      List<MansouDownload> tasks;
      try {
        tasks = await _catalog.existingDownloads(book);
      } catch (_) {
        tasks = const [];
      } // 离线仍可保存已发现的元数据。
      for (final task in tasks) {
        legacy = await _publications.findByAssetLocation(
          task.identity(book.source),
        );
        if (legacy != null) {
          break;
        }
      }
    }
    final id =
        legacy?.id ??
        const Uuid().v5(Namespace.url.value, book.identity.toString());
    final publication = Publication(
      id: id,
      source: book.source,
      title: book.title,
      series: book.series,
      seriesNumber: book.seriesNumber,
      authors: book.authors,
      format: legacy?.format ?? book.format,
      description: book.description,
      coverUri: book.cover,
      publishedAt: book.publishedAt,
      tags: book.tags,
      addedAt: legacy?.addedAt,
      assets: [
        ...?legacy?.assets,
        PublicationAsset(
          id: '$id:identity',
          publicationId: id,
          kind: PublicationAssetKind.importedSource,
          location: book.identity,
        ),
        if (book.canReadOnline)
          PublicationAsset(
            id: '$id:remote',
            publicationId: id,
            kind: PublicationAssetKind.remoteContent,
            location: book.identity.replace(
              queryParameters: {
                'title': book.title,
                'sourceKey': book.sourceKey!,
                'key': book.key,
              },
            ),
          ),
        for (
          var index = 0;
          book.source.kind != LibrarySourceKind.plugin &&
              index < book.acquisitions.length;
          index++
        )
          PublicationAsset(
            id: '$id:acquisition:$index',
            publicationId: id,
            kind: PublicationAssetKind.remoteAcquisition,
            location: book.acquisitions[index].href,
            mediaType: book.acquisitions[index].mediaType,
          ),
      ],
    );
    await _publications.save(publication);
    return publication;
  }

  Future<void> attachDownload(CatalogBook book, MansouDownload download) async {
    final publication = await add(book);
    final sourceMetadata = publication.withoutMetadataOverrides();
    await _publications.save(
      Publication(
        userMetadata: publication.userMetadata,
        publisher: sourceMetadata.publisher,
        language: sourceMetadata.language,
        identifier: sourceMetadata.identifier,
        series: sourceMetadata.series,
        seriesNumber: sourceMetadata.seriesNumber,
        id: publication.id,
        source: publication.source,
        title: sourceMetadata.title,
        authors: sourceMetadata.authors,
        format: publication.format,
        description: sourceMetadata.description,
        coverUri: publication.coverUri,
        publishedAt: sourceMetadata.publishedAt,
        tags: sourceMetadata.tags,
        addedAt: publication.addedAt,
        assets: [
          ...publication.assets.where(
            (asset) =>
                asset.kind != PublicationAssetKind.remoteDownload &&
                asset.kind != PublicationAssetKind.remoteContent,
          ),
          PublicationAsset(
            id: '${publication.id}:remote',
            publicationId: publication.id,
            kind: PublicationAssetKind.remoteContent,
            location: book.identity.replace(
              queryParameters: {
                'sourceKey': book.sourceKey!,
                'key': book.key,
                'chapters': jsonEncode([
                  for (final chapter in book.chapters)
                    {'key': chapter.key, 'title': chapter.title},
                ]),
              },
            ),
          ),
          PublicationAsset(
            id: '${publication.id}:task',
            publicationId: publication.id,
            kind: PublicationAssetKind.remoteDownload,
            location: download.identity(book.source),
          ),
        ],
      ),
    );
  }
}

CatalogBook? remoteBook(Publication publication) {
  final asset = publication.assets
      .where((item) => item.kind == PublicationAssetKind.remoteContent)
      .firstOrNull;
  if (asset == null) return null;
  final params = asset.location.queryParameters;
  return CatalogBook(
    source: publication.source,
    onlinePages:
        publication.source.kind == LibrarySourceKind.kavita &&
        publication.format == PublicationFormat.comicArchive,
    key: params['key']!,
    sourceKey: params['sourceKey'],
    title: publication.title,
    series: publication.series,
    seriesNumber: publication.seriesNumber,
    authors: publication.authors,
    format: publication.format,
    cover: publication.coverUri,
    description: publication.description,
    publishedAt: publication.publishedAt,
    tags: publication.tags,
    chapters: [
      for (final chapter in jsonDecode(params['chapters'] ?? '[]') as List)
        CatalogChapter(
          key: chapter['key'] as String,
          title: chapter['title'] as String,
        ),
    ],
  );
}

CatalogBook? catalogBookFromPublication(Publication publication) {
  final remote = remoteBook(publication);
  if (remote != null) return remote;
  final acquisitions = publication.assets
      .where((asset) => asset.kind == PublicationAssetKind.remoteAcquisition)
      .toList();
  if (acquisitions.isEmpty) return null;
  final identity = publication.assets
      .where(
        (asset) =>
            asset.kind == PublicationAssetKind.importedSource &&
            asset.location.scheme == 'fbooks-source',
      )
      .firstOrNull
      ?.location;
  return CatalogBook(
    source: publication.source,
    key:
        (publication.source.kind == LibrarySourceKind.audiobookshelf ||
                publication.source.kind == LibrarySourceKind.kavita) &&
            identity != null
        ? identity.pathSegments.last
        : acquisitions.first.location.toString(),
    sourceKey:
        (publication.source.kind == LibrarySourceKind.audiobookshelf ||
                publication.source.kind == LibrarySourceKind.kavita) &&
            identity != null
        ? identity.pathSegments[1]
        : null,
    title: publication.title,
    series: publication.series,
    seriesNumber: publication.seriesNumber,
    authors: publication.authors,
    format: publication.format,
    description: publication.description,
    publishedAt: publication.publishedAt,
    tags: publication.tags,
    cover: publication.coverUri,
    acquisitions: [
      for (final asset in acquisitions)
        OpdsAcquisition(href: asset.location, mediaType: asset.mediaType),
    ],
  );
}
