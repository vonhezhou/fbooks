import 'package:fbooks/domain/audio/audio_playback.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/publication/publication_repository.dart';

class AudioPublicationTracks {
  const AudioPublicationTracks({
    required this.publications,
    required this.tracks,
    required this.inspector,
  });
  final PublicationRepository publications;
  final AudioTrackRepository tracks;
  final AudioFileInspector inspector;

  Future<AudioTrack> prepare(
    String publicationId, {
    bool restart = false,
  }) async {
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
    final duration = await inspector.inspect(asset.location);
    final revision = await inspector.revision(asset.location);
    return tracks.attachPrimary(
      AudioTrack(
        id: '$publicationId:primary-audio',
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
