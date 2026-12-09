import 'package:fbooks/application/library/publication_format_inspector.dart';

class AudioMetadata {
  const AudioMetadata({
    this.title,
    this.album,
    this.authors = const [],
    this.series,
    this.seriesNumber,
    this.trackNumber,
    this.discNumber,
    this.cover,
  });
  final String? title;
  final String? album;
  final List<String> authors;
  final String? series;
  final String? seriesNumber;
  final int? trackNumber;
  final int? discNumber;
  final CoverPayload? cover;

  // 专辑与作者均明确才自动归书，系列内各卷仍使用独立专辑身份。
  Uri? get bookIdentity => album == null || authors.isEmpty
      ? null
      : Uri(
          scheme: 'fbooks-audiobook',
          pathSegments: [series ?? '', seriesNumber ?? '', album!, ...authors],
        );
  PublicationMetadataPatch get patch => PublicationMetadataPatch(
    title: album ?? title,
    authors: authors.isEmpty ? null : authors,
    series: series,
    seriesNumber: seriesNumber,
  );
}

abstract interface class AudioMetadataReader {
  Future<AudioMetadata> read(Uri location);
}

class AudioPublicationInspection extends PublicationInspection {
  AudioPublicationInspection({required this.audio, required this.duration})
    : super(metadata: audio.patch, cover: audio.cover);
  final AudioMetadata audio;
  final Duration duration;
}
