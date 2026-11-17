import 'package:fbooks/application/library/publication_format_inspector.dart';
import 'package:fbooks/domain/audio/audio_playback.dart';
import 'package:fbooks/domain/publication/publication.dart';

class AudioPublicationInspector implements PublicationFormatInspector {
  const AudioPublicationInspector(this.inspector);
  final AudioFileInspector inspector;
  @override
  bool supports(PublicationFormat format) => format == PublicationFormat.audio;
  @override
  Future<PublicationInspection?> inspect({
    required PublicationFormat format,
    required Uri location,
  }) async {
    if (!supports(format)) return null;
    await inspector.inspect(location);
    return const PublicationInspection();
  }
}
