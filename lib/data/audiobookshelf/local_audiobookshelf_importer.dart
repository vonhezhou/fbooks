import 'package:fbooks/application/audio/audio_metadata.dart';
import 'package:fbooks/application/library/publication_cover_store.dart';
import 'package:fbooks/application/library/publication_format_inspector.dart';
import 'package:fbooks/data/audio/embedded_audio_metadata_reader.dart';

import 'dart:typed_data';

import 'package:fbooks/application/audiobookshelf/audiobookshelf_client.dart';
import 'package:fbooks/application/managed_asset_store.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/sources/catalog_library.dart';
import 'package:fbooks/application/sources/source_catalog.dart';
import 'package:fbooks/data/audiobookshelf/http_audiobookshelf_client.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/domain/audio/audio_playback.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/publication/publication_repository.dart';
import 'package:uuid/uuid.dart';
import 'package:logging/logging.dart';

final _logger = Logger('audiobookshelf.import');

class LocalAudiobookshelfImporter implements AudiobookshelfImporter {
  LocalAudiobookshelfImporter({
    required this.client,
    required this.database,
    required this.publications,
    required this.tracks,
    required this.assets,
    required this.inspector,
    this.metadataReader,
    this.covers,
  });
  final HttpAudiobookshelfClient client;
  final LocalDatabase database;
  final PublicationRepository publications;
  final AudioTrackRepository tracks;
  final ManagedAssetStore assets;
  final AudioFileInspector inspector;
  final AudioMetadataReader? metadataReader;
  final PublicationCoverStore? covers;
  final _active = <Uri>{};

