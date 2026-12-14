import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:fbooks/app/application_scope.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/data/backup/local_library_backup.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _CloseObserver extends QueryInterceptor {
  var calls = 0;
  final closed = Completer<void>();

  @override
  Future<void> close(QueryExecutor executor) async {
    calls++;
    await executor.close();
    closed.complete();
  }
}

void main() {
  late Directory root;
  late _CloseObserver close;
  late LocalDatabase database;
  late ProviderContainer container;
  var databaseCreations = 0;
  var failCleanup = false;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('fbooks-application-scope-');
    close = _CloseObserver();
    database = LocalDatabase.forTesting(
      NativeDatabase.memory().interceptWith(close),
    );
    databaseCreations = 0;
    failCleanup = false;
    container = ProviderContainer(
      overrides: [
        localDatabaseProvider.overrideWith((ref) {
          databaseCreations++;
          ref.onDispose(database.close);
          return database;
        }),
        libraryBackupProvider.overrideWith(
          (ref) => LocalLibraryBackup(
            ref.watch(localDatabaseProvider),
            root: () async {
              if (failCleanup) {
                throw const FileSystemException('root unavailable');
              }
              return root;
            },
            temporary: () async => root,
          ),
        ),
      ],
    );
  });

  tearDown(() async {
    container.dispose();
    await close.closed.future;
    await root.delete(recursive: true);
  });

  testWidgets(
    'startup recovery and mounted application retain one usable database until unmount',
    (tester) async {
      await tester.runAsync(() => recoverPendingBackups(container));
      await tester.runAsync(
        () => database.customStatement(
          'INSERT INTO stored_library_sources (id,kind,name,endpoint,created_at) VALUES (?,?,?,?,?)',
          ['local', 'local', 'Recovered library', null, 7],
        ),
      );
      LocalDatabase? applicationDatabase;
      await tester.pumpWidget(
        ApplicationScope(
          container: container,
          child: Consumer(
            builder: (context, ref, child) {
              applicationDatabase = ref.watch(localDatabaseProvider);
              return const Text(
                'library ready',
                textDirection: TextDirection.ltr,
              );
            },
          ),
        ),
      );
      expect(find.text('library ready'), findsOneWidget);
      expect(applicationDatabase, same(database));
      expect(databaseCreations, 1);
      expect(close.calls, 0);
      final source = await tester.runAsync(
        () => applicationDatabase!
            .select(applicationDatabase!.storedLibrarySources)
            .getSingle(),
      );
      expect(source!.name, 'Recovered library');
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(() => close.closed.future);
      expect(close.calls, 1);
    },
  );

  test('failed recovery cleanup leaves the same database available for the application', () async {
    failCleanup = true;
    await recoverPendingBackups(container);
    final applicationDatabase = container.read(localDatabaseProvider);
    expect(applicationDatabase, same(database));
    expect(databaseCreations, 1);
    expect(close.calls, 0);
    await applicationDatabase.customStatement(
      'INSERT INTO stored_library_sources (id,kind,name,endpoint,created_at) VALUES (?,?,?,?,?)',
      ['local', 'local', 'Recoverable library', null, 7],
    );
    final source = await applicationDatabase
        .select(applicationDatabase.storedLibrarySources)
        .getSingle();
    expect(source.name, 'Recoverable library');
  });
}
