import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/mansou/mansou_token_repository.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/library/library_source_repository.dart';
import 'package:fbooks/domain/publication/publication_repository.dart';

class MansouSourceAlreadyExists implements Exception {}

class MansouSourceHasPublications implements Exception {}

class MansouSourceManager {
  MansouSourceManager(this._sources, this._tokens, this._publications);

  final LibrarySourceRepository _sources;
  final MansouTokenRepository _tokens;
  final PublicationRepository _publications;

  Future<LibrarySource> save(
    String endpoint,
    String token, {
    LibrarySource? previous,
    String? name,
  }) async {
    final normalized = normalizeMansouEndpoint(endpoint);
    final nameText = name?.trim() ?? previous?.name ?? '';
    final usesHostName =
        previous != null &&
        previous.name == previous.endpoint?.host &&
        nameText == previous.name;
    final source = LibrarySource(
      id: previous?.id ?? 'mansou:$normalized',
      kind: LibrarySourceKind.mansou,
      name: nameText.isEmpty || usesHostName ? normalized.host : nameText,
      endpoint: normalized,
    );
    final sources = await _sources.listSources();
    if (sources.any(
      (item) =>
          item.kind == LibrarySourceKind.mansou &&
          (item.id == source.id || item.endpoint == normalized) &&
          (previous == null || item.id != previous.id),
    )) {
      throw MansouSourceAlreadyExists();
    }
    final oldToken = await _tokens.load(source.id);
    await _tokens.save(source.id, token.trim().isEmpty ? null : token.trim());
    try {
      await _sources.save(source);
    } catch (_) {
      await _tokens.save(source.id, oldToken);
      rethrow;
    }
    return source;
  }

  Future<void> remove(LibrarySource source) async {
    if ((await _publications.listPublications()).any(
      (item) => item.source.id == source.id,
    )) {
      throw MansouSourceHasPublications();
    }
    final token = await _tokens.load(source.id);
    await _tokens.save(source.id, null);
    try {
      await _sources.delete(source.id);
    } catch (_) {
      await _tokens.save(source.id, token);
      rethrow;
    }
  }
}