  @override
  Future<Publication> acquire(
    CatalogBook book,
    MansouImportCancellation cancellation, {
    void Function(double fraction)? onProgress,
  }) async {
    if (!_active.add(book.identity)) {
      throw StateError('Audiobook download in progress');
    }
    final staged = <Uri>[];
    try {
      final details = await client.details(book, cancellation);
      if (details.audioTracks.isEmpty) {
        throw const FormatException('No supported audio files');
      }
      final publication = await CatalogLibrary(publications).add(details);
      final oldTracks = await tracks.list(publication.id);
      final originalPrimary = publication.assets
          .where((asset) => asset.kind == PublicationAssetKind.managedFile)
          .firstOrNull;
      final prepared = <AudioTrack>[];
      for (var index = 0; index < details.audioTracks.length; index++) {
        cancellation.check();
        final remote = details.audioTracks[index];
        final id = index == 0
            ? '${publication.id}:primary-audio'
            : const Uuid().v5(
                Namespace.url.value,
                '${publication.id}:${remote.key}',
              );
        final assetId = const Uuid().v4();
        final response = await client.request(
          book.source,
          remote.acquisition.href,
          cancellation,
        );
        var received = 0;
        final location = await assets.save(
          assetId: assetId,
          fileName: remote.fileName,
          bytes: response.stream.timeout(const Duration(seconds: 30)).map((
            chunk,
          ) {
            cancellation.check();
            received += chunk.length;
            final fraction = response.contentLength == null
                ? 0.0
                : (received / response.contentLength!).clamp(0.0, 1.0);
            onProgress?.call((index + fraction) / details.audioTracks.length);
            return Uint8List.fromList(chunk);
          }),
        );
        staged.add(location);
        cancellation.check();
        if (response.contentLength != null &&
            received != response.contentLength) {
          throw const FormatException('Incomplete audio download');
        }
        final duration = await inspector.inspect(location);
        final revision = await inspector.revision(location);
        final old = oldTracks.where((track) => track.id == id).firstOrNull;
        if (old != null && old.revision != revision) {
          throw StateError('Remote audio changed. Existing clocks retained.');
        }
        if (prepared.any((track) => track.revision == revision) ||
            oldTracks.any(
              (track) => track.id != id && track.revision == revision,
            )) {
          throw const FormatException(
            'Repeated audio content with different track identities',
          );
        }
        prepared.add(
          AudioTrack(
            id: id,
            assetId: index == 0 ? assetId : id,
            publicationId: publication.id,
            title: remote.fileName,
            location: location,
            revision: revision,
            duration: duration,
            sourceLocation: remote.acquisition.href,
            isPrimary: index == 0,
          ),
        );
        onProgress?.call((index + 1) / details.audioTracks.length);
      }
      cancellation.check();
      if (oldTracks.any(
        (old) =>
            !old.isPrimary &&
            ['http', 'https'].contains(old.sourceLocation?.scheme) &&
            !prepared.any((track) => track.id == old.id),
      )) {
        throw StateError(
          'Remote track list changed. Existing audiobook retained.',
        );
      }
      final primary = prepared.first;
      PublicationAsset? cover;
      if (covers != null &&
          !publication.assets.any(
            (a) => a.kind == PublicationAssetKind.coverImage,
          )) {
        CoverPayload? payload;
        if (details.cover != null) {
          try {
            final response = await client.request(
              book.source,
              details.cover!,
              cancellation,
            );
            final builder = BytesBuilder();
            await for (final chunk in response.stream.timeout(
              const Duration(seconds: 30),
            )) {
              cancellation.check();
              if (builder.length + chunk.length > 8 * 1024 * 1024) {
                throw const FormatException('Audio cover too large');
              }
              builder.add(chunk);
            }
            payload = await validateAudioCover(builder.takeBytes());
          } on MansouImportCancelled {
            rethrow;
          } catch (_) {
            // 封面不是可读文件；取图失败仍可导入音频并使用内嵌封面。
          }
        }
        if (payload == null && metadataReader != null) {
          for (final track in prepared) {
            payload = (await metadataReader!.read(track.location!)).cover;
            if (payload != null) break;
          }
        }
        if (payload != null) {
          cancellation.check();
          cover = await covers!.save(
            publication: publication,
            payload: payload,
          );
          staged.add(cover.location);
        }
      }
      final result = Publication(
        id: publication.id,
        source: publication.source,
        title: details.title,
        series: details.series,
        seriesNumber: details.seriesNumber,
        authors: details.authors,
        format: PublicationFormat.audio,
        description: details.description,
        coverUri: details.cover,
        tags: details.tags,
        addedAt: publication.addedAt,
        assets: [
          ?cover,
          ...publication.assets.where(
            (a) => a.kind != PublicationAssetKind.managedFile,
          ),
          PublicationAsset(
            id: primary.assetId!,
            publicationId: publication.id,
            kind: PublicationAssetKind.managedFile,
            location: primary.location!,
            mediaType: details.audioTracks.first.acquisition.mediaType,
          ),
        ],
      );
      await database.transaction(() async {
        cancellation.check();
        final current = await publications.findById(publication.id);
        final currentTracks = await tracks.list(publication.id);
        final currentPrimary = current?.assets
            .where((asset) => asset.kind == PublicationAssetKind.managedFile)
            .firstOrNull;
        if (current == null ||
            currentPrimary?.id != originalPrimary?.id ||
            currentPrimary?.location != originalPrimary?.location ||
            currentTracks.length != oldTracks.length ||
            currentTracks.any(
              (track) => !oldTracks.any(
                (old) =>
                    old.id == track.id &&
                    old.location == track.location &&
                    old.revision == track.revision,
              ),
            )) {
          throw StateError('Audiobook changed during download');
        }
        await publications.save(result);
        await tracks.attachPrimary(primary);
        await tracks.add(
          prepared.skip(1).toList(),
          repairLocations: {
            for (final track in prepared.skip(1))
              track.id: oldTracks
                  .where((old) => old.id == track.id)
                  .firstOrNull
                  ?.location,
          },
        );
        cancellation.check();
      });
      // 提交成功后移除本次替换的旧资源，旧文件清理失败时保留已提交结果。
      final replaced = [
        ...publication.assets
            .where((a) => a.kind == PublicationAssetKind.managedFile)
            .map((a) => a.location),
        ...oldTracks
            .where(
              (old) =>
                  prepared.any((track) => track.id == old.id) && !old.isPrimary,
            )
            .map((t) => t.location)
            .whereType<Uri>(),
      ];
      staged.clear();
      for (final uri in replaced.toSet()) {
        try {
          await assets.delete(uri);
        } catch (error) {
          _logger.warning('Old audio asset cleanup failed', error.runtimeType);
        }
      }
      return (await publications.findById(result.id))!;
    } finally {
      _active.remove(book.identity);
      for (final uri in staged) {
        try {
          await assets.delete(uri);
        } catch (error) {
          _logger.warning(
            'Staged audio asset cleanup failed',
            error.runtimeType,
          );
        }
      }
    }
  }
}
