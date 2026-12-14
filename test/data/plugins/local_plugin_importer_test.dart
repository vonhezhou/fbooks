import 'dart:async';
import 'dart:io';
import 'dart:convert';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:fbooks/application/managed_asset_store.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/plugins/plugin_source_manager.dart';
import 'package:fbooks/application/sources/catalog_library.dart';
import 'package:fbooks/application/sources/source_catalog.dart';
import 'package:fbooks/data/plugins/http_plugin_catalog.dart';
import 'package:fbooks/data/plugins/local_plugin_importer.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/data/persistence/drift_library_source_repository.dart';
import 'package:fbooks/data/persistence/drift_publication_repository.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../../support/source_plugin_fixture.dart';
import '../../support/mansou_fakes.dart';

class _Files implements ManagedAssetStore {
  _Files(this.root);
  final Directory root;
  @override
  Future<Uri> save({
    required String assetId,
    required String fileName,
    required Stream<Uint8List> bytes,
  }) async {
    final file = File('${root.path}/$assetId-$fileName');
    final sink = file.openWrite();
    try {
      await for (final chunk in bytes) {
        sink.add(chunk);
      }
      await sink.close();
      return file.uri;
    } catch (_) {
      await sink.close();
      if (await file.exists()) await file.delete();
      rethrow;
    }
  }

  @override
  Future<void> delete(Uri uri) => File.fromUri(uri).delete();
}

void main() {
  final source = pluginSource();
  late LocalDatabase db;
  late DriftLibrarySourceRepository sources;
  late DriftPublicationRepository books;
  late Directory root;
  late MemoryMansouTokens tokens;
  setUp(() async {
    db = LocalDatabase.forTesting(NativeDatabase.memory());
    sources = DriftLibrarySourceRepository(db);
    books = DriftPublicationRepository(db);
    root = await Directory.systemTemp.createTemp('fbooks-plugin-test-');
    await sources.save(source);
    tokens = MemoryMansouTokens()
      ..values[pluginCredentialKey(source)] = 'fixture';
  });
  tearDown(() async {
    await db.close();
    await root.delete(recursive: true);
  });
  test('下载后只持久作品身份，重复导入保留同书，远端离线仍可读取原件', () async {
    var fileCalls = 0;
    final client = MockClient((request) async {
      if (request.url.path == '/book') {
        return http.Response(jsonEncode(pluginEntry()), 200);
      }
      if (request.url.path == '/files/b1.txt') {
        fileCalls++;
        return http.Response('Owned text chapter.', 200);
      }
      return http.Response(
        jsonEncode({
          'items': [pluginEntry()],
        }),
        200,
      );
    });
    final catalog = HttpPluginCatalog(client, tokens, sources.listSources);
    final importer = LocalPluginImporter(catalog, db, books, _Files(root));
    final book =
        (await catalog
                .search(
                  CatalogSearchRequest(source: source, keyword: ''),
                  MansouImportCancellation(),
                )
                .single)
            .books
            .single;
    await CatalogLibrary(
      books,
      sources: sources,
      transaction: (action) => db.transaction(action),
    ).add(book);
    final publication = await importer.acquire(
      book,
      MansouImportCancellation(),
    );
    final location = publication.assets
        .singleWhere((a) => a.kind == PublicationAssetKind.managedFile)
        .location;
    expect(await File.fromUri(location).readAsString(), 'Owned text chapter.');
    expect(
      publication.assets.any(
        (a) => ['https', 'http'].contains(a.location.scheme),
      ),
      isFalse,
    );
    expect(
      (await importer.acquire(book, MansouImportCancellation())).id,
      publication.id,
    );
    expect(fileCalls, 1);
    client.close();
    expect(await File.fromUri(location).readAsString(), 'Owned text chapter.');
    expect(
      (await books.findById(publication.id))!.source.pluginManifest,
      source.pluginManifest,
    );
  });
  test('取消或传输错误不发布文件，元数据保留且可重试', () async {
    var fail = true;
    final token = MansouImportCancellation();
    final client = MockClient((request) async {
      if (request.url.path == '/book') {
        return http.Response(jsonEncode(pluginEntry()), 200);
      }
      if (request.url.path == '/files/b1.txt') {
        if (fail) return http.Response('failed', 500);
        return http.Response('Recovered.', 200);
      }
      return http.Response(
        jsonEncode({
          'items': [pluginEntry()],
        }),
        200,
      );
    });
    addTearDown(client.close);
    final catalog = HttpPluginCatalog(client, tokens, sources.listSources);
    final importer = LocalPluginImporter(catalog, db, books, _Files(root));
    final book =
        (await catalog
                .search(
                  CatalogSearchRequest(source: source, keyword: ''),
                  MansouImportCancellation(),
                )
                .single)
            .books
            .single;
    final metadata = await CatalogLibrary(books).add(book);
    await expectLater(
      importer.acquire(book, token),
      throwsA(isA<PluginRequestException>()),
    );
    expect(await root.list().toList(), isEmpty);
    expect(
      (await books.findById(metadata.id))!.assets
          .any((a) => a.kind.isReadableLocalFile),
      isFalse,
    );
    fail = false;
    final cancelled = MansouImportCancellation()..isCancelled = true;
    await expectLater(
      importer.acquire(book, cancelled),
      throwsA(isA<MansouImportCancelled>()),
    );
    expect(
      (await importer.acquire(book, MansouImportCancellation())).id,
      metadata.id,
    );
  });
  test('传输期间连接更新，拒绝迟到文件；旧书籍对象保存不覆盖新插件配置', () async {
    final updated = pluginSource(version: 2);
    final client = MockClient((request) async {
      if (request.url.path == '/book') {
        return http.Response(jsonEncode(pluginEntry()), 200);
      }
      if (request.url.path == '/files/b1.txt') {
        await sources.save(updated);
        return http.Response('Late.', 200);
      }
      return http.Response(
        jsonEncode({
          'items': [pluginEntry()],
        }),
        200,
      );
    });
    addTearDown(client.close);
    final catalog = HttpPluginCatalog(client, tokens, sources.listSources);
    final importer = LocalPluginImporter(catalog, db, books, _Files(root));
    final book =
        (await catalog
                .search(
                  CatalogSearchRequest(source: source, keyword: ''),
                  MansouImportCancellation(),
                )
                .single)
            .books
            .single;
    final metadata = await CatalogLibrary(books).add(book);
    await expectLater(
      importer.acquire(book, MansouImportCancellation()),
      throwsStateError,
    );
    expect(await root.list().toList(), isEmpty);
    await books.save(metadata);
    expect(
      (await sources.listSources()).single.pluginManifest,
      updated.pluginManifest,
    );
  });
}
