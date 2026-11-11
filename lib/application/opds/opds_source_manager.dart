import 'package:fbooks/application/opds/opds_credentials.dart';
import 'package:fbooks/application/opds/opds_credentials_repository.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/library/library_source_repository.dart';
import 'package:fbooks/domain/publication/publication_repository.dart';

class OpdsCatalogAlreadyExists implements Exception {}

class OpdsCatalogHasPublications implements Exception {}

class OpdsSourceManager {
  OpdsSourceManager(this._sources, this._credentials, this._publications);

  final LibrarySourceRepository _sources;
  final OpdsCredentialsRepository _credentials;
  final PublicationRepository _publications;

  Future<void> save(
    LibrarySource source,
    OpdsCredentials? credentials, {
    bool creating = false,
  }) async {
    final sources = await _sources.listSources();
    final duplicate = sources.any(
      (item) =>
          item.kind == LibrarySourceKind.opds &&
          (item.id == source.id || item.endpoint == source.endpoint) &&
          (creating || item.id != source.id),
    );
    if (duplicate) throw OpdsCatalogAlreadyExists();
    final previous = await _credentials.load(source.id);
    await _writeCredentials(source.id, credentials);
    try {
      await _sources.save(source);
    } catch (_) {
      // 数据库写入失败时恢复原凭据，保留可重试的配置。
      await _writeCredentials(source.id, previous);
      rethrow;
    }
  }

  Future<void> remove(LibrarySource source) async {
    final publications = await _publications.listPublications();
    if (publications.any((item) => item.source.id == source.id)) {
      throw OpdsCatalogHasPublications();
    }
    final previous = await _credentials.load(source.id);
    await _credentials.delete(source.id);
    try {
      await _sources.delete(source.id);
    } catch (_) {
      await _writeCredentials(source.id, previous);
      rethrow;
    }
  }

  Future<void> _writeCredentials(String id, OpdsCredentials? credentials) =>
      credentials == null
      ? _credentials.delete(id)
      : _credentials.save(id, credentials);
}
