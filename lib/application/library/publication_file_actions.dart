import 'package:fbooks/domain/audio/audio_playback.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_repository.dart';

enum PublicationExportKind { book, metadata }

enum PublicationShareOutcome { selected, cancelled, unknown }

class PreparedPublicationExport {
  PreparedPublicationExport({
    required this.location,
    required this.fileName,
    required this.mimeType,
    required this._release,
  });
  final Uri location;
  final String fileName;
  final String mimeType;
  final Future<void> Function(bool retain) _release;
  Future<void>? _released;
  // 原生分享选中目标时，接收方可能仍在读取。成功或未知结果保留到缓存到期。
  Future<void> release({bool retain = false}) => _released ??= _release(retain);
}

abstract interface class PublicationFileExporter {
  Future<PreparedPublicationExport> prepare(
    Publication publication,
    List<AudioTrack> tracks,
    PublicationExportKind kind,
  );
  Future<Uri> resolveForReveal(
    Publication publication,
    List<AudioTrack> tracks,
  );
}

abstract interface class PublicationFilePlatform {
  bool get canShareFiles;
  bool get canReveal;
  bool get canSaveCopy;
  Future<PublicationShareOutcome> share(
    PreparedPublicationExport file, {
    required double x,
    required double y,
    required double width,
    required double height,
  });
  Future<bool> saveCopy(PreparedPublicationExport file);
  Future<void> reveal(Uri location);
}

class PublicationFileActions {
  const PublicationFileActions({
    required this.publications,
    required this.tracks,
    required this.exporter,
  });
  final PublicationRepository publications;
  final AudioTrackRepository tracks;
  final PublicationFileExporter exporter;

  Future<Publication> _book(String id) async {
    final book = await publications.findById(id);
    if (book == null) throw StateError('Publication not found');
    return book;
  }

  Future<List<AudioTrack>> _tracks(Publication book) async =>
      book.format == PublicationFormat.audio ? tracks.list(book.id) : const [];
  Future<PreparedPublicationExport> prepare(
    String id,
    PublicationExportKind kind,
  ) async {
    final book = await _book(id);
    return exporter.prepare(
      book,
      kind == PublicationExportKind.metadata ? const [] : await _tracks(book),
      kind,
    );
  }

  Future<Uri> resolveForReveal(String id) async {
    final book = await _book(id);
    return exporter.resolveForReveal(book, await _tracks(book));
  }
}
