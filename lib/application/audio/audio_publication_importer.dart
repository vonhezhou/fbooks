import 'package:fbooks/application/audio/audio_metadata.dart';
import 'package:fbooks/domain/audio/audio_playback.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/publication/publication_repository.dart';
import 'package:uuid/uuid.dart';

// 调用者持有本轮暂存文件；此处只原子提交书籍、封面与音轨关系。
class AudioPublicationImporter {
  const AudioPublicationImporter({
    required this.publications,
    required this.tracks,
    required this.inspector,
    required this.transaction,
  });
  final PublicationRepository publications;
  final AudioTrackRepository tracks;
  final AudioFileInspector inspector;
  final Future<void> Function(Future<void> Function()) transaction;

  Future<({Publication publication, bool duplicate})> store(
    Publication staged,
    AudioPublicationInspection inspection, {
    bool groupByMetadata = true,
  }) async {
    final primary = staged.assets.firstWhere(
      (asset) => asset.kind == PublicationAssetKind.managedFile,
    );
    final revision = await inspector.revision(primary.location);
    late Publication result;
    var duplicate = false;
    await transaction(() async {
      final identity = groupByMetadata ? inspection.audio.bookIdentity : null;
      final existing = identity == null
          ? null
          : await publications.findByAssetLocation(identity);
      if (existing != null &&
          (existing.format != PublicationFormat.audio ||
              existing.source.id != staged.source.id)) {
        throw StateError('Conflicting audiobook identity');
      }
      final book = existing ?? staged;
      final currentTracks = await tracks.list(book.id);
      duplicate = currentTracks.any((track) => track.revision == revision);
      final hasCover = book.assets.any(
        (a) => a.kind == PublicationAssetKind.coverImage,
      );
      final assets = [
        ...book.assets,
        if (existing != null)
          ...staged.assets
              .where(
                (a) =>
                    a.kind != PublicationAssetKind.managedFile &&
                        a.kind != PublicationAssetKind.coverImage ||
                    !hasCover && a.kind == PublicationAssetKind.coverImage,
              )
              .map(
                (a) => PublicationAsset(
                  id: a.id,
                  publicationId: book.id,
                  kind: a.kind,
                  location: a.location,
                  mediaType: a.mediaType,
                ),
              ),
        if (identity != null && existing == null)
          PublicationAsset(
            id: '${book.id}:audio-book',
            publicationId: book.id,
            kind: PublicationAssetKind.importedSource,
            location: identity,
          ),
      ];
      final source = book.withoutMetadataOverrides();
      result = Publication(
        id: book.id,
        source: book.source,
        title: source.title,
        authors: source.authors,
        format: book.format,
        description: source.description,
        coverUri: book.coverUri,
        publishedAt: source.publishedAt,
        tags: source.tags,
        publisher: source.publisher,
        language: source.language,
        identifier: source.identifier,
        series: source.series,
        seriesNumber: source.seriesNumber,
        assets: assets,
        addedAt: book.addedAt,
        lastReadAt: book.lastReadAt,
        userMetadata: book.userMetadata,
      );
      await publications.save(result);
      if (!duplicate) {
        final metadata = inspection.audio;
        final order = metadata.trackNumber == null
            ? null
            : ((metadata.discNumber ?? 1) - 1) * 100000 + metadata.trackNumber!;
        final track = AudioTrack(
          id: existing == null ? '${book.id}:primary-audio' : const Uuid().v4(),
          assetId: existing == null ? primary.id : null,
          publicationId: book.id,
          title: metadata.title ?? staged.title,
          location: primary.location,
          revision: revision,
          duration: inspection.duration,
          isPrimary: existing == null,
          order: order,
          sourceLocation: staged.assets
              .where(
                (a) =>
                    a.kind == PublicationAssetKind.importedSource ||
                    a.kind == PublicationAssetKind.remoteAcquisition,
              )
              .firstOrNull
              ?.location,
        );
        if (existing == null) {
          await tracks.attachPrimary(track);
        } else {
          await tracks.add([track]);
        }
      }
      result = (await publications.findById(result.id))!;
    });
    return (publication: result, duplicate: duplicate);
  }
}
