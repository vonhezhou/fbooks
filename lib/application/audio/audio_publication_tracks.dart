import 'package:fbooks/domain/audio/audio_playback.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/publication/publication_repository.dart';

class AudioPublicationTracks {
  const AudioPublicationTracks({
    required this.publications,
    required this.tracks,
    required this.inspector,
    this.refreshMetadata,
  });
  final PublicationRepository publications;
  final AudioTrackRepository tracks;
  final AudioFileInspector inspector;
  final Future<void> Function(String)? refreshMetadata;

  Future<AudioTrack> prepare(
    String publicationId, {
    bool restart = false,
  }) async {
    await refreshMetadata?.call(publicationId);
    final book = await publications.findById(publicationId);
    if (book == null || book.format != PublicationFormat.audio) {
      throw StateError('Audio publication unavailable');
    }
    final asset = book.assets
        .where((asset) => asset.kind.isReadableLocalFile)
        .firstOrNull;
    if (asset == null || asset.location.scheme != 'file') {
      throw StateError('Audio file missing');
    }
    final existingPrimary = (await tracks.list(publicationId))
        .where((track) => track.isPrimary)
        .firstOrNull;
    final duration = await inspector.inspect(asset.location);
    final revision = await inspector.revision(asset.location);
    if (restart && !await inspector.supportsSeeking(asset.location)) {
      final primary = (await tracks.list(publicationId))
          .where((track) => track.isPrimary)
          .firstOrNull;
      // 同内容的从头播放保留历史位置；替换内容仍可显式建立新修订。
      if (primary?.revision == revision) restart = false;
    }
    return tracks.attachPrimary(
      AudioTrack(
        id: existingPrimary?.id ?? '$publicationId:primary-audio',
        assetId: asset.id,
        publicationId: publicationId,
        title: book.title,
        location: asset.location,
        revision: revision,
        duration: duration,
        isPrimary: true,
        sourceLocation: book.assets
            .where(
              (asset) =>
                  asset.kind == PublicationAssetKind.importedSource ||
                  asset.kind == PublicationAssetKind.remoteAcquisition,
            )
            .firstOrNull
            ?.location,
      ),
      restart: restart,
    );
  }
}
