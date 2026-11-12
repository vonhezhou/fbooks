import 'dart:typed_data';
import 'dart:async';

import 'package:fbooks/application/library/local_publication_importer.dart';
import 'package:fbooks/application/library/publication_cover_store.dart';
import 'package:fbooks/application/library/publication_format_inspector.dart';
import 'package:fbooks/application/managed_asset_store.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/mansou/mansou_token_repository.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/publication/publication_repository.dart';
import 'package:logging/logging.dart';
import 'package:uuid/uuid.dart';

final _logger = Logger('mansou.import');

class MansouDownloadImporter {
  MansouDownloadImporter(
    this._publications,
    this._client,
    this._tokens,
    this._assets, {
    required this.inspector,
    required this.covers,
  });

  final PublicationRepository _publications;
  final MansouClient _client;
  final MansouTokenRepository _tokens;
  final ManagedAssetStore _assets;
  final PublicationFormatInspector inspector;
  final PublicationCoverStore covers;
  final _active = <Uri, Future<Publication>>{};

  Future<Publication> acquire({
    required LibrarySource source,
    required MansouDownload download,
    required PublicationFormat format,
    required MansouImportCancellation cancellation,
    void Function(double? fraction)? onProgress,
  }) async {
    final identity = download.identity(source);
    final active = _active[identity];
    if (active != null) return active;
    final operation = _acquire(
      source,
      download,
      format,
      cancellation,
      onProgress,
    );
    _active[identity] = operation;
    try {
      return await operation;
    } finally {
      _active.remove(identity);
    }
  }

  Future<Publication> _acquire(
    LibrarySource source,
    MansouDownload download,
    PublicationFormat format,
    MansouImportCancellation cancellation,
    void Function(double?)? onProgress,
  ) async {
    cancellation.check();
    final identity = download.identity(source);
    final existing = await _publications.findByAssetLocation(identity);
    if (existing?.assets.any((asset) => asset.kind.isReadableLocalFile) ==
        true) {
      return existing!;
    }
    final remote = download.exportUri(source, format);
    final token = await _tokens.load(source.id);
    cancellation.check();
    final response = await _client.export(
      source,
      download,
      format,
      token: token,
      cancellation: cancellation,
    );
    final iterator = StreamIterator(response.bytes);
    final id =
        existing?.id ??
        const Uuid().v5(Namespace.url.value, identity.toString());
    final assetId = const Uuid().v4();
    final extension = PublicationFormatDetector.extensionFor(format);
    final mediaType = PublicationFormatDetector.mediaTypeFor(format);
    final locations = <Uri>[];
    try {
      final location = await _assets.save(
        assetId: assetId,
        fileName: 'download.$extension',
        bytes: _bytes(
          iterator,
          response.contentLength,
          cancellation,
          onProgress,
        ),
      );
      locations.add(location);
      cancellation.check();
      var publication = Publication(
        id: id,
        source: source,
        title: download.title,
        authors: download.authors,
        format: format,
        description: existing?.description,
        coverUri: existing?.coverUri,
        publishedAt: existing?.publishedAt,
        tags: existing?.tags ?? const [],
        assets: [
          ...?existing?.assets,
          if (existing == null)
            PublicationAsset(
              id: const Uuid().v4(),
              publicationId: id,
              kind: PublicationAssetKind.importedSource,
              location: identity,
            ),
          PublicationAsset(
            id: const Uuid().v4(),
            publicationId: id,
            kind: PublicationAssetKind.remoteAcquisition,
            location: remote,
            mediaType: mediaType,
          ),
          PublicationAsset(
            id: assetId,
            publicationId: id,
            kind: PublicationAssetKind.managedFile,
            location: location,
            mediaType: mediaType,
          ),
        ],
      );
      final inspection = await inspector.inspect(
        format: format,
        location: location,
      );
      if (inspection?.metadata case final metadata?) {
        publication = metadata.applyTo(publication);
      }
      if (inspection?.cover case final cover?) {
        final asset = await covers.save(
          publication: publication,
          payload: cover,
        );
        locations.add(asset.location);
        publication = covers.replace(publication, asset);
      }
      cancellation.check();
      await _publications.save(publication);
      _logger.info('Mansou import completed: format=${format.name}.');
      return publication;
    } catch (error, stackTrace) {
      for (final location in locations.reversed) {
        try {
          await _assets.delete(location);
        } catch (cleanupError) {
          _logger.warning(
            'Mansou import cleanup failed: errorType=${cleanupError.runtimeType}.',
          );
        }
      }
      _logger.warning('Mansou import failed: errorType=${error.runtimeType}.');
      Error.throwWithStackTrace(error, stackTrace);
    } finally {
      await iterator.cancel();
    }
  }

  Stream<Uint8List> _bytes(
    StreamIterator<Uint8List> iterator,
    int? contentLength,
    MansouImportCancellation cancellation,
    void Function(double?)? onProgress,
  ) async* {
    var received = 0;
    while (await iterator.moveNext()) {
      final chunk = iterator.current;
      cancellation.check();
      received += chunk.length;
      final total = contentLength;
      onProgress?.call(
        total == null || total <= 0 ? null : (received / total).clamp(0, 1),
      );
      yield chunk;
    }
    cancellation.check();
    if (contentLength case final expected? when expected != received) {
      throw const FormatException('Incomplete Mansou export');
    }
    if (received == 0) throw const FormatException('Empty Mansou export');
  }
}
