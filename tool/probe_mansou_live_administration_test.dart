// 仅供明确创建的两个一次性小说测试源使用；不访问安全存储或修改已有源。
import 'dart:convert';
import 'dart:io';

import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/mansou/mansou_source_administration.dart';
import 'package:fbooks/application/mansou/mansou_token_repository.dart';
import 'package:fbooks/data/mansou/http_mansou_source_administration.dart';
import 'package:fbooks/data/sources/http_mansou_catalog.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

class _NoTokens implements MansouTokenRepository {
  @override
  Future<String?> load(String sourceId) async => null;

  @override
  Future<void> save(String sourceId, String? token) =>
      throw UnsupportedError('This probe cannot change credentials');
}

void main() {
  test(
    'live novel administration confirms targets and preserves other sources',
    () async {
      final manifestPath = Platform.environment['FBOOKS_MANSOU_CONTRACT'];
      if (manifestPath == null) {
        throw StateError('Explicit temporary-source manifest required');
      }
      final manifest =
          jsonDecode(await File(manifestPath).readAsString()) as Map;
      final sources = (manifest['sources'] as List).cast<Map>();
      expect(sources, hasLength(2));
      for (final item in sources) {
        expect(item['name'], startsWith('Fbooks acceptance '));
        expect(item['id'], matches(r'^local:[0-9a-f]{16}$'));
      }
      final source = LibrarySource(
        id: 'fbooks-live-acceptance',
        kind: LibrarySourceKind.mansou,
        name: 'Dedicated temporary-source contract',
        endpoint: Uri.parse(manifest['endpoint'] as String),
      );
      final network = http.Client();
      addTearDown(network.close);
      final client = HttpMansouSourceAdministration(
        HttpMansouCatalog(network, _NoTokens()),
      );
      final keys = [
        for (final item in sources)
          (kind: MansouManagedSourceKind.novel, id: item['id'] as String),
      ];
      Future<List<MansouManagedSource>> read() =>
          client.list(source, MansouImportCancellation());
      final before = await read();
      for (var i = 0; i < keys.length; i++) {
        final item = before.singleWhere((item) => item.key == keys[i]);
        expect(item.name, sources[i]['name']);
        expect(item.enabled, isFalse);
        expect(item.favorite, isFalse);
      }
      Map<String, Object> others(List<MansouManagedSource> items) => {
        for (final item in items.where((item) => !keys.contains(item.key)))
          '${item.key.kind.name}:${item.key.id}': [item.enabled, item.favorite],
      };
      final unchanged = others(before);
      await client.setEnabled(source, keys, true, MansouImportCancellation());
      expect(
        (await read())
            .where((item) => keys.contains(item.key))
            .every((item) => item.enabled),
        isTrue,
      );
      await client.setFavorite(
        source,
        keys.first,
        true,
        MansouImportCancellation(),
      );
      expect(
        (await read()).singleWhere((item) => item.key == keys.first).favorite,
        isTrue,
      );
      final missing = (
        kind: MansouManagedSourceKind.novel,
        id: 'fbooks-missing-${manifest['nonce']}',
      );
      final missingError = isA<MansouRequestException>().having(
        (error) => error.statusCode,
        'statusCode',
        404,
      );
      await expectLater(
        client.setEnabled(source, [missing], false, MansouImportCancellation()),
        throwsA(missingError),
      );
      await expectLater(
        client.setFavorite(source, missing, true, MansouImportCancellation()),
        throwsA(missingError),
      );
      await expectLater(
        client.setEnabled(
          source,
          [keys.first, missing],
          false,
          MansouImportCancellation(),
        ),
        throwsA(missingError),
      );
      expect(
        (await read()).singleWhere((item) => item.key == keys.first).enabled,
        isTrue,
      );
      await client.setEnabled(
        source,
        [keys.first],
        false,
        MansouImportCancellation(),
      );
      await client.setEnabled(source, keys, false, MansouImportCancellation());
      await client.setFavorite(
        source,
        keys.first,
        false,
        MansouImportCancellation(),
      );
      final after = await read();
      expect(others(after), unchanged);
      expect(
        after
            .where((item) => keys.contains(item.key))
            .every((item) => !item.enabled && !item.favorite),
        isTrue,
      );
    },
  );
}
