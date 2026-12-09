import 'package:fbooks/application/audio/audio_metadata.dart';
import 'package:fbooks/application/library/publication_format_inspector.dart';
import 'package:fbooks/domain/audio/audio_playback.dart';
import 'package:fbooks/domain/publication/publication.dart';

class AudioPublicationInspector implements PublicationFormatInspector {
  const AudioPublicationInspector(this.inspector, {this.metadataReader});
  final AudioMetadataReader? metadataReader;
  final AudioFileInspector inspector;
  @override
  bool supports(PublicationFormat format) => format == PublicationFormat.audio;
  @override
  Future<PublicationInspection?> inspect({
    required PublicationFormat format,
    required Uri location,
  }) async {
    if (!supports(format)) return null;
    final duration = await inspector.inspect(location);
    final metadata =
        await metadataReader?.read(location) ?? const AudioMetadata();
    return AudioPublicationInspection(audio: metadata, duration: duration);
  }
}
