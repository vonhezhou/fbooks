import 'dart:convert';

import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/mansou/mansou_source_account.dart';
import 'package:fbooks/application/mansou/mansou_source_administration.dart';
import 'package:fbooks/data/mansou/http_mansou_source_account.dart';
import 'package:fbooks/data/sources/http_mansou_catalog.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../../support/mansou_fakes.dart';

void main() {
  final server = LibrarySource(
    id: 'server',
    kind: LibrarySourceKind.mansou,
    name: 'Server',
    endpoint: Uri.parse('https://server.test/prefix/'),
  );
  const comic = (
    kind: MansouManagedSourceKind.comic,
    id: 'group:source/with space',
  );
  const novel = (kind: MansouManagedSourceKind.novel, id: 'novel');
  final tokens = MemoryMansouTokens()..values[server.id] = 'server-token';
  final state = <String, Object?>{
    'loggedIn': false,
    'methods': ['password', 'cookies'],
    'cookieFields': ['second', 'first'],
    'webview': 'unsupported',
  };
  HttpMansouSourceAccount client(
    Future<http.Response> Function(http.Request) handler,
  ) => HttpMansouSourceAccount(HttpMansouCatalog(MockClient(handler), tokens));
  http.Response response(Object value) => http.Response(jsonEncode(value), 200);

  test('comic login preserves target encoding, Bearer identity and ordered Cookie fields', () async {
    final writes = <Map<String, dynamic>>[];
    final api = client((request) async {
      expect(request.url.origin, server.endpoint!.origin);
      expect(request.url.pathSegments.take(3), ['prefix', 'api', 'v1']);
      expect(request.url.pathSegments, contains(comic.id));
      expect(request.headers['Authorization'], 'Bearer server-token');
      if (request.method == 'POST') {
        writes.add(jsonDecode(request.body) as Map<String, dynamic>);
      }
      return response({...state, 'loggedIn': request.method == 'POST'});
    });
    final capability = await api.account(
      server,
      comic,
      MansouImportCancellation(),
    );
    expect(capability.webviewUnsupported, isTrue);
    await api.login(server, comic, capability, MansouLoginMethod.cookies, {
      'cookie-1': 'private-first',
      'cookie-0': 'private-second',
    }, MansouImportCancellation());
    expect(writes.single, {
      'method': 'cookies',
      'values': ['private-second', 'private-first'],
    });
    await api.login(server, comic, capability, MansouLoginMethod.password, {
      'username': 'source-user',
      'password': 'private-password',
    }, MansouImportCancellation());
    expect(writes.last, {
      'method': 'password',
      'username': 'source-user',
      'password': 'private-password',
    });
  });

  test(
    'novel login honors dynamic fields and DELETE logout contract',
    () async {
      final paths = <String>[];
      final bodies = <Map<String, dynamic>>[];
      final api = client((request) async {
        paths.add('${request.method} ${request.url.path}');
        if (request.body.isNotEmpty) {
          bodies.add(jsonDecode(request.body) as Map<String, dynamic>);
        }
        return response({
          'loginSupported': true,
          'loggedIn': request.method == 'POST',
          'fields': [
            {'name': 'mail', 'label': 'Email', 'type': 'text'},
            {'name': 'pin', 'label': 'PIN', 'type': 'password'},
          ],
        });
      });
      final capability = await api.account(
        server,
        novel,
        MansouImportCancellation(),
      );
      final result = await api.login(
        server,
        novel,
        capability,
        MansouLoginMethod.password,
        {'mail': 'reader@test.invalid', 'pin': 'private-pin'},
        MansouImportCancellation(),
      );
      expect(result.loggedIn, isTrue);
      expect(bodies.single, {
        'values': {'mail': 'reader@test.invalid', 'pin': 'private-pin'},
      });
      await api.logout(server, novel, MansouImportCancellation());
      expect(paths.last, 'DELETE /prefix/api/v1/novels/sources/novel/account');
    },
  );

  test(
    'native novel Cookie method uses the advertised extension contract',
    () async {
      Object? body;
      final api = client((request) async {
        if (request.method == 'POST') body = jsonDecode(request.body);
        return response({
          'loginSupported': true,
          'loggedIn': true,
          'methods': ['cookies'],
          'fields': [],
        });
      });
      final capability = await api.account(
        server,
        novel,
        MansouImportCancellation(),
      );
      await api.login(server, novel, capability, MansouLoginMethod.cookies, {
        'remix_userid': '123',
        'remix_userkey': 'private-cookie',
      }, MansouImportCancellation());
      expect(body, {
        'values': {
          'method': 'cookies',
          'remix_userid': '123',
          'remix_userkey': 'private-cookie',
        },
      });
    },
  );

  test(
    'unsupported or extra login fields and cancellation never send credentials',
    () async {
      var sent = 0;
      final api = client((_) async {
        sent++;
        return response(state);
      });
      final noLogin = MansouSourceAccount(
        loggedIn: false,
        methods: [],
        fields: [],
      );
      await expectLater(
        api.login(server, comic, noLogin, MansouLoginMethod.password, {
          'password': 'private-secret',
        }, MansouImportCancellation()),
        throwsArgumentError,
      );
      final capability = await api.account(
        server,
        comic,
        MansouImportCancellation(),
      );
      await expectLater(
        api.login(server, comic, capability, MansouLoginMethod.password, {
          'username': 'u',
          'password': 'private-secret',
          'extra': 'private-extra',
        }, MansouImportCancellation()),
        throwsArgumentError,
      );
      final cancelled = MansouImportCancellation()..isCancelled = true;
      await expectLater(
        api.login(server, comic, capability, MansouLoginMethod.password, {
          'username': 'u',
          'password': 'private-secret',
        }, cancelled),
        throwsA(isA<MansouImportCancelled>()),
      );
      expect(sent, 1);
    },
  );

  test(
    'cookie management returns metadata only and validates import target',
    () async {
      final methods = <String>[];
      final api = client((request) async {
        methods.add(request.method);
        if (request.method == 'PUT') {
          expect(jsonDecode(request.body), {
            'url': 'https://source.test/',
            'text': 'session=private-cookie',
          });
        }
        return response(
          request.method == 'DELETE'
              ? {'ok': true}
              : [
                  {
                    'key': 'session',
                    'domain': 'source.test',
                    'value': 'private-cookie',
                  },
                ],
        );
      });
      final cookies = await api.cookies(
        server,
        comic,
        MansouImportCancellation(),
      );
      expect(cookies.single.name, 'session');
      expect(cookies.single.domain, 'source.test');
      expect(cookies.toString(), isNot(contains('private-cookie')));
      await expectLater(
        api.importCookies(
          server,
          comic,
          Uri.parse('https://user:password@source.test/'),
          'session=private-cookie',
          MansouImportCancellation(),
        ),
        throwsArgumentError,
      );
      await api.importCookies(
        server,
        comic,
        Uri.parse('https://source.test/'),
        'session=private-cookie',
        MansouImportCancellation(),
      );
      await api.clearCookies(server, comic, MansouImportCancellation());
      expect(methods, ['GET', 'PUT', 'DELETE']);
    },
  );

  test('HTTP and malformed-success errors cannot carry source credentials', () async {
    for (final reply in [
      http.Response(
        '{"error":{"code":"SOURCE_LOGIN_FAILED","message":"private-password"}}',
        422,
      ),
      http.Response('private-password invalid json', 200),
    ]) {
      final api = client((_) async => reply);
      try {
        await api.account(server, comic, MansouImportCancellation());
        fail('must reject');
      } catch (error) {
        expect(error.toString(), isNot(contains('private-password')));
        expect(
          error,
          anyOf(isA<MansouRequestException>(), isA<FormatException>()),
        );
      }
    }
  });

  test('advertised Cookie login may validate existing cookies without input fields', () async {
    Object? sent;
    final api = client((request) async {
      if (request.method == 'POST') sent = jsonDecode(request.body);
      return response({
        'loggedIn': true,
        'methods': ['cookies'],
        'cookieFields': [],
        'webview': 'unavailable',
      });
    });
    final capability = await api.account(
      server,
      comic,
      MansouImportCancellation(),
    );
    await api.login(
      server,
      comic,
      capability,
      MansouLoginMethod.cookies,
      {},
      MansouImportCancellation(),
    );
    expect(sent, {'method': 'cookies', 'values': []});
  });

  test('ambiguous novel fields reject the entire form', () async {
    final api = client(
      (_) async => response({
        'loginSupported': true,
        'loggedIn': false,
        'fields': [
          {'name': 'p', 'label': 'One', 'type': 'password'},
          {'name': 'p', 'label': 'Two', 'type': 'password'},
        ],
      }),
    );
    await expectLater(
      api.account(server, novel, MansouImportCancellation()),
      throwsFormatException,
    );
  });
}
