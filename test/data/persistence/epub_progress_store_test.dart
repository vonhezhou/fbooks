import 'package:drift/native.dart';
import 'package:fbooks/application/webdav/epub_progress_sync.dart';
import 'package:fbooks/data/persistence/epub_progress_store.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/data/webdav/webdav_progress.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('plugins.flutter.io/shared_preferences');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  test(
    'failed confirmation cannot replace the saved comparison point',
    () async {
      final db = LocalDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final store = EpubProgressStore(db, (_) => false);
      final before = TextProgressPoint(
        digest: 'a' * 64,
        chapter: 0,
        revision: 'r',
        start: 2,
      );
      final after = TextProgressPoint(
        digest: 'a' * 64,
        chapter: 0,
        revision: 'r',
        start: 7,
      );
      var offline = false;
      var reject = true;
      final disk = <String, Object>{
        'flutter.epub.sync.v1.book': encodeProgressPoint(before),
        'flutter.epub.sync.v1.bad': 42,
      };
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (offline) throw PlatformException(code: 'unavailable');
        if (call.method == 'getAll') return disk;
        expect(call.method, 'setString');
        if (reject) return false;
        disk[call.arguments['key'] as String] =
            call.arguments['value'] as String;
        return true;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      expect(await store.baseline('book'), before);
      await expectLater(
        store.confirm('book', after),
        throwsA(ProgressFailure.baseline),
      );
      expect(await store.baseline('book'), before);
      offline = true;
      await expectLater(
        store.confirm('book', after),
        throwsA(ProgressFailure.baseline),
      );
      await expectLater(
        store.baseline('book'),
        throwsA(ProgressFailure.baseline),
      );
      offline = false;
      expect(
        await EpubProgressStore(db, (_) => false).baseline('book'),
        before,
      );
      await expectLater(
        store.baseline('bad'),
        throwsA(ProgressFailure.corruptBaseline),
      );
      offline = true;
      await expectLater(
        store.baseline('bad', refresh: true),
        throwsA(ProgressFailure.baseline),
      );
      offline = false;
      reject = false;
      await store.confirm('book', after);
      expect(await store.baseline('book'), after);
    },
  );
}
