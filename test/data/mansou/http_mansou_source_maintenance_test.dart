import 'dart:convert';

import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/mansou/mansou_source_administration.dart';
import 'package:fbooks/application/mansou/mansou_source_maintenance.dart';
import 'package:fbooks/data/mansou/http_mansou_comic_subscriptions.dart';
import 'package:fbooks/data/mansou/http_mansou_source_maintenance.dart';
import 'package:fbooks/data/sources/http_mansou_catalog.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/app/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../../support/mansou_fakes.dart';

void main() {
  final source = LibrarySource(
    id: 'server',
    kind: LibrarySourceKind.mansou,
    name: 'Server',
    endpoint: Uri.parse('https://server.test/prefix/'),
  );
  final tokens = MemoryMansouTokens()..values['server'] = 'private-token';
  const candidate = MansouInstallableSource(
    reference: 'r:a#a.js',
    key: 'r:a',
    name: 'A',
    version: '2.0.0',
    subscription: 'Repo',
    variant: 'a.js',
  );
  http.Response json(Object value, [int status = 200]) => http.Response.bytes(
    utf8.encode(jsonEncode(value)),
    status,
    headers: {'content-type': 'application/json'},
  );
  HttpMansouSourceMaintenance api(http.Client network) {
    final transport = HttpMansouCatalog(network, tokens);
    return HttpMansouSourceMaintenance(
      transport,
      HttpMansouComicSubscriptions(transport),
    );
  }

  Map<String, Object?> subscription(
    String id, {
    bool comic = true,
    String name = 'Repo',
    String url = 'https://rules.test/index.json',
    bool enabled = true,
  }) => {
    'id': id,
    'name': name,
    'url': url,
    'enabled': enabled,
    comic ? 'sourceCount' : 'count': 1,
    if (comic) 'cdnBaseUrl': '',
  };

  test('可用源保留脚本变体身份，安装只提交返回身份并核验已加载版本', () async {
    final calls = <http.Request>[];
    final network = MockClient((request) async {
      calls.add(request);
      expect(request.headers['Authorization'], 'Bearer private-token');
      expect(request.followRedirects, isFalse);
      if (request.method == 'GET') {
        return json([
          {
            'key': 'r:a',
            'installId': 'r:a#a.js',
            'name': 'A',
            'version': '2.0.0',
            'subscriptionName': 'Repo',
            'fileName': 'a.js',
          },
          {
            'key': 'r:a',
            'installId': 'r:a#b.js',
            'name': 'A',
            'version': '2.0.0',
            'subscriptionName': 'Repo',
            'fileName': 'b.js',
          },
        ]);
      }
      expect(jsonDecode(request.body), {'source': 'r:a#b.js'});
      return json({
        'installed': {'key': 'r:a'},
        'loaded': {'key': 'r:a', 'version': '2.0.0'},
      });
    });
    addTearDown(network.close);
    final client = api(network);
    final rows = await client.available(source, MansouImportCancellation());
    expect(rows.map((r) => r.variant), ['a.js', 'b.js']);
    await client.install(source, rows.last, MansouImportCancellation());
    expect(calls.map((r) => r.url.path), [
      '/prefix/api/v1/sources/available',
      '/prefix/api/v1/sources/install',
    ]);
  });

  test('未确认的安装身份或版本不能报告成功', () async {
    final network = MockClient(
      (request) async => json({
        'installed': {'key': 'r:a'},
        'loaded': {'key': 'r:a', 'version': 'changed'},
      }),
    );
    addTearDown(network.close);
    await expectLater(
      api(network).install(source, candidate, MansouImportCancellation()),
      throwsFormatException,
    );
  });

  test('删除按漫画单项和小说2000项分组；部分失败重试不重放成功目标', () async {
    var failing = true;
    final calls = <List<String>>[];
    final network = MockClient((request) async {
      final ids = request.method == 'DELETE'
          ? [request.url.pathSegments.last]
          : ((jsonDecode(request.body) as Map)['ids'] as List).cast<String>();
      calls.add(ids);
      if (failing && (ids.contains('b') || ids.contains('n0'))) {
        return json({
          'error': {
            'code': 'DOWNLOAD_BUSY',
            'message': 'private password secret',
          },
        }, 409);
      }
      return request.method == 'DELETE'
          ? json({'ok': true})
          : json({'sources': []});
    });
    addTearDown(network.close);
    final service = MansouSourceMaintenance(api(network));
    final keys = [
      for (final id in ['a', 'b'])
        (kind: MansouManagedSourceKind.comic, id: id),
      for (var i = 0; i < 2001; i++)
        (kind: MansouManagedSourceKind.novel, id: 'n$i'),
    ];
    final first = await service.remove(source, [
      ...keys,
      keys.first,
    ], MansouImportCancellation());
    expect(calls.map((r) => r.length), [1, 1, 2000, 1]);
    expect(first.succeeded, {keys.first, keys.last});
    expect(first.failed.length, 2001);
    expect(
      first.failed.values.first,
      isA<MansouRequestException>().having(
        (e) => e.code,
        'code',
        'DOWNLOAD_BUSY',
      ),
    );
    expect(first.failed.values.first.toString(), isNot(contains('secret')));
    failing = false;
    final retried = await service.remove(
      source,
      first.failed.keys,
      MansouImportCancellation(),
    );
    expect(retried.failed, isEmpty);
    expect(calls.where((r) => r.contains('a')), hasLength(1));
    expect(calls.where((r) => r.contains('n2000')), hasLength(1));
  });

  test('取消在已删除组后停止，不发送后续目标或伪造成功', () async {
    final cancel = MansouImportCancellation();
    var calls = 0;
    final network = MockClient((r) async {
      calls++;
      cancel.isCancelled = true;
      return json({'ok': true});
    });
    addTearDown(network.close);
    await expectLater(
      MansouSourceMaintenance(api(network)).remove(source, [
        (kind: MansouManagedSourceKind.comic, id: 'a'),
        (kind: MansouManagedSourceKind.comic, id: 'b'),
      ], cancel),
      throwsA(isA<MansouImportCancelled>()),
    );
    expect(calls, 1);
  });

  test('小说JSON在本机校验，服务端导入数量和逐项拒绝原因类别保留', () async {
    var calls = 0;
    final network = MockClient((r) async {
      calls++;
      expect(jsonDecode(r.body), {
        'sources': [
          {'bookSourceName': 'A'},
        ],
      });
      return json({
        'importedCount': 1,
        'rejected': [
          {
            'name': 'Browser',
            'reason': '不支持浏览器规则 https://secret.test/?token=private',
          },
          {'name': 'Missing', 'reason': '缺少 ruleToc'},
        ],
      });
    });
    addTearDown(network.close);
    final client = api(network);
    for (final input in ['bad JSON', '12', '"plain"']) {
      await expectLater(
        client.importNovels(source, input, MansouImportCancellation()),
        throwsFormatException,
      );
    }
    expect(calls, 0);
    final result = await client.importNovels(
      source,
      '[{"bookSourceName":"A"}]',
      MansouImportCancellation(),
    );
    expect(result.imported, 1);
    expect(result.rejected.map((r) => r.reason), [
      MansouRuleRejection.browser,
      MansouRuleRejection.missingDownload,
    ]);
  });

  for (final kind in MansouManagedSourceKind.values) {
    test('${kind.name}订阅新增编辑刷新与删除使用精确路径、身份和内容', () async {
      final comic = kind == MansouManagedSourceKind.comic;
      final calls = <http.Request>[];
      var rows = <Map<String, Object?>>[];
      final network = MockClient((r) async {
        calls.add(r);
        if (r.method == 'DELETE') {
          rows = [];
        } else if (!r.url.path.endsWith('/refresh')) {
          final body = jsonDecode(r.body) as Map;
          expect(body['name'], 'Edited');
          expect(body['url'], 'https://rules.test/index.json');
          expect(body['enabled'], false);
          expect(body.containsKey('cdnBaseUrl'), comic);
          rows = [
            subscription(
              'target',
              comic: comic,
              name: 'Edited',
              enabled: false,
            ),
          ];
        }
        return json({'subscriptions': rows, 'sources': []});
      });
      addTearDown(network.close);
      final client = api(network);
      for (final id in [null, 'target']) {
        await client.saveSubscription(
          source,
          kind: kind,
          id: id,
          name: ' Edited ',
          url: 'https://rules.test/index.json',
          cdnBaseUrl: comic ? '' : 'not a used CDN',
          enabled: false,
          cancellation: MansouImportCancellation(),
        );
      }
      final target = MansouSubscription(
        kind: kind,
        id: 'target',
        name: 'Edited',
        enabled: true,
        count: 1,
        url: Uri.parse('https://rules.test/index.json'),
      );
      if (!comic) {
        await client.refreshSubscription(
          source,
          target,
          MansouImportCancellation(),
        );
      }
      await client.removeSubscription(
        source,
        target,
        MansouImportCancellation(),
      );
      final base = comic
          ? '/prefix/api/v1/source-repository'
          : '/prefix/api/v1/novels/subscriptions';
      expect(calls.map((r) => r.url.path), [
        base,
        '$base/target',
        if (!comic) '$base/target/refresh',
        '$base/target',
      ]);
    });
  }

  test('两类订阅列表保留漫画错误和小说内置组，拒绝删除内置组及无效URL', () async {
    var calls = 0;
    final network = MockClient((r) async {
      calls++;
      return json({
        'subscriptions': r.url.path.endsWith('source-repository')
            ? [subscription('comic')..['error'] = 'offline']
            : [
                {'id': 'local', 'name': 'Local', 'enabled': true, 'count': 1},
                subscription('novel', comic: false),
              ],
      });
    });
    addTearDown(network.close);
    final client = api(network);
    final rows = await client.subscriptions(source, MansouImportCancellation());
    expect(rows.length, 3);
    expect(rows.first.error, 'offline');
    expect(rows[1].editable, isFalse);
    await expectLater(
      client.removeSubscription(source, rows[1], MansouImportCancellation()),
      throwsFormatException,
    );
    for (final url in ['file:///tmp/x', 'https://user:password@rules.test/']) {
      await expectLater(
        client.saveSubscription(
          source,
          kind: MansouManagedSourceKind.comic,
          name: 'Name',
          url: url,
          cdnBaseUrl: '',
          enabled: true,
          cancellation: MansouImportCancellation(),
        ),
        throwsFormatException,
      );
    }
    expect(calls, 2);
  });

  test('删除未被确认时保留失败，不能把旧响应当成功', () async {
    final network = MockClient(
      (r) async => json({
        'sources': [
          {'id': 'n'},
        ],
      }),
    );
    addTearDown(network.close);
    await expectLater(
      api(network).remove(source, [
        (kind: MansouManagedSourceKind.novel, id: 'n'),
      ], MansouImportCancellation()),
      throwsFormatException,
    );
  });

  test('过大JSON在解析和网络前拒绝，巨大错误体不进入异常', () async {
    var calls = 0;
    final network = MockClient((r) async {
      calls++;
      return http.Response.bytes(List.filled(70000, 97), 503);
    });
    addTearDown(network.close);
    final client = api(network);
    await expectLater(
      client.importNovels(
        source,
        ' ' * (8 * 1024 * 1024 + 1),
        MansouImportCancellation(),
      ),
      throwsFormatException,
    );
    expect(calls, 0);
    await expectLater(
      client.available(source, MansouImportCancellation()),
      throwsA(
        isA<MansouRequestException>()
            .having((e) => e.statusCode, 'status', 503)
            .having((e) => e.code, 'code', isNull),
      ),
    );
    expect(calls, 1);
  });

  test('正式Provider在两种连接下继续复用各自凭据，不共用服务器状态', () async {
    final store = MemoryMansouTokens()
      ..values.addAll({'one': 'token-one', 'two': 'token-two'});
    final seen = <String>[];
    final network = MockClient((r) async {
      final id = r.url.pathSegments.first;
      seen.add(id);
      expect(r.headers['Authorization'], 'Bearer token-$id');
      return json([]);
    });
    final container = ProviderContainer(
      overrides: [
        mansouTokenRepositoryProvider.overrideWithValue(store),
        mansouHttpClientProvider.overrideWithValue(network),
      ],
    );
    addTearDown(() {
      container.dispose();
      network.close();
    });
    final client = container.read(mansouSourceMaintenanceClientProvider);
    for (final id in ['one', 'two']) {
      await client.available(
        LibrarySource(
          id: id,
          kind: LibrarySourceKind.mansou,
          name: id,
          endpoint: Uri.parse('https://server.test/$id/'),
        ),
        MansouImportCancellation(),
      );
    }
    expect(seen, ['one', 'two']);
  });
}
