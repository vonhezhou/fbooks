import 'dart:convert';

import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/mansou/mansou_source_administration.dart';
import 'package:fbooks/application/mansou/mansou_source_settings.dart';
import 'package:fbooks/data/mansou/http_mansou_source_settings.dart';
import 'package:fbooks/data/sources/http_mansou_catalog.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../../support/mansou_fakes.dart';

void main() {
  final server = LibrarySource(
    id: 's',
    kind: LibrarySourceKind.mansou,
    name: 'Server',
    endpoint: Uri.parse('https://server.test/prefix/'),
  );
  const key = (kind: MansouManagedSourceKind.comic, id: 'subscription:source');
  const dialog = '01234567-1234-1234-1234-0123456789ab';
  final sample = <String, Object?>{
    'schema': {
      'text': {'type': 'input', 'default': 'private-setting'},
      'number': {'type': 'input', 'default': 4},
      'toggle': {'type': 'switch', 'default': false},
      'choice': {
        'type': 'select',
        'options': [
          'plain',
          {
            'value': {
              'nested': [1, true, null],
            },
            'text': 'Typed choice',
          },
        ],
      },
      'action': {'type': 'callback', 'buttonText': 'Confirm'},
    },
    'values': {
      'choice': {
        'nested': [1, true, null],
      },
    },
  };
  HttpMansouSourceSettings client(
    Future<http.Response> Function(http.Request) handler,
  ) => HttpMansouSourceSettings(
    HttpMansouCatalog(MockClient(handler), MemoryMansouTokens()),
  );
  http.Response response(Object value) => http.Response(jsonEncode(value), 200);
  test(
    'settings retain JSON option types and only send explicit values',
    () async {
      Object? body;
      final api = client((request) async {
        expect(request.url.pathSegments, contains('subscription:source'));
        if (request.method == 'PUT') body = jsonDecode(request.body);
        return response(sample);
      });
      final result = await api.read(server, key, MansouImportCancellation());
      expect(result.fields.map((f) => f.kind), [
        MansouSettingKind.input,
        MansouSettingKind.input,
        MansouSettingKind.toggle,
        MansouSettingKind.select,
        MansouSettingKind.callback,
      ]);
      final option = result.fields[3].options[1];
      expect(
        mansouSettingValueEquals(option.value, {
          'nested': [1, true, null],
        }),
        isTrue,
      );
      await api.save(server, key, {
        'number': 2,
        'toggle': true,
        'choice': option.value,
      }, MansouImportCancellation());
      expect(body, {
        'values': {
          'number': 2,
          'toggle': true,
          'choice': {
            'nested': [1, true, null],
          },
        },
      });
    },
  );
  test(
    'callback dialogs carry typed events and cancellation is explicit null',
    () async {
      final requests = <http.Request>[];
      final api = client((request) async {
        requests.add(request);
        return response({
          ...sample,
          'events': request.url.path.endsWith('/invoke')
              ? [
                  {
                    'type': 'dialog',
                    'id': dialog,
                    'title': 'Confirm',
                    'message': 'Proceed?',
                    'buttons': ['Proceed'],
                  },
                ]
              : [
                  {'type': 'message', 'message': 'Cancelled'},
                ],
        });
      });
      final result = await api.invoke(
        server,
        key,
        'action/one',
        MansouImportCancellation(),
      );
      expect(requests.single.url.pathSegments, contains('action/one'));
      expect(result.events.single, isA<MansouSettingDialog>());
      final cancelled = await api.respond(
        server,
        key,
        dialog,
        null,
        MansouImportCancellation(),
      );
      expect(requests.last.method, 'POST');
      expect(jsonDecode(requests.last.body), {'buttonIndex': null});
      expect(
        (cancelled.events.single as MansouSettingMessage).message,
        'Cancelled',
      );
      await expectLater(
        api.respond(server, key, dialog, -1, MansouImportCancellation()),
        throwsArgumentError,
      );
      expect(requests.length, 2);
    },
  );
  test(
    'reset contract and cancelled operations do not replay source actions',
    () async {
      final methods = <String>[];
      final api = client((request) async {
        methods.add(request.method);
        return response(sample);
      });
      await api.reset(server, key, MansouImportCancellation());
      await expectLater(
        api.invoke(
          server,
          key,
          'action',
          MansouImportCancellation()..isCancelled = true,
        ),
        throwsA(isA<MansouImportCancelled>()),
      );
      expect(methods, ['DELETE']);
    },
  );
  test(
    'unsupported settings and raw error responses never expose values',
    () async {
      for (final responseValue in [
        http.Response('private-setting malformed json', 200),
        response({
          'schema': {
            'x': {'type': 'unknown', 'default': 'private-setting'},
          },
          'values': {},
        }),
        http.Response(
          '{"error":{"code":"SOURCE_SETTINGS_INVALID","message":"private-setting"}}',
          422,
        ),
      ]) {
        final api = client((_) async => responseValue);
        try {
          await api.read(server, key, MansouImportCancellation());
          fail('must reject');
        } catch (error) {
          expect(error, isNot(isA<TestFailure>()));
          expect(error.toString(), isNot(contains('private-setting')));
        }
      }
    },
  );
}
