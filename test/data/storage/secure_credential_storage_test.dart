import 'package:fbooks/application/credentials/credential_storage_exception.dart';
import 'package:fbooks/data/storage/secure_credential_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('fbooks/credentials');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUp(() => debugDefaultTargetPlatformOverride = TargetPlatform.macOS);
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    messenger.setMockMethodCallHandler(channel, null);
  });

  test('macOS credentials use native local-keychain read, atomic write and idempotent delete', () async {
    final values = <String, String>{};
    final methods = <String>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      methods.add(call.method);
      final arguments = call.arguments as Map;
      final key = arguments['key'] as String;
      switch (call.method) {
        case 'read':
          return values[key];
        case 'write':
          values[key] = arguments['value'] as String;
        case 'delete':
          values.remove(key);
      }
      return null;
    });
    final storage = SecureCredentialStorage();
    await storage.delete(key: 'fbooks.probe');
    await storage.write(key: 'fbooks.probe', value: 'first');
    expect(await storage.read(key: 'fbooks.probe'), 'first');
    await storage.write(key: 'fbooks.probe', value: 'second');
    expect(await storage.read(key: 'fbooks.probe'), 'second');
    await storage.delete(key: 'fbooks.probe');
    await storage.delete(key: 'fbooks.probe');
    expect(await storage.read(key: 'fbooks.probe'), isNull);
    expect(methods, [
      'delete',
      'write',
      'read',
      'write',
      'read',
      'delete',
      'delete',
      'read',
    ]);
  });

  test('native permission failures are classified without leaking credential values', () async {
    messenger.setMockMethodCallHandler(
      channel,
      (_) async =>
          throw PlatformException(code: '-34018', message: 'private detail'),
    );
    await expectLater(
      SecureCredentialStorage().write(
        key: 'fbooks.probe',
        value: 'private-token',
      ),
      throwsA(
        isA<CredentialStorageException>()
            .having((error) => error.code, 'code', '-34018')
            .having(
              (error) => error.toString(),
              'safe message',
              isNot(contains('private')),
            ),
      ),
    );
  });
}
