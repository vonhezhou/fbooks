import 'dart:convert';

import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/kavita/kavita_client.dart';
import 'package:fbooks/application/kavita/kavita_credentials.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/sources/source_catalog.dart';
import 'package:fbooks/application/transfers/transfer_tasks.dart';
import 'package:fbooks/application/transfers/tracked_downloads.dart';
import 'package:fbooks/data/kavita/http_kavita_client.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/features/sources/presentation/catalog_book_details_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../../../support/mansou_fakes.dart';

/// UI 测试只替代下载的外部 I/O；原件验证和事务由真实文件／SQLite 回归覆盖。
class _DownloadBoundary implements KavitaImporter {
  _DownloadBoundary(this.books);
  final MemoryMansouPublications books;
  final keys = <String>[];
  bool denied = true;
  @override
  Future<Publication> acquire(
    CatalogBook book,
    MansouImportCancellation cancellation, {
    void Function(double)? onProgress,
  }) async {
    cancellation.check();
    keys.add(book.key);
    if (denied) throw const KavitaRequestException(403);
    final publication = Publication(
      id: 'saved-file',
      source: book.source,
      title: book.title,
      format: book.format,
      assets: [
        PublicationAsset(
          id: 'identity',
          publicationId: 'saved-file',
          kind: PublicationAssetKind.importedSource,
          location: book.identity,
        ),
        PublicationAsset(
          id: 'file',
          publicationId: 'saved-file',
          kind: PublicationAssetKind.managedFile,
          location: Uri.file('/fixture/book.epub'),
        ),
      ],
    );
    await books.save(publication);
    return publication;
  }
}

void main() {
  test('Kavita 任务重试复用原任务并重建取消令牌', () async {
    final books = MemoryMansouPublications();
    addTearDown(books.close);
    final boundary = _DownloadBoundary(books);
    final tasks = TransferTasks();
    addTearDown(tasks.close);
    final downloads = TrackedDownloads(
      tasks: tasks,
      kavitaImporter: () => boundary,
      opdsImporter: () => throw UnimplementedError(),
      mansouImporter: () => throw UnimplementedError(),
      audioImporter: () => throw UnimplementedError(),
      urlImporter: () => throw UnimplementedError(),
    );
    final book = CatalogBook(
      source: const LibrarySource(
        id: 'kavita-test',
        kind: LibrarySourceKind.kavita,
        name: 'Test',
      ),
      key: '1:11:101',
      sourceKey: '1',
      title: 'One',
      format: PublicationFormat.epub,
    );
    final token = MansouImportCancellation();
    await expectLater(
      downloads.kavita(book, token),
      throwsA(isA<KavitaRequestException>()),
    );
    final id = tasks.tasks.single.id;
    token.isCancelled = true;
    boundary.denied = false;
    await tasks.retry(id);
    expect(tasks.tasks, hasLength(1));
    expect(tasks[id]!.stage, TransferStage.completed);
    expect(boundary.keys, ['1:11:101', '1:11:101']);
    expect((await books.listPublications()).single.title, 'One');
  });

  for (final width in [390.0, 800.0, 1280.0]) {
    testWidgets('逐原件入口、权限失败恢复与任务重试 $width', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final source = LibrarySource(
        id: 'kavita-test',
        kind: LibrarySourceKind.kavita,
        name: 'Server',
        endpoint: Uri.parse('https://example.com/'),
      );
      final tokens = MemoryMansouTokens();
      await tokens.save(source.id, bindKavitaToken(source, 'test-key'));
      final transport = MockClient((request) async {
        if (request.url.path.endsWith('/series-cover')) {
          return http.Response('', 404);
        }
        final Object data;
        if (request.url.path.endsWith('/metadata')) {
          data = {'seriesId': 1, 'summary': 'Summary'};
        } else if (request.url.path.endsWith('/volumes')) {
          data = [
            {
              'id': 10,
              'seriesId': 1,
              'name': '1',
              'chapters': [
                {
                  'id': 11,
                  'volumeId': 10,
                  'titleName': 'Chapter 1',
                  'files': [
                    {
                      'id': 101,
                      'filePath': '/books/One.epub',
                      'bytes': 10,
                      'format': 3,
                    },
                    {
                      'id': 102,
                      'filePath': '/books/Two.epub',
                      'bytes': 10,
                      'format': 3,
                    },
                  ],
                },
              ],
            },
          ];
        } else {
          data = {'id': 1, 'libraryId': 1, 'format': 3, 'name': 'Series'};
        }
        return http.Response(jsonEncode(data), 200);
      });
      addTearDown(transport.close);
      final books = MemoryMansouPublications();
      addTearDown(books.close);
      final boundary = _DownloadBoundary(books);
      final tasks = TransferTasks();
      addTearDown(tasks.close);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            publicationRepositoryProvider.overrideWithValue(books),
            kavitaClientProvider.overrideWithValue(
              HttpKavitaClient(transport, tokens),
            ),
            kavitaImporterProvider.overrideWithValue(boundary),
            transferTasksProvider.overrideWithValue(tasks),
          ],
          child: MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: CatalogBookDetailsPage(
              book: CatalogBook(
                source: source,
                key: '1',
                sourceKey: '1',
                title: 'Series',
                format: PublicationFormat.epub,
              ),
            ),
          ),
        ),
      );
      await tester.runAsync(() async {
        await Future<void>.delayed(Duration.zero);
      });
      await tester.pumpAndSettle();
      expect(find.text('Download to device'), findsNothing);
      await tester.tap(find.byType(ExpansionTile));
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(find.text('One'));
        await Future<void>.delayed(Duration.zero);
      });
      await tester.pumpAndSettle();
      expect(find.text('Download and read'), findsOneWidget);
      await tester.runAsync(() async {
        await tester.tap(find.text('Download to device'));
        await Future<void>.delayed(Duration.zero);
      });
      await tester.pumpAndSettle();
      expect(
        find.text(
          'This account cannot download this file. Check the server download permission.',
        ),
        findsOneWidget,
      );
      expect(boundary.keys, ['1:11:101']);
      expect(tasks.tasks.single.stage, TransferStage.failed);
      boundary.denied = false;
      await tester.runAsync(() async {
        await tester.tap(find.text('Download to device'));
        await Future<void>.delayed(Duration.zero);
      });
      await tester.pumpAndSettle();
      expect(find.text('Downloaded'), findsOneWidget);
      expect(
        find.text(
          AppLocalizations.of(
            tester.element(find.byType(CatalogBookDetailsPage).last),
          ).sourceOpenLibrary,
        ),
        findsOneWidget,
      );
      expect((await books.listPublications()).single.title, 'One');
      expect(
        tasks.tasks.where((t) => t.stage == TransferStage.completed),
        hasLength(1),
      );
      expect(
        tasks.tasks.where((t) => t.stage == TransferStage.failed),
        hasLength(1),
      );
      expect(tester.takeException(), isNull);
    });
  }
}
