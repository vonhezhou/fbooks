import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/remote_files/remote_file_source.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/features/remote_files/presentation/remote_file_source_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/mansou_fakes.dart';
import '../../../support/smb_fixture.dart';

class _DelayedShare extends FixtureShare {
  final requests = <Completer<Uint8List>>[];

  @override
  Future<Uint8List> readRange(
    Uri endpoint,
    RemoteFileLogin login,
    RemoteFileEntry entry,
    int offset,
    int length,
    MansouImportCancellation cancellation,
  ) {
    final request = Completer<Uint8List>();
    requests.add(request);
    return request.future;
  }
}

void main() {
  Future<void> openDirectory(WidgetTester tester, FixtureShare client) async {
    final source = LibrarySource(
      id: 'fixture',
      kind: LibrarySourceKind.webdav,
      name: 'Books',
      endpoint: Uri.parse('https://example.org/books/'),
    );
    final credentials = MemoryMansouTokens();
    credentials.values[source.id] = jsonEncode({
      'endpoint': source.endpoint.toString(),
      'user': 'reader',
      'password': 'test',
    });
    client.comic = RemoteFileEntry(
      ['dir', 'old.cbz'],
      size: 100,
      etag: '"old"',
    );
    final database = LocalDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          localDatabaseProvider.overrideWithValue(database),
          webdavClientProvider.overrideWithValue(client),
          webdavCredentialsProvider.overrideWithValue(credentials),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: RemoteFileSourcePage(source: source, directory: const ['dir']),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('刷新远程目录后不再提供旧版本的下载操作', (tester) async {
    final client = FixtureShare();
    await openDirectory(tester, client);
    client.failure = RemoteFileFailure.changed;
    await tester.tap(find.byIcon(Icons.menu_book_outlined));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBarAction), findsOneWidget);

    client
      ..failure = null
      ..comic = null;
    await tester.tap(find.byIcon(Icons.refresh));
    await tester.pumpAndSettle();
    expect(find.text('old.cbz'), findsNothing);
    expect(find.byType(SnackBarAction), findsNothing);
  });

  testWidgets('刷新前的请求迟到时不会打断同路径重试或弹出旧错误', (tester) async {
    final client = _DelayedShare();
    await openDirectory(tester, client);
    await tester.tap(find.byIcon(Icons.menu_book_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.refresh));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.menu_book_outlined));
    await tester.pumpAndSettle();

    client.requests.first.completeError(RemoteFileFailure.changed);
    await tester.pumpAndSettle();
    expect(find.byType(SnackBarAction), findsNothing);
    expect(find.byIcon(Icons.cancel_outlined), findsOneWidget);

    client.requests.last.completeError(RemoteFileFailure.changed);
    await tester.pumpAndSettle();
    expect(find.byType(SnackBarAction), findsOneWidget);
    expect(find.byIcon(Icons.menu_book_outlined), findsOneWidget);
  });
}
