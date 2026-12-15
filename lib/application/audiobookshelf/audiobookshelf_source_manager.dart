import 'package:fbooks/application/audiobookshelf/audiobookshelf_sessions.dart';
import 'package:fbooks/application/audiobookshelf/audiobookshelf_client.dart';
import 'package:fbooks/application/mansou/mansou_token_repository.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/library/library_source_repository.dart';
import 'package:fbooks/domain/publication/publication_repository.dart';

class AudiobookshelfSourceAlreadyExists implements Exception {}

class AudiobookshelfSourceManager {
  const AudiobookshelfSourceManager(
    this.sources,
    this.tokens,
    this.publications, {
    this.sessions,
  });
  final AudiobookshelfSessions? sessions;
  final LibrarySourceRepository sources;
  final MansouTokenRepository tokens;
  final PublicationRepository publications;

  Future<LibrarySource> save(
    String endpoint,
    String token, {
    LibrarySource? previous,
    String? name,
    bool reportListening = false,
  }) async {
    final normalized = normalizeAudiobookshelfEndpoint(endpoint);
    if (token.trim().isEmpty) throw const FormatException('API token required');
    final source = LibrarySource(
      id: previous?.id ?? 'audiobookshelf:$normalized',
      kind: LibrarySourceKind.audiobookshelf,
      name: name?.trim().isNotEmpty == true ? name!.trim() : normalized.host,
      endpoint: normalized,
    );
    if ((await sources.listSources()).any(
      (item) =>
          item.kind == source.kind &&
          item.endpoint == normalized &&
          item.id != previous?.id,
    )) {
      throw AudiobookshelfSourceAlreadyExists();
    }
    final old = await tokens.load(source.id);
    await tokens.save(source.id, token.trim());
    try {
      await sources.save(source);
      try {
        await sessions?.configure(
          source,
          reportListening ? token.trim() : null,
        );
      } catch (_) {
        if (previous != null) {
          await sources.save(previous);
        } else {
          await sources.delete(source.id);
        }
        rethrow;
      }
    } catch (_) {
      await tokens.save(source.id, old);
      rethrow;
    }
    return source;
  }

  Future<void> remove(LibrarySource source) async {
    if ((await publications.listPublications()).any(
      (book) => book.source.id == source.id,
    )) {
      throw StateError('Source still has publications');
    }
    final old = await tokens.load(source.id);
    await tokens.save(source.id, null);
    try {
      await sessions?.configure(source, null);
      await sources.delete(source.id);
    } catch (_) {
      await tokens.save(source.id, old);
      rethrow;
    }
  }
}
