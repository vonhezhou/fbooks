import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:fbooks/application/mansou/mansou_token_repository.dart';
import 'package:fbooks/application/plugins/source_plugin.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/library/library_source_repository.dart';
import 'package:fbooks/domain/publication/publication_repository.dart';
import 'package:uuid/uuid.dart';

/// 凭据同时绑定连接、插件版本定义和端点，更新配置不沿用未知目标的认证。
String pluginCredentialKey(LibrarySource source) =>
    'fbooks.plugin.${sha256.convert(utf8.encode(jsonEncode([source.id, source.endpoint.toString(), source.pluginManifest])))}';

class PluginSourceManager {
  PluginSourceManager(
    this.sources,
    this.tokens,
    this.publications,
    this.transaction,
  );
  final LibrarySourceRepository sources;
  final MansouTokenRepository tokens;
  final PublicationRepository publications;
  final Future<void> Function(Future<void> Function()) transaction;
  Future<void> _pending = Future.value();

  Future<T> _serial<T>(Future<T> Function() action) {
    final next = _pending.then((_) => action());
    _pending = next.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return next;
  }

  Future<LibrarySource> save({
    required String definition,
    required String endpoint,
    required String token,
    LibrarySource? previous,
    String? name,
  }) => _serial(() async {
    final plugin = SourcePlugin.parse(definition);
    final uri = plugin.endpoint(endpoint);
    if (token.length > 4096 ||
        token.contains(RegExp(r'[\x00-\x20\x7f]')) ||
        (plugin.bearer && token.isEmpty)) {
      throw const FormatException('Invalid plugin credential');
    }
    if (previous != null) {
      final old = SourcePlugin.parse(previous.pluginManifest!);
      if (previous.kind != LibrarySourceKind.plugin ||
          plugin.id != old.id ||
          plugin.version < old.version ||
          (plugin.version == old.version && plugin.json != old.json)) {
        throw const FormatException('Incompatible plugin update');
      }
      if (uri != previous.endpoint) {
        throw const FormatException(
          'Create a new connection for another endpoint',
        );
      }
    }
    final source = LibrarySource(
      id: previous?.id ?? 'plugin:${const Uuid().v4()}',
      kind: LibrarySourceKind.plugin,
      name: name?.trim().isNotEmpty == true ? name!.trim() : plugin.name,
      endpoint: uri,
      pluginManifest: plugin.json,
    );
    final key = pluginCredentialKey(source);
    final oldToken = await tokens.load(key);
    final previousKey = previous == null ? null : pluginCredentialKey(previous);
    final previousToken = previousKey == null || previousKey == key
        ? null
        : await tokens.load(previousKey);
    await tokens.save(key, plugin.bearer ? token : null);
    try {
      if (previousKey != null && previousKey != key) {
        await tokens.save(previousKey, null);
      }
      await transaction(() async {
        if (previous != null) {
          final current = (await sources.listSources())
              .where((s) => s.id == previous.id)
              .firstOrNull;
          if (current?.endpoint != previous.endpoint ||
              current?.pluginManifest != previous.pluginManifest) {
            throw StateError('Plugin connection changed');
          }
        }
        await sources.save(source);
      });
    } catch (_) {
      await tokens.save(key, oldToken);
      if (previousKey != null && previousKey != key) {
        await tokens.save(previousKey, previousToken);
      }
      rethrow;
    }
    return source;
  });

  Future<void> remove(LibrarySource source) => _serial(() async {
    final key = pluginCredentialKey(source);
    final token = await tokens.load(key);
    await tokens.save(key, null);
    try {
      await transaction(() async {
        final current = (await sources.listSources())
            .where((s) => s.id == source.id)
            .firstOrNull;
        if (current?.pluginManifest != source.pluginManifest ||
            current?.endpoint != source.endpoint) {
          throw StateError('Plugin connection changed');
        }
        if ((await publications.listPublications()).any(
          (p) => p.source.id == source.id,
        )) {
          throw StateError('Source still has publications');
        }
        await sources.delete(source.id);
      });
    } catch (_) {
      await tokens.save(key, token);
      rethrow;
    }
  });
}
