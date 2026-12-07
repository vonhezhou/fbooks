import 'dart:async';

import 'package:fbooks/application/library/local_publication_drop_importer.dart';
import 'package:fbooks/application/library/local_publication_importer.dart';
import 'package:fbooks/application/library/shared_publication_identity.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/publication/publication_repository.dart';

class SystemFileOpenRequest {
  const SystemFileOpenRequest({
    required this.id,
    required this.locations,
    this.persistent = false,
    this.sourceLocations = const {},
    this.openAfterImport = true,
    this.transferId,
  });

  final String id;
  final List<Uri> locations;
  final bool persistent;
  final Map<Uri, Uri> sourceLocations;
  final bool openAfterImport;
  final String? transferId;
}

abstract interface class SystemFileOpenSource {
  Stream<void> get changes;
  Future<List<SystemFileOpenRequest>> takePending();
  Future<void> finish(String id, {bool succeeded = true});
  Future<void> retryPending();
}

class EmptySystemFileOpenSource implements SystemFileOpenSource {
  const EmptySystemFileOpenSource();

  @override
  Stream<void> get changes => const Stream.empty();
  @override
  Future<List<SystemFileOpenRequest>> takePending() async => const [];
  @override
  Future<void> finish(String id, {bool succeeded = true}) async {}
  @override
  Future<void> retryPending() async {}
}

/// 各来源保持独立的确认与失败队列，前缀防止批次身份冲突。
class CompositeSystemFileOpenSource implements SystemFileOpenSource {
  CompositeSystemFileOpenSource(this.sources) {
    for (final source in sources.values) {
      _subscriptions.add(source.changes.listen((_) => _changes.add(null)));
    }
  }
  final Map<String, SystemFileOpenSource> sources;
  final _changes = StreamController<void>.broadcast(sync: true);
  final _subscriptions = <StreamSubscription<void>>[];
  @override
  Stream<void> get changes => _changes.stream;
  @override
  Future<List<SystemFileOpenRequest>> takePending() async {
    final requests = <SystemFileOpenRequest>[];
    Object? failure;
    for (final entry in sources.entries) {
      try {
        for (final request in await entry.value.takePending()) {
          requests.add(
            SystemFileOpenRequest(
              id: '${entry.key}:${request.id}',
              locations: request.locations,
              persistent: request.persistent,
              sourceLocations: request.sourceLocations,
              openAfterImport: request.openAfterImport,
              transferId: request.transferId,
            ),
          );
        }
      } catch (error) {
        failure = error;
      }
    }
    if (requests.isEmpty && failure != null) throw failure;
    return requests;
  }

  @override
  Future<void> finish(String id, {bool succeeded = true}) {
    final split = id.indexOf(':');
    final source = split < 0 ? null : sources[id.substring(0, split)];
    if (source == null) throw ArgumentError('Unknown import source');
    return source.finish(id.substring(split + 1), succeeded: succeeded);
  }

  @override
  Future<void> retryPending() async {
    Object? failure;
    for (final source in sources.values) {
      try {
        await source.retryPending();
      } catch (error) {
        failure = error;
      }
    }
    _changes.add(null);
    if (failure != null) throw failure;
  }

  Future<void> close() async {
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    await _changes.close();
  }
}

class SystemFileOpenResult {
  const SystemFileOpenResult({required this.summary, this.publication});

  final LocalPublicationImportResult summary;
  final Publication? publication;
}

class OpenSystemPublications {
  const OpenSystemPublications(
    this.importer,
    this.repository, {
    this.sharedIdentity,
  });

  final LocalPublicationDropImporter importer;
  final PublicationRepository repository;
  final SharedPublicationIdentity? sharedIdentity;

  Future<SystemFileOpenResult?> open(SystemFileOpenRequest request) async {
    final imported = <Publication>[];
    final duplicates = <LocalPublicationCandidate>[];
    final unsupported = <LocalPublicationCandidate>[];
    Publication? single;
    for (final location in request.locations) {
      if (location.scheme != 'file' || location.path.isEmpty) {
        throw const FormatException('System opening requires local files');
      }
      final identity = request.persistent
          ? await sharedIdentity?.identify(location)
          : null;
      final exact = await repository.findByAssetLocation(location);
      final existing =
          exact != null &&
              exact.assets.any(
                (asset) =>
                    asset.location == location &&
                    asset.kind != PublicationAssetKind.coverImage,
              )
          ? exact
          : await _findLocalIdentity(identity);
      if (existing != null &&
          existing.format != PublicationFormat.comicDirectory &&
          existing.assets.any(
            (asset) =>
                (asset.location == location || asset.location == identity) &&
                asset.kind != PublicationAssetKind.coverImage,
          )) {
        duplicates.add(
          LocalPublicationCandidate(
            fileName: location.pathSegments.last,
            location: location,
          ),
        );
        single = await _rememberIdentity(existing, identity);
        continue;
      }
      final result = await importer.import([
        LocalPublicationDrop(
          location: location,
          fromShare: request.persistent,
          sourceLocation: request.sourceLocations[location],
        ),
      ]);
      if (result == null) continue;
      imported.addAll(result.imported);
      duplicates.addAll(result.duplicates);
      unsupported.addAll(result.unsupported);
      single = result.imported.firstOrNull;
      if (single == null && result.duplicates.length == 1) {
        single = await repository.findByAssetLocation(
          result.duplicates.single.sourceLocation ??
              result.duplicates.single.location,
        );
      }
      if (single != null && result.imported.isNotEmpty) {
        single = await _rememberIdentity(single, identity);
      }
    }
    if (imported.isEmpty && duplicates.isEmpty && unsupported.isEmpty) {
      return null;
    }
    return SystemFileOpenResult(
      summary: LocalPublicationImportResult(
        imported: imported,
        duplicates: duplicates,
        unsupported: unsupported,
      ),
      publication: request.locations.length == 1 ? single : null,
    );
  }

  Future<Publication> _rememberIdentity(
    Publication publication,
    Uri? identity,
  ) async {
    if (identity == null ||
        publication.source.kind != LibrarySourceKind.local ||
        publication.assets.any((asset) => asset.location == identity)) {
      return publication;
    }
    final sourceMetadata = publication.withoutMetadataOverrides();
    final updated = Publication(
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
      lastReadAt: publication.lastReadAt,
      assets: [
        ...publication.assets,
        PublicationAsset(
          id: 'shared-content-${publication.id}',
          publicationId: publication.id,
          kind: PublicationAssetKind.importedSource,
          location: identity,
        ),
      ],
    );
    await repository.save(updated);
    return updated;
  }

  Future<Publication?> _findLocalIdentity(Uri? identity) async {
    if (identity == null) {
      return null;
    }
    final first = await repository.findByAssetLocation(identity);
    if (first == null || first.source.kind == LibrarySourceKind.local) {
      return first;
    }
    return (await repository.listPublications())
        .where(
          (book) =>
              book.source.kind == LibrarySourceKind.local &&
              book.assets.any((asset) => asset.location == identity),
        )
        .firstOrNull;
  }
}
