import 'dart:async';
import 'dart:io';

import 'package:fbooks/data/reader/flow_conversion_cache_guard.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory root;
  late FlowConversionCacheGuard guard;
  setUp(() async {
    root = await Directory.systemTemp.createTemp('fbooks-session-lease-');
    guard = FlowConversionCacheGuard(root);
    addTearDown(() => root.delete(recursive: true));
  });

  test(
    'close rejects new work and waits for all successful and failing reads',
    () async {
      final lease = await guard.acquire();
      final first = Completer<void>();
      final second = Completer<void>();
      var closed = false;
      final a = lease.run(() => first.future);
      final b = lease.run(() => second.future);
      final error = FileSystemException('chapter read failed');
      final failure = expectLater(b, throwsA(same(error)));
      final closing = lease.close();
      expect(identical(lease.close(), closing), isTrue);
      final observedClose = closing.then((_) => closed = true);
      try {
        var invoked = false;
        await expectLater(
          lease.run(() async {
            invoked = true;
          }),
          throwsStateError,
        );
        expect(invoked, isFalse);
        expect(await guard.maintain(() async {}), isFalse);
        first.complete();
        await a;
        expect(closed, isFalse);
        expect(await guard.maintain(() async {}), isFalse);
      } finally {
        if (!first.isCompleted) first.complete();
        second.completeError(error);
        await failure;
        await observedClose;
      }
      expect(closed, isTrue);
      expect(await guard.maintain(() async {}), isTrue);
    },
  );

  test(
    'failed reads preserve the idle lease for later chapter requests',
    () async {
      final lease = await guard.acquire();
      try {
        final error = StateError('synchronous reader failure');
        await expectLater(
          lease.run<void>(() => throw error),
          throwsA(same(error)),
        );
        expect(await guard.maintain(() async {}), isFalse);
        expect(await lease.run(() async => 'next chapter'), 'next chapter');
      } finally {
        await lease.close();
      }
      expect(await guard.maintain(() async {}), isTrue);
    },
  );

  test(
    'overlapping idle leases remain protected when one closes twice',
    () async {
      final first = await guard.acquire();
      final second = await FlowConversionCacheGuard(root).acquire();
      try {
        await first.close();
        await first.close();
        expect(await guard.maintain(() async {}), isFalse);
        expect(await second.run(() async => 2), 2);
      } finally {
        await first.close();
        await second.close();
      }
      expect(await guard.maintain(() async {}), isTrue);
      expect(
        await root
            .list()
            .where((file) => file.path.contains('/.lease-'))
            .length,
        0,
      );
    },
  );

  test(
    'failed marker cleanup is reported once without retiring another lease',
    () async {
      final first = await guard.acquire();
      final second = await guard.acquire();
      try {
        expect((await Process.run('chmod', ['500', root.path])).exitCode, 0);
        final closing = first.close();
        await expectLater(closing, throwsA(isA<FileSystemException>()));
        expect(identical(first.close(), closing), isTrue);
        await expectLater(first.close(), throwsA(isA<FileSystemException>()));
      } finally {
        expect((await Process.run('chmod', ['700', root.path])).exitCode, 0);
        await second.close();
      }
      expect(await guard.maintain(() async {}), isTrue);
      expect(
        await root
            .list()
            .where((file) => file.path.contains('/.lease-'))
            .length,
        0,
      );
    },
    testOn: 'mac-os || linux',
  );
}
