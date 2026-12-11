import 'package:fbooks/application/kavita/kavita_credentials.dart';
import 'package:fbooks/application/kavita/kavita_client.dart';
import 'package:fbooks/application/mansou/mansou_token_repository.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/library/library_source_repository.dart';
import 'package:fbooks/domain/publication/publication_repository.dart';

class KavitaSourceAlreadyExists implements Exception {}

class KavitaSourceManager {
  const KavitaSourceManager(this.sources, this.tokens, this.publications);
  final LibrarySourceRepository sources;
  final MansouTokenRepository tokens;
  final PublicationRepository publications;

  Future<LibrarySource> save(
    String endpoint,
    String token, {
    LibrarySource? previous,
    String? name,
  }) async {
    final normalized = normalizeKavitaEndpoint(endpoint);
    if (token.trim().isEmpty || token.contains('\r') || token.contains('\n')) {
      throw const FormatException('Auth Key required');
    }
    final source = LibrarySource(
      id: previous?.id ?? 'kavita:$normalized',
      kind: LibrarySourceKind.kavita,
      name: name?.trim().isNotEmpty == true ? name!.trim() : normalized.host,
      endpoint: normalized,
    );
    if ((await sources.listSources()).any(
      (item) =>
          item.kind == source.kind &&
          item.endpoint == normalized &&
          item.id != previous?.id,
    )) {
      throw KavitaSourceAlreadyExists();
    }
    final old = await tokens.load(source.id);
    await tokens.save(source.id, bindKavitaToken(source, token.trim()));
    try {
      await sources.save(source);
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
      await sources.delete(source.id);
    } catch (_) {
      await tokens.save(source.id, old);
      rethrow;
    }
  }
}
