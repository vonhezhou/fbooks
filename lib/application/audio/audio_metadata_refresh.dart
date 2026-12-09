import 'package:fbooks/domain/audio/audio_playback.dart';
import 'package:fbooks/application/audio/audio_metadata.dart';
import 'package:fbooks/application/library/publication_cover_store.dart';
import 'package:fbooks/application/managed_asset_store.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_repository.dart';

class AudioMetadataRefresh {
  const AudioMetadataRefresh({
    required this.publications,
    required this.reader,
    required this.tracks,
    required this.covers,
    required this.files,
    required this.transaction,
  });
  final PublicationRepository publications;
  final AudioMetadataReader reader;
  final AudioTrackRepository tracks;
  final PublicationCoverStore covers;
  final ManagedAssetStore files;
  final Future<void> Function(Future<void> Function()) transaction;

  Future<void> refresh(String id) async {
    final snapshot = await publications.findById(id);
    if (snapshot == null || snapshot.format != PublicationFormat.audio) return;
    final asset = snapshot.assets
        .where((a) => a.kind == PublicationAssetKind.managedFile)
        .firstOrNull;
    if (asset == null) return;
    final metadata = await reader.read(asset.location);
    final missingCover =
        snapshot.coverUri == null &&
        !snapshot.assets.any((a) => a.kind == PublicationAssetKind.coverImage);
    var payload = metadata.cover;
    if (missingCover && payload == null) {
      for (final track in await tracks.list(id)) {
        if (track.location == null || track.location == asset.location) {
          continue;
        }
        payload = (await reader.read(track.location!)).cover;
        if (payload != null) break;
      }
    }
    final needsCover = missingCover && payload != null;
    final patch = metadata.patch;
    final source = snapshot.withoutMetadataOverrides();
    final needsMetadata =
        snapshot.source.kind == LibrarySourceKind.local &&
        ((patch.title != null && patch.title != source.title) ||
            (patch.authors != null &&
                patch.authors!.join('\u0000') !=
                    source.authors.join('\u0000')) ||
            (patch.series != null && patch.series != source.series) ||
            (patch.seriesNumber != null &&
                patch.seriesNumber != source.seriesNumber));
    if (!needsCover && !needsMetadata) return;
    PublicationAsset? cover;
    var committed = false;
    try {
      if (needsCover) {
        cover = await covers.save(publication: snapshot, payload: payload);
      }
      await transaction(() async {
        final current = await publications.findById(id);
        if (current == null ||
            !current.assets.any(
              (a) => a.id == asset.id && a.location == asset.location,
            )) {
          throw StateError('Audiobook changed during metadata refresh');
        }
        var updated = needsMetadata ? patch.applyTo(current) : current;
        if (cover != null) {
          if (current.coverUri != null ||
              current.assets.any(
                (a) => a.kind == PublicationAssetKind.coverImage,
              )) {
            return;
          }
          updated = covers.replace(updated, cover);
        }
        await publications.save(updated);
        committed = true;
      });
    } finally {
      if (!committed && cover != null) await files.delete(cover.location);
    }
  }
}
