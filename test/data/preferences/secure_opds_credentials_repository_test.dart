import 'dart:convert';

import 'package:fbooks/application/opds/opds_credentials.dart';
import 'package:fbooks/application/opds/opds_url_credentials.dart';
import 'package:fbooks/data/preferences/secure_opds_credentials_repository.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final values = <String, String>{};
  const channel = MethodChannel('fbooks/credentials');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  setUp(() {
    values.clear();
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    messenger.setMockMethodCallHandler(channel, (call) async {
      final args = call.arguments as Map;
      final key = args['key'] as String;
      switch (call.method) {
        case 'read':
          return values[key];
        case 'write':
          values[key] = args['value'] as String;
        case 'delete':
          values.remove(key);
      }
      return null;
    });
  });
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    messenger.setMockMethodCallHandler(channel, null);
  });
  test(
    'URL and Basic credentials survive one atomic secure record and removal',
    () async {
      final repository = SecureOpdsCredentialsRepository();
      final endpoint = Uri.parse('https://books.test/api/opds/private-secret');
      final url = OpdsUrlCredentials.fromEndpoint(endpoint)!;
      await repository.save(
        'safe-source',
        OpdsCredentials(username: 'reader', password: 'password', url: url),
      );
      expect(values.length, 1);
      expect(values.keys.single, isNot(contains('private-secret')));
      final loaded = (await repository.load('safe-source'))!;
      expect(loaded.url!.reveal(url.conceal(endpoint)), endpoint);
      expect(loaded.username, 'reader');
      expect(loaded.password, 'password');
      await repository.delete('safe-source');
      expect(await repository.load('safe-source'), isNull);
      expect(values, isEmpty);
    },
  );
  test(
    'legacy Basic credentials load and are superseded by the atomic record',
    () async {
      final prefix = 'fbooks.opds.${base64Url.encode(utf8.encode('source'))}';
      values['$prefix.username'] = 'old';
      values['$prefix.password'] = 'old-password';
      final repository = SecureOpdsCredentialsRepository();
      expect((await repository.load('source'))!.username, 'old');
      await repository.save(
        'source',
        const OpdsCredentials(username: 'new', password: 'new-password'),
      );
      expect((await repository.load('source'))!.username, 'new');
      await repository.delete('source');
      expect(values, isEmpty);
    },
  );
  test('multi-origin credentials and interrupted migration journal stay in one secure record', () async {
    final repository = SecureOpdsCredentialsRepository();
    final primary = Uri.parse('https://new.test/api/opds/new-private-key');
    final previous = Uri.parse('https://old.test/api/opds/old-private-key');
    final vault = OpdsUrlCredentials.merge(primary.origin, [
      OpdsUrlCredentials.fromEndpoint(primary)!,
      OpdsUrlCredentials.fromEndpoint(previous)!,
    ]);
    await repository.save(
      'safe-id',
      OpdsCredentials(
        url: vault,
        migrationTargetId: 'new-id',
        migrationPreviousIds: ['opds:$previous'],
        migrationEndpoint: vault.conceal(primary).toString(),
      ),
    );
    expect(values.length, 1);
    final loaded = (await repository.load('safe-id'))!;
    expect(loaded.migrationTargetId, 'new-id');
    expect(loaded.migrationPreviousIds, ['opds:$previous']);
    expect(loaded.migrationEndpoint, vault.conceal(primary).toString());
    expect(loaded.url!.reveal(vault.conceal(previous)), previous);
    await repository.delete('safe-id');
    expect(values, isEmpty);
  });
}
