import 'package:fbooks/application/opds/opds_credentials.dart';
import 'package:fbooks/application/opds/opds_url_credentials.dart';
import 'package:fbooks/application/opds/opds_credentials_repository.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/library/library_source_repository.dart';
import 'package:fbooks/domain/publication/publication_repository.dart';
import 'package:uuid/uuid.dart';

class OpdsCatalogAlreadyExists implements Exception {}

class OpdsCatalogHasPublications implements Exception {}

class OpdsSourceManager {
  OpdsSourceManager(this._sources, this._credentials, this._publications);

  final LibrarySourceRepository _sources;
  final OpdsCredentialsRepository _credentials;
  final PublicationRepository _publications;

  Future<LibrarySource> save(
    LibrarySource source,
    OpdsCredentials? credentials, {
    bool creating = false,
  }) async {
    final sources = await _sources.listSources();
    final existing = sources.where((item) => item.id == source.id).firstOrNull;
    if (creating && existing != null) throw OpdsCatalogAlreadyExists();
    final previous = existing == null
        ? null
        : await _credentials.load(source.id);
    final detected = source.endpoint == null
        ? null
        : OpdsUrlCredentials.fromEndpoint(source.endpoint!);
    var url = detected == null
        ? credentials?.url ?? previous?.url
        : OpdsUrlCredentials.merge(detected.origin, [
            ?previous?.url,
            ?credentials?.url,
            detected,
          ]);
    if (url != null &&
        source.endpoint != null &&
        url.origin != source.endpoint!.origin) {
      url = OpdsUrlCredentials.merge(source.endpoint!.origin, [url]);
    }
    if (url != null) {
      final endpoint = url.conceal(source.endpoint!);
      source = LibrarySource(
        id: existing == null && source.id == 'opds:${source.endpoint}'
            ? 'opds:${const Uuid().v4()}'
            : source.id,
        kind: source.kind,
        name: source.name,
        endpoint: endpoint,
      );
      credentials = OpdsCredentials(
        username: credentials?.username ?? '',
        password: credentials?.password ?? '',
        url: url,
      );
    }
    if (previous?.migrationPreviousIds.isNotEmpty == true) {
      credentials = OpdsCredentials(
        username: credentials?.username ?? '',
        password: credentials?.password ?? '',
        url: credentials?.url ?? previous?.url,
        migrationPreviousIds: previous!.migrationPreviousIds,
      );
    }
    for (final item in sources) {
      if (item.kind != LibrarySourceKind.opds ||
          (!creating && item.id == source.id)) {
        continue;
      }
      if (item.id == source.id) throw OpdsCatalogAlreadyExists();
      if (OpdsUrlCredentials.displayEndpoint(item.endpoint) !=
          OpdsUrlCredentials.displayEndpoint(source.endpoint)) {
        continue;
      }
      // 不同账号可能共用同一脱敏地址；只在安全存储边界比较实际地址。
      final other = await _credentials.load(item.id);
      final existingEndpoint =
          other?.url?.reveal(item.endpoint!) ?? item.endpoint;
      final candidateEndpoint =
          credentials?.url?.reveal(source.endpoint!) ?? source.endpoint;
      if (existingEndpoint == candidateEndpoint) {
        throw OpdsCatalogAlreadyExists();
      }
    }
    final beforeWrite = existing == null
        ? await _credentials.load(source.id)
        : previous;
    await _writeCredentials(source.id, credentials);
    try {
      await _sources.save(source);
      return source;
    } catch (_) {
      // 数据库写入失败时恢复原凭据，保留可重试的配置。
      await _writeCredentials(source.id, beforeWrite);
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
