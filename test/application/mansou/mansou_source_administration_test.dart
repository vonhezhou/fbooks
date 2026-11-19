import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/mansou/mansou_source_administration.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:flutter_test/flutter_test.dart';

class _Client implements MansouSourceAdministrationClient {
  final calls = <({List<MansouManagedSourceKey> keys, bool enabled})>[];
  final failing = <MansouManagedSourceKey>{};
  bool cancelAfterWrite = false;
  @override
  Future<List<MansouManagedSource>> list(
    LibrarySource source,
    MansouImportCancellation cancellation,
  ) async => [];
  @override
  Future<void> setEnabled(
    LibrarySource source,
    List<MansouManagedSourceKey> keys,
    bool enabled,
    MansouImportCancellation cancellation,
  ) async {
    calls.add((keys: List.of(keys), enabled: enabled));
    if (cancelAfterWrite) cancellation.isCancelled = true;
    if (keys.any(failing.contains)) throw const MansouRequestException(503);
  }

  @override
  Future<void> setFavorite(
    LibrarySource source,
    MansouManagedSourceKey key,
    bool favorite,
    MansouImportCancellation cancellation,
  ) async {}
}

void main() {
  final source = LibrarySource(
    id: 'server',
    name: 'Server',
    kind: LibrarySourceKind.mansou,
    endpoint: Uri.parse('https://server.test/'),
  );
  const a = (kind: MansouManagedSourceKind.comic, id: 'a');
  const b = (kind: MansouManagedSourceKind.comic, id: 'b');
  const n = (kind: MansouManagedSourceKind.novel, id: 'n');
  const m = (kind: MansouManagedSourceKind.novel, id: 'm');

  test('comics report each result; novel batches and retries retain explicit targets', () async {
    final client = _Client()..failing.addAll([b, n]);
    final service = MansouSourceAdministration(client);
    final result = await service.setEnabled(
      source,
      [a, b, n, m, a],
      false,
      MansouImportCancellation(),
    );
    expect(result.succeeded, {a});
    expect(result.failed.keys.toSet(), {b, n, m});
    expect(client.calls.map((call) => call.keys.length), [1, 1, 2]);
    client.failing.clear();
    final retried = await service.setEnabled(
      source,
      result.failed.keys,
      false,
      MansouImportCancellation(),
    );
    expect(retried.succeeded, {b, n, m});
    expect(retried.failed, isEmpty);
    expect(client.calls.where((call) => call.keys.contains(a)), hasLength(1));
    expect(client.calls.every((call) => !call.enabled), isTrue);
  });

  test('empty and duplicate batches do not produce extra writes', () async {
    final client = _Client();
    final service = MansouSourceAdministration(client);
    await service.setEnabled(source, [], true, MansouImportCancellation());
    expect(client.calls, isEmpty);
    await service.setEnabled(source, [a, a], true, MansouImportCancellation());
    expect(client.calls, hasLength(1));
  });

  test('novel batches respect the server limit', () async {
    final client = _Client();
    final result = await MansouSourceAdministration(client).setEnabled(
      source,
      List.generate(
        2001,
        (i) => (kind: MansouManagedSourceKind.novel, id: '$i'),
      ),
      true,
      MansouImportCancellation(),
    );
    expect(client.calls.map((call) => call.keys.length), [2000, 1]);
    expect(result.succeeded, hasLength(2001));
  });

  test(
    'cancellation before or after one write prevents subsequent requests',
    () async {
      final client = _Client();
      final service = MansouSourceAdministration(client);
      await expectLater(
        service.setEnabled(
          source,
          [a, b],
          true,
          MansouImportCancellation()..isCancelled = true,
        ),
        throwsA(isA<MansouImportCancelled>()),
      );
      expect(client.calls, isEmpty);
      client.cancelAfterWrite = true;
      await expectLater(
        service.setEnabled(source, [a, b], true, MansouImportCancellation()),
        throwsA(isA<MansouImportCancelled>()),
      );
      expect(client.calls, hasLength(1));
    },
  );
}
