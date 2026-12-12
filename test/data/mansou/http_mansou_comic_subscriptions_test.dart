import 'dart:async';
import 'dart:convert';

import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/mansou/mansou_comic_subscriptions.dart';
import 'package:fbooks/data/mansou/http_mansou_comic_subscriptions.dart';
import 'package:fbooks/data/sources/http_mansou_catalog.dart';
import 'package:fbooks/domain/library/library_source.dart';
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
  Map<String, Object?> row(String id, {String? error}) => {
    'id': id,
    'name': id,
    'enabled': true,
    'sourceCount': 3,
    'updatedAt': '2026-12-12T00:00:00.000Z',
    'error': ?error,
  };
  http.Response response(List<Map<String, Object?>> rows) =>
      http.Response(jsonEncode({'subscriptions': rows, 'sources': []}), 200);
  final tokens = MemoryMansouTokens()..values[source.id] = 'private-token';
  HttpMansouComicSubscriptions client(http.Client network) =>
      HttpMansouComicSubscriptions(HttpMansouCatalog(network, tokens));

  test('读取缓存错误供展示；定向成功不受其他订阅历史错误影响', () async {
    final calls = <http.Request>[];
    final network = MockClient((request) async {
      calls.add(request);
      return response([row('other', error: 'offline'), row('target')]);
    });
    addTearDown(network.close);
    final api = client(network);
    final rows = await api.list(source, MansouImportCancellation());
    expect(rows.first.error, 'offline');
    expect(
      (await api.refresh(source, 'target', MansouImportCancellation())).id,
      'target',
    );
    expect(calls.map((r) => r.method), ['GET', 'POST']);
    expect(
      calls.last.url.path,
      '/prefix/api/v1/source-repository/target/refresh',
    );
    expect(calls.last.body, isEmpty);
    expect(calls.last.followRedirects, isFalse);
    expect(calls.last.headers['Authorization'], 'Bearer private-token');
  });

  test('HTTP200的目标错误属于失败，保留旧元数据且异常文本不泄露上游信息', () async {
    var calls = 0;
    const privateError = 'Failed to fetch https://upstream.test/?token=private';
    final network = MockClient((request) async {
      calls++;
      return response([row('target', error: privateError)]);
    });
    addTearDown(network.close);
    await expectLater(
      client(network).refresh(source, 'target', MansouImportCancellation()),
      throwsA(
        isA<MansouSubscriptionRefreshFailed>()
            .having((e) => e.subscription.sourceCount, 'cached count', 3)
            .having(
              (e) => e.subscription.updatedAt,
              'cached time',
              '2026-12-12T00:00:00.000Z',
            )
            .having((e) => e.subscription.error, 'original error', privateError)
            .having(
              (e) => e.toString(),
              'safe diagnostic',
              isNot(contains('private')),
            ),
      ),
    );
    expect(calls, 1);
  });

  test('目标错误字段为空字符串也不能把失败当作成功', () async {
    final network = MockClient(
      (request) async => response([row('target', error: '')]),
    );
    addTearDown(network.close);
    await expectLater(
      client(network).refresh(source, 'target', MansouImportCancellation()),
      throwsA(isA<MansouSubscriptionRefreshFailed>()),
    );
  });

  for (final rows in [
    <Map<String, Object?>>[row('other')],
    [row('target'), row('target')],
    [row('target')..['sourceCount'] = -1],
    [row('target')..['enabled'] = false],
  ]) {
    test('缺失目标、重复身份或非法元数据不能确认为刷新成功：$rows', () async {
      final network = MockClient((request) async => response(rows));
      addTearDown(network.close);
      await expectLater(
        client(network).refresh(source, 'target', MansouImportCancellation()),
        throwsFormatException,
      );
    });
  }

  test('身份编码为单一路径段，点路径及空身份在网络前拒绝', () async {
    var calls = 0;
    const id = 'one/two?key#fragment';
    final network = MockClient((request) async {
      calls++;
      expect(request.url.query, isEmpty);
      expect(request.url.fragment, isEmpty);
      expect(request.url.pathSegments, [
        'prefix',
        'api',
        'v1',
        'source-repository',
        id,
        'refresh',
      ]);
      return response([row(id)]);
    });
    addTearDown(network.close);
    final api = client(network);
    for (final invalid in ['', '.', '..', 'x' * 201]) {
      await expectLater(
        api.refresh(source, invalid, MansouImportCancellation()),
        throwsFormatException,
      );
    }
    await api.refresh(source, id, MansouImportCancellation());
    expect(calls, 1);
  });

  test('响应等待时取消后不接受迟到结果，也不自动重发', () async {
    final started = Completer<void>();
    final reply = Completer<http.Response>();
    var calls = 0;
    final network = MockClient((request) {
      calls++;
      started.complete();
      return reply.future;
    });
    addTearDown(network.close);
    final cancellation = MansouImportCancellation();
    final pending = client(network).refresh(source, 'target', cancellation);
    final checked = expectLater(pending, throwsA(isA<MansouImportCancelled>()));
    await started.future;
    cancellation.isCancelled = true;
    reply.complete(response([row('target')]));
    await checked;
    expect(calls, 1);
  });

  test('Provider复用连接专属凭据，401保持类型且不回退到全局刷新', () async {
    final seen = <String>[];
    final store = MemoryMansouTokens()
      ..values.addAll({'one': 'token-one', 'two': 'token-two'});
    final network = MockClient((request) async {
      final id = request.url.pathSegments.first;
      seen.add(request.url.path);
      expect(request.headers['Authorization'], 'Bearer token-$id');
      return id == 'two'
          ? http.Response('private upstream error', 401)
          : response([row('target')]);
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
    final api = container.read(mansouComicSubscriptionsClientProvider);
    for (final id in ['one', 'two']) {
      final connection = LibrarySource(
        id: id,
        kind: LibrarySourceKind.mansou,
        name: id,
        endpoint: Uri.parse('https://server.test/$id/'),
      );
      if (id == 'one') {
        expect(
          (await api.refresh(
            connection,
            'target',
            MansouImportCancellation(),
          )).id,
          'target',
        );
      } else {
        await expectLater(
          api.refresh(connection, 'target', MansouImportCancellation()),
          throwsA(
            isA<MansouRequestException>().having(
              (e) => e.statusCode,
              'status',
              401,
            ),
          ),
        );
      }
    }
    expect(seen, [
      '/one/api/v1/source-repository/target/refresh',
      '/two/api/v1/source-repository/target/refresh',
    ]);
  });
}
