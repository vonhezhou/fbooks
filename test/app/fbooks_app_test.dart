import 'package:fbooks/features/library/presentation/publication_group_entry.dart';
import 'package:fbooks/domain/speech/speech_playback.dart';

import '../support/source_visual_capture.dart';

import 'package:flutter/services.dart';

import 'dart:io';

import 'package:fbooks/domain/audio/media_overlay.dart';
import 'package:fbooks/domain/audio/audio_playback.dart';

import '../support/memory_wifi_transfer.dart';

import 'package:fbooks/application/library/publication_url_importer.dart';
import 'package:fbooks/application/speech/speech_controller.dart';
import 'package:fbooks/features/speech/presentation/speech_player.dart';

import '../application/speech/speech_controller_test.dart' as speech_support;

import 'package:fbooks/features/library/presentation/url_import_dialog.dart';

import 'dart:async';

import 'package:fbooks/application/library/system_file_open.dart';
import 'package:fbooks/application/library/local_publication_drop_importer.dart';
import 'package:fbooks/features/library/presentation/publication_drop_target.dart';
import 'package:fbooks/application/sources/source_catalog.dart';

import '../support/source_catalog_fakes.dart';

import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/features/collections/presentation/collections_page.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/library/local_publication_importer.dart';
import 'package:fbooks/app/fbooks_app.dart';
import 'package:fbooks/features/settings/presentation/settings_page.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/collection/book_collection.dart';
import 'package:fbooks/domain/collection/book_collection_repository.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_id.dart';
import 'package:fbooks/domain/publication/publication_repository.dart';
import 'package:fbooks/domain/reading/reading_progress.dart';
import 'package:fbooks/domain/reading/reading_progress_repository.dart';
import 'package:fbooks/domain/settings/app_settings.dart';
import 'package:fbooks/domain/settings/app_settings_repository.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
    'five navigation destinations and common import panel across sizes and themes',
    (tester) async {
      await tester.runAsync(() async {
        if (Platform.environment['FBOOKS_VISUAL_FONT'] case final font?) {
          await (FontLoader('Roboto')..addFont(
                Future.value(
                  ByteData.sublistView(await File(font).readAsBytes()),
                ),
              ))
              .load();
          await loadSourcePreviewFonts();
        }
      });
      for (final brightness in Brightness.values) {
        for (final width in [390.0, 800.0, 1280.0]) {
          SharedPreferences.setMockInitialValues({});
          await _setWindowSize(tester, Size(width, 844));
          await tester.pumpWidget(
            ProviderScope(
              key: ValueKey((width, brightness)),
              overrides: [
                memoryWifiTransferOverride,
                pendingBackupRestoresProvider.overrideWith(
                  (ref) => Stream.value(0),
                ),
                speechPlaybackProvider.overrideWith(
                  (ref) => Stream.value(const SpeechPlayback()),
                ),
                mediaOverlayPlaybackProvider.overrideWith(
                  (ref) => Stream.value(const MediaOverlayPlayback()),
                ),
                audioPlaybackProvider.overrideWith(
                  (ref) => Stream.value(const AudioPlayback()),
                ),
                publicationRepositoryProvider.overrideWithValue(
                  _EmptyPublicationRepository(),
                ),
                bookCollectionRepositoryProvider.overrideWithValue(
                  _EmptyBookCollectionRepository(),
                ),
                librarySourcesProvider.overrideWith(
                  (ref) async => [
                    LibrarySource(
                      id: 'catalog',
                      name: 'Home catalog',
                      kind: LibrarySourceKind.opds,
                      endpoint: Uri.parse('https://books.test/opds'),
                    ),
                  ],
                ),
                appSettingsRepositoryProvider.overrideWithValue(
                  _FixedAppSettingsRepository(
                    AppSettings(
                      locale: const Locale('en'),
                      themeMode: brightness == Brightness.dark
                          ? ThemeMode.dark
                          : ThemeMode.light,
                    ),
                  ),
                ),
              ],
              child: const RepaintBoundary(
                key: Key('navigation-preview'),
                child: FbooksApp(),
              ),
            ),
          );
          await tester.pumpAndSettle();
          if (width == 390) {
            final bar = tester.widget<NavigationBar>(
              find.byType(NavigationBar),
            );
            expect(
              bar.destinations.cast<NavigationDestination>().map(
                (item) => item.label,
              ),
              ['Library', 'Collections', 'Browse', 'Search', 'Settings'],
            );
          }
          await _openAddBooks(tester);
          for (final label in [
            'Local files',
            'Import document folder',
            'Import image folder',
            'Import from URL',
            'Wi-Fi transfer',
          ]) {
            expect(find.text(label), findsOneWidget);
          }
          await captureSourcePreview(
            tester,
            const Key('navigation-preview'),
            '/tmp/fbooks-add-${width.toInt()}-${brightness.name}.png',
          );
          await tester.tap(find.byTooltip('Close'));
          await tester.pumpAndSettle();
          final browse = width == 800
              ? find.byTooltip('Browse')
              : find.text('Browse');
          await tester.tap(browse);
          await tester.pumpAndSettle();
          await captureSourcePreview(
            tester,
            const Key('navigation-preview'),
            '/tmp/fbooks-shell-browse-${width.toInt()}-${brightness.name}.png',
          );
          expect(find.text('Home catalog'), findsOneWidget);
          final settings = width == 800
              ? find.byTooltip('Settings')
              : find.text('Settings');
          await tester.tap(settings);
          await tester.pumpAndSettle();
          await captureSourcePreview(
            tester,
            const Key('navigation-preview'),
            '/tmp/fbooks-settings-${width.toInt()}-${brightness.name}.png',
          );
          await tester.tap(find.text('Manage source'));
          await tester.pumpAndSettle();
          expect(find.text('Home catalog'), findsOneWidget);
          expect(find.byTooltip('Add books'), findsNothing);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
        }
      }
    },
  );
  testWidgets('global speech controls have an overlay and open the player', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await _setWindowSize(tester, const Size(1280, 820));
    final controller = SpeechController(
      engine: speech_support.SpeechTestEngine(),
      repository: speech_support.SpeechTestStore(),
      publications: speech_support.SpeechTestPublications(),
      sessions: speech_support.SpeechTestSessions(),
    );
    await controller.initialize();
    await controller.add(speech_support.book('one'));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          memoryWifiTransferOverride,
          mediaOverlayPlaybackProvider.overrideWith(
            (ref) => Stream.value(const MediaOverlayPlayback()),
          ),
          audioPlaybackProvider.overrideWith(
            (ref) => Stream.value(const AudioPlayback()),
          ),
          speechControllerProvider.overrideWithValue(controller),
          publicationRepositoryProvider.overrideWithValue(
            _EmptyPublicationRepository(),
          ),
          bookCollectionRepositoryProvider.overrideWithValue(
            _EmptyBookCollectionRepository(),
          ),
          librarySourcesProvider.overrideWith((ref) async => []),
          appSettingsRepositoryProvider.overrideWithValue(
            _FixedAppSettingsRepository(
              const AppSettings(
                locale: Locale('en'),
                themeMode: ThemeMode.dark,
              ),
            ),
          ),
        ],
        child: const FbooksApp(),
      ),
    );
    await tester.pumpAndSettle();
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(find.byTooltip('Resume')));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
    await mouse.removePointer();
    await tester.tap(find.byTooltip('Expand player'));
    await tester.pumpAndSettle();
    expect(find.byType(SpeechPlayer), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await controller.close();
  });
  testWidgets('library and source URL actions use the import dialog', (
    tester,
  ) async {
    await _setWindowSize(tester, const Size(1280, 820));
    final importer = _UrlImporter();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          memoryWifiTransferOverride,
          mediaOverlayPlaybackProvider.overrideWith(
            (ref) => Stream.value(const MediaOverlayPlayback()),
          ),
          audioPlaybackProvider.overrideWith(
            (ref) => Stream.value(const AudioPlayback()),
          ),
          publicationRepositoryProvider.overrideWithValue(
            _EmptyPublicationRepository(),
          ),
          bookCollectionRepositoryProvider.overrideWithValue(
            _EmptyBookCollectionRepository(),
          ),
          librarySourcesProvider.overrideWith((ref) async => []),
          appSettingsRepositoryProvider.overrideWithValue(
            _FixedAppSettingsRepository(const AppSettings()),
          ),
          publicationUrlImporterProvider.overrideWithValue(importer),
        ],
        child: const FbooksApp(),
      ),
    );
    await tester.pumpAndSettle();
    await _openAddBooks(tester);
    await tester.tap(find.text('Import from URL'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField).last,
      'https://example.org/book.txt',
    );
    await tester.tap(find.text('Import books'));
    await tester.pumpAndSettle();
    expect(importer.received, [Uri.parse('https://example.org/book.txt')]);
    expect(find.byType(UrlImportDialog), findsNothing);
    await _setWindowSize(tester, const Size(390, 844));
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await _openAddBooks(tester);
    await tester.tap(find.text('Import from URL'));
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byType(UrlImportDialog), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.byType(UrlImportDialog), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'theme selection persists across restart and tracks system changes',
    (tester) async {
      SharedPreferences.setMockInitialValues({'app.locale': 'en'});
      final platform = tester.binding.platformDispatcher;
      addTearDown(platform.clearPlatformBrightnessTestValue);
      platform.platformBrightnessTestValue = Brightness.dark;
      await _setWindowSize(tester, const Size(1280, 820));

      Future<void> startApp() async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              memoryWifiTransferOverride,
              mediaOverlayPlaybackProvider.overrideWith(
                (ref) => Stream.value(const MediaOverlayPlayback()),
              ),
              audioPlaybackProvider.overrideWith(
                (ref) => Stream.value(const AudioPlayback()),
              ),
              publicationRepositoryProvider.overrideWithValue(
                _EmptyPublicationRepository(),
              ),
              bookCollectionRepositoryProvider.overrideWithValue(
                _EmptyBookCollectionRepository(),
              ),
              pendingBackupRestoresProvider.overrideWith(
                (ref) => Stream.value(0),
              ),
              appLogDirectoryProvider.overrideWithValue(
                '/diagnostics/fbooks/logs',
              ),
            ],
            child: const FbooksApp(),
          ),
        );
        await tester.pumpAndSettle();
      }

      await startApp();
      _expectDarkTheme(tester, find.text('Your library'));
      platform.platformBrightnessTestValue = Brightness.light;
      await tester.pumpAndSettle();
      expect(
        Theme.of(tester.element(find.text('Your library'))).brightness,
        Brightness.light,
      );

      await tester.tap(find.text('Settings').first);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Dark'));
      await tester.tap(find.text('Dark'));
      await tester.pumpAndSettle();
      _expectDarkTheme(tester, find.text('Settings').last);
      expect(
        (await SharedPreferences.getInstance()).getString('app.theme-mode'),
        'dark',
      );

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      await startApp();
      _expectDarkTheme(tester, find.text('Your library'));
      expect(
        tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
        ThemeMode.dark,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'external multiple files select the library and clear its prior filter',
    (tester) async {
      await _setWindowSize(tester, const Size(1280, 820));
      final source = _SystemOpenSource();
      addTearDown(source.events.close);
      final drop = _DropImporter();
      drop.action = (files) async => LocalPublicationImportResult(
        imported: [
          Publication(
            id: files.single.location.toString(),
            title: 'External book',
            format: PublicationFormat.text,
            source: const LibrarySource(
              id: 'local',
              kind: LibrarySourceKind.local,
              name: 'Local',
            ),
          ),
        ],
        duplicates: [],
        unsupported: [],
      );
      final repository = _EmptyPublicationRepository();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            memoryWifiTransferOverride,
            pendingBackupRestoresProvider.overrideWith(
              (ref) => Stream.value(0),
            ),
            mediaOverlayPlaybackProvider.overrideWith(
              (ref) => Stream.value(const MediaOverlayPlayback()),
            ),
            audioPlaybackProvider.overrideWith(
              (ref) => Stream.value(const AudioPlayback()),
            ),
            publicationRepositoryProvider.overrideWithValue(repository),
            bookCollectionRepositoryProvider.overrideWithValue(
              _EmptyBookCollectionRepository(),
            ),
            appLogDirectoryProvider.overrideWithValue(
              '/diagnostics/fbooks/logs',
            ),
            appSettingsRepositoryProvider.overrideWithValue(
              const _FixedAppSettingsRepository(AppSettings()),
            ),
            systemFileOpenSourceProvider.overrideWithValue(source),
            openSystemPublicationsProvider.overrideWithValue(
              OpenSystemPublications(drop, repository),
            ),
          ],
          child: const FbooksApp(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'prior filter');
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      expect(find.text('Your library'), findsNothing);
      source.pending.add(
        SystemFileOpenRequest(
          id: 'multi',
          locations: [Uri.file('/tmp/one.txt'), Uri.file('/tmp/two.txt')],
        ),
      );
      source.events.add(null);
      await tester.pumpAndSettle();
      expect(source.events.hasListener, true);
      expect(source.pending, isEmpty);
      expect(drop.calls, 2);
      expect(find.text('Your library'), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField).first).controller!.text,
        isEmpty,
      );
      expect(
        tester
            .widget<EditableText>(find.byType(EditableText).first)
            .focusNode
            .hasFocus,
        false,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('drop and picker imports share a single in-flight operation', (
    tester,
  ) async {
    final drop = _DropImporter();
    final picker = _DocumentFolderPicker();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          memoryWifiTransferOverride,
          mediaOverlayPlaybackProvider.overrideWith(
            (ref) => Stream.value(const MediaOverlayPlayback()),
          ),
          audioPlaybackProvider.overrideWith(
            (ref) => Stream.value(const AudioPlayback()),
          ),
          publicationRepositoryProvider.overrideWithValue(
            _EmptyPublicationRepository(),
          ),
          bookCollectionRepositoryProvider.overrideWithValue(
            _EmptyBookCollectionRepository(),
          ),
          localPublicationDropImporterProvider.overrideWithValue(drop),
          localDocumentFolderPickerProvider.overrideWithValue(picker),
        ],
        child: const FbooksApp(),
      ),
    );
    await tester.pumpAndSettle();
    final addAction = _addAction(tester);
    final target = tester.widget<PublicationDropTarget>(
      find.byType(PublicationDropTarget),
    );
    target.onDrop([LocalPublicationDrop(location: Uri.file('/tmp/drop.txt'))]);
    target.onDrop([LocalPublicationDrop(location: Uri.file('/tmp/other.txt'))]);
    addAction!();
    await tester.pump();
    expect(drop.calls, 1);
    expect(
      tester
          .widget<PublicationDropTarget>(find.byType(PublicationDropTarget))
          .enabled,
      false,
    );
    expect(picker.calls, 0);
    drop.result.complete(null);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<PublicationDropTarget>(find.byType(PublicationDropTarget))
          .enabled,
      true,
    );
    expect(find.textContaining('Added'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'folder import action forwards the selected entry and recovers from cancel and picker failure',
    (tester) async {
      final picker = _DocumentFolderPicker();
      final importer = _DocumentImporter();
      for (final width in [390.0, 800.0, 1280.0]) {
        await _setWindowSize(tester, Size(width, 844));
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              memoryWifiTransferOverride,
              mediaOverlayPlaybackProvider.overrideWith(
                (ref) => Stream.value(const MediaOverlayPlayback()),
              ),
              audioPlaybackProvider.overrideWith(
                (ref) => Stream.value(const AudioPlayback()),
              ),
              publicationRepositoryProvider.overrideWithValue(
                _EmptyPublicationRepository(),
              ),
              bookCollectionRepositoryProvider.overrideWithValue(
                _EmptyBookCollectionRepository(),
              ),
              appSettingsRepositoryProvider.overrideWithValue(
                const _FixedAppSettingsRepository(AppSettings()),
              ),
              localDocumentFolderPickerProvider.overrideWithValue(picker),
              localPublicationImporterProvider.overrideWithValue(importer),
            ],
            child: const FbooksApp(),
          ),
        );
        await tester.pumpAndSettle();
        await _openAddBooks(tester);
        await tester.pump(const Duration(milliseconds: 350));
        await tester.tap(find.text('Import document folder'));
        await tester.pumpAndSettle();
        expect(_addAction(tester), isNotNull);
        expect(tester.takeException(), isNull);
      }
      expect(picker.calls, 3);
      expect(importer.received, isEmpty);
      picker.candidate = LocalPublicationCandidate(
        fileName: 'index.md',
        location: Uri.file('/selected/index.md'),
        resourceRoot: Uri.directory('/selected'),
      );
      await _openAddBooks(tester);
      await tester.pump(const Duration(milliseconds: 350));
      await tester.tap(find.text('Import document folder'));
      await tester.pumpAndSettle();
      expect(importer.received.single.single, picker.candidate);
      picker.fail = true;
      await _openAddBooks(tester);
      await tester.pump(const Duration(milliseconds: 350));
      await tester.tap(find.text('Import document folder'));
      await tester.pumpAndSettle();
      expect(find.textContaining('folder picker unavailable'), findsOneWidget);
      expect(_addAction(tester), isNotNull);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'image-folder choice dispatches to the image picker and cancelling the chooser imports nothing',
    (tester) async {
      final documents = _DocumentFolderPicker();
      final images = _DocumentFolderPicker()
        ..candidate = LocalPublicationCandidate(
          fileName: 'Images.cbz',
          location: Uri.file('/temporary/Images.cbz'),
        );
      final importer = _DocumentImporter();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            memoryWifiTransferOverride,
            mediaOverlayPlaybackProvider.overrideWith(
              (ref) => Stream.value(const MediaOverlayPlayback()),
            ),
            audioPlaybackProvider.overrideWith(
              (ref) => Stream.value(const AudioPlayback()),
            ),
            publicationRepositoryProvider.overrideWithValue(
              _EmptyPublicationRepository(),
            ),
            bookCollectionRepositoryProvider.overrideWithValue(
              _EmptyBookCollectionRepository(),
            ),
            appSettingsRepositoryProvider.overrideWithValue(
              const _FixedAppSettingsRepository(AppSettings()),
            ),
            localDocumentFolderPickerProvider.overrideWithValue(documents),
            localImageFolderPickerProvider.overrideWithValue(images),
            localPublicationImporterProvider.overrideWithValue(importer),
          ],
          child: const FbooksApp(),
        ),
      );
      await tester.pumpAndSettle();
      await _openAddBooks(tester);
      await tester.pump(const Duration(milliseconds: 350));
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(images.calls, 0);
      expect(importer.received, isEmpty);
      await _openAddBooks(tester);
      await tester.pump(const Duration(milliseconds: 350));
      await tester.tap(find.text('Import image folder'));
      await tester.pumpAndSettle();
      expect(documents.calls, 0);
      expect(images.calls, 1);
      expect(importer.received.single.single, images.candidate);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'unified source navigation preserves search across tabs and responsive shells',
    (tester) async {
      final server = LibrarySource(
        id: 'server',
        kind: LibrarySourceKind.mansou,
        name: 'Server',
        endpoint: Uri.parse('https://server.test/'),
      );
      final catalog = FakeSourceCatalog()
        ..onSearch = (request, _) => Stream.value(
          CatalogSearchGroup(
            id: 'server:comic:source',
            source: server,
            label: 'Comic source',
            books: [
              CatalogBook(
                source: server,
                sourceKey: 'source',
                key: 'book',
                title: 'Search result',
                format: PublicationFormat.comicArchive,
              ),
            ],
          ),
        );
      await _setWindowSize(tester, const Size(390, 844));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            memoryWifiTransferOverride,
            mediaOverlayPlaybackProvider.overrideWith(
              (ref) => Stream.value(const MediaOverlayPlayback()),
            ),
            audioPlaybackProvider.overrideWith(
              (ref) => Stream.value(const AudioPlayback()),
            ),
            librarySourcesProvider.overrideWith((ref) async => [server]),
            publicationRepositoryProvider.overrideWithValue(
              _EmptyPublicationRepository(),
            ),
            bookCollectionRepositoryProvider.overrideWithValue(
              _EmptyBookCollectionRepository(),
            ),
            appSettingsRepositoryProvider.overrideWithValue(
              const _FixedAppSettingsRepository(AppSettings()),
            ),
            sourceCatalogProvider.overrideWithValue(catalog),
            searchScopeRepositoryProvider.overrideWithValue(
              MemorySearchScope(),
            ),
            searchHistoryRepositoryProvider.overrideWithValue(
              MemorySearchHistory(),
            ),
          ],
          child: const FbooksApp(),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).destinations,
        hasLength(5),
      );
      await tester.tap(find.text('Search'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'query');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(find.text('Search result'), findsOneWidget);
      await tester.tap(find.text('Browse'));
      await tester.pumpAndSettle();
      expect(find.text('Server'), findsNothing);
      await tester.tap(find.text('Search'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'query',
      );
      for (final width in [800.0, 1280.0, 390.0]) {
        await _setWindowSize(tester, Size(width, 844));
        await tester.pumpAndSettle();
        expect(find.text('Search result'), findsOneWidget);
        expect(
          tester.widget<TextField>(find.byType(TextField)).controller!.text,
          'query',
        );
        expect(tester.takeException(), isNull);
      }
      expect(catalog.requests, hasLength(1));
    },
  );
  for (final groupingWidth in [320.0, 390.0]) {
    testWidgets(
      'ordinary grouping persists across a new app scope while audio stays grouped at $groupingWidth',
      (tester) async {
        SharedPreferences.setMockInitialValues({'app.locale': 'en'});
        await _setWindowSize(tester, Size(groupingWidth, 844));
        const source = LibrarySource(
          id: 'local',
          kind: LibrarySourceKind.local,
          name: 'Local',
        );
        final books = [
          for (final format in [
            PublicationFormat.audio,
            PublicationFormat.epub,
          ])
            for (var volume = 1; volume <= 2; volume++)
              Publication(
                id: '${format.name}-$volume',
                source: source,
                title: '${format.name} volume $volume',
                format: format,
                series: 'Saga',
                seriesNumber: '$volume',
              ),
        ];
        Future<void> open(int generation) async {
          await tester.pumpWidget(
            ProviderScope(
              key: ValueKey(generation),
              overrides: [
                memoryWifiTransferOverride,
                pendingBackupRestoresProvider.overrideWith(
                  (ref) => Stream.value(0),
                ),
                speechPlaybackProvider.overrideWith(
                  (ref) => Stream.value(const SpeechPlayback()),
                ),
                mediaOverlayPlaybackProvider.overrideWith(
                  (ref) => Stream.value(const MediaOverlayPlayback()),
                ),
                audioPlaybackProvider.overrideWith(
                  (ref) => Stream.value(const AudioPlayback()),
                ),
                publicationRepositoryProvider.overrideWithValue(
                  _FixedPublicationRepository(books),
                ),
                readingProgressRepositoryProvider.overrideWithValue(
                  _EmptyReadingProgressRepository(),
                ),
                bookCollectionRepositoryProvider.overrideWithValue(
                  _EmptyBookCollectionRepository(),
                ),
                librarySourcesProvider.overrideWith((ref) async => [source]),
              ],
              child: const FbooksApp(),
            ),
          );
          await tester.pumpAndSettle();
        }

        await open(1);
        expect(find.byType(PublicationGroupEntry), findsOneWidget);
        if (groupingWidth < 360) {
          await tester.tap(find.byTooltip('Filter and sort'));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const Key('library-book-grouping-menu')));
        } else {
          await tester.tap(find.byKey(const Key('library-book-grouping')));
        }
        await tester.pumpAndSettle();
        expect(find.byType(PublicationGroupEntry), findsNWidgets(2));
        expect(
          (await SharedPreferences.getInstance()).getBool(
            'app.group-books-by-series',
          ),
          isTrue,
        );
        await tester.pumpWidget(const SizedBox());
        await open(2);
        expect(find.byType(PublicationGroupEntry), findsNWidgets(2));
        if (groupingWidth < 360) {
          await tester.tap(find.byTooltip('Filter and sort'));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const Key('library-book-grouping-menu')));
        } else {
          await tester.tap(find.byKey(const Key('library-book-grouping')));
        }
        await tester.pumpAndSettle();
        expect(find.byType(PublicationGroupEntry), findsOneWidget);
        expect(
          (await SharedPreferences.getInstance()).getBool(
            'app.group-books-by-series',
          ),
          isFalse,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }
  testWidgets('shows the empty library landing page', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          memoryWifiTransferOverride,
          mediaOverlayPlaybackProvider.overrideWith(
            (ref) => Stream.value(const MediaOverlayPlayback()),
          ),
          audioPlaybackProvider.overrideWith(
            (ref) => Stream.value(const AudioPlayback()),
          ),
          publicationRepositoryProvider.overrideWithValue(
            _EmptyPublicationRepository(),
          ),
          bookCollectionRepositoryProvider.overrideWithValue(
            _EmptyBookCollectionRepository(),
          ),
        ],
        child: const FbooksApp(),
      ),
    );
    await tester.pump();

    expect(find.text('Library'), findsOneWidget);
    expect(find.text('Your library will appear here.'), findsOneWidget);
    expect(tester.getSize(find.byKey(const Key('desktop-sidebar'))).width, 64);
    expect(find.byType(NavigationRail), findsNothing);
  });

  testWidgets('uses the persisted Chinese locale for app navigation', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          memoryWifiTransferOverride,
          mediaOverlayPlaybackProvider.overrideWith(
            (ref) => Stream.value(const MediaOverlayPlayback()),
          ),
          audioPlaybackProvider.overrideWith(
            (ref) => Stream.value(const AudioPlayback()),
          ),
          publicationRepositoryProvider.overrideWithValue(
            _EmptyPublicationRepository(),
          ),
          bookCollectionRepositoryProvider.overrideWithValue(
            _EmptyBookCollectionRepository(),
          ),
          appSettingsRepositoryProvider.overrideWithValue(
            _FixedAppSettingsRepository(
              const AppSettings(locale: Locale('zh')),
            ),
          ),
        ],
        child: const FbooksApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('书库'), findsOneWidget);
    expect(find.text('你的书库将在这里显示。'), findsOneWidget);
  });

  testWidgets('uses the desktop library shell in a wide window', (
    tester,
  ) async {
    await _setWindowSize(tester, const Size(1200, 800));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          memoryWifiTransferOverride,
          mediaOverlayPlaybackProvider.overrideWith(
            (ref) => Stream.value(const MediaOverlayPlayback()),
          ),
          audioPlaybackProvider.overrideWith(
            (ref) => Stream.value(const AudioPlayback()),
          ),
          publicationRepositoryProvider.overrideWithValue(
            _EmptyPublicationRepository(),
          ),
          bookCollectionRepositoryProvider.overrideWithValue(
            _EmptyBookCollectionRepository(),
          ),
        ],
        child: const FbooksApp(),
      ),
    );
    await tester.pump();

    expect(find.text('Your library'), findsOneWidget);
    expect(find.text('fBooks'), findsOneWidget);
    expect(find.byKey(const Key('brand-logo')), findsOneWidget);
    expect(find.text('Collections'), findsOneWidget);
    expect(find.byTooltip('Add books'), findsOneWidget);
  });

  testWidgets('wide mobile import action avoids system touch regions', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await _setWindowSize(tester, const Size(1280, 800));
    tester.view.padding = const FakeViewPadding(
      top: 42,
      bottom: 24,
      left: 12,
      right: 8,
    );
    tester.view.viewPadding = tester.view.padding;
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewPadding);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          memoryWifiTransferOverride,
          pendingBackupRestoresProvider.overrideWith((ref) => Stream.value(0)),
          speechPlaybackProvider.overrideWith(
            (ref) => Stream.value(const SpeechPlayback()),
          ),
          mediaOverlayPlaybackProvider.overrideWith(
            (ref) => Stream.value(const MediaOverlayPlayback()),
          ),
          audioPlaybackProvider.overrideWith(
            (ref) => Stream.value(const AudioPlayback()),
          ),
          publicationRepositoryProvider.overrideWithValue(
            _EmptyPublicationRepository(),
          ),
          bookCollectionRepositoryProvider.overrideWithValue(
            _EmptyBookCollectionRepository(),
          ),
          appSettingsRepositoryProvider.overrideWithValue(
            _FixedAppSettingsRepository(
              const AppSettings(locale: Locale('en')),
            ),
          ),
        ],
        child: const FbooksApp(),
      ),
    );
    await tester.pumpAndSettle();

    final action = find.byTooltip('Add books');
    final bounds = tester.getRect(action);
    expect(bounds.top, greaterThanOrEqualTo(42));
    expect(bounds.right, lessThanOrEqualTo(1280 - 8));
    await tester.tap(action);
    await tester.pumpAndSettle();
    expect(find.text('Local files'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'compact landscape sidebar keeps controls outside system insets',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await _setWindowSize(tester, const Size(914, 411));
      tester.view.padding = const FakeViewPadding(
        top: 40,
        bottom: 16,
        left: 40,
        right: 12,
      );
      tester.view.viewPadding = tester.view.padding;
      addTearDown(tester.view.resetPadding);
      addTearDown(tester.view.resetViewPadding);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            memoryWifiTransferOverride,
            pendingBackupRestoresProvider.overrideWith(
              (ref) => Stream.value(0),
            ),
            speechPlaybackProvider.overrideWith(
              (ref) => Stream.value(const SpeechPlayback()),
            ),
            mediaOverlayPlaybackProvider.overrideWith(
              (ref) => Stream.value(const MediaOverlayPlayback()),
            ),
            audioPlaybackProvider.overrideWith(
              (ref) => Stream.value(const AudioPlayback()),
            ),
            publicationRepositoryProvider.overrideWithValue(
              _FixedPublicationRepository(const [
                Publication(
                  id: 'edge-fixture',
                  source: LibrarySource(
                    id: 'local',
                    kind: LibrarySourceKind.local,
                    name: 'Local',
                  ),
                  title: 'Edge fixture',
                  format: PublicationFormat.comicArchive,
                ),
              ]),
            ),
            bookCollectionRepositoryProvider.overrideWithValue(
              _EmptyBookCollectionRepository(),
            ),
            appSettingsRepositoryProvider.overrideWithValue(
              _FixedAppSettingsRepository(
                const AppSettings(locale: Locale('en')),
              ),
            ),
          ],
          child: const FbooksApp(),
        ),
      );
      await tester.pumpAndSettle();

      final sidebar = find.byKey(const Key('desktop-sidebar'));
      expect(tester.takeException(), isNull);
      expect(tester.getRect(sidebar).left, greaterThanOrEqualTo(40));
      expect(tester.getSize(sidebar).width, 64);
      final library = find.byTooltip('Library');
      expect(tester.getSize(library).width, greaterThanOrEqualTo(24));
      expect(tester.getRect(library).left, greaterThanOrEqualTo(40));
      final toggle = find.byKey(const Key('sidebar-brand-toggle'));
      expect(tester.getRect(toggle).bottom, lessThanOrEqualTo(411 - 16));
      await tester.tap(find.byTooltip('Expand sidebar'));
      await tester.pumpAndSettle();
      expect(tester.getSize(sidebar).width, 216);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('Collapse sidebar'));
      await tester.pumpAndSettle();
      expect(tester.getSize(sidebar).width, 64);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'short empty library preserves sidebar controls and scrolls its message',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await _setWindowSize(tester, const Size(914, 411));
      tester.view.padding = const FakeViewPadding(
        top: 40,
        bottom: 16,
        left: 40,
        right: 12,
      );
      tester.view.viewPadding = tester.view.padding;
      addTearDown(tester.view.resetPadding);
      addTearDown(tester.view.resetViewPadding);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            memoryWifiTransferOverride,
            pendingBackupRestoresProvider.overrideWith(
              (ref) => Stream.value(0),
            ),
            speechPlaybackProvider.overrideWith(
              (ref) => Stream.value(const SpeechPlayback()),
            ),
            mediaOverlayPlaybackProvider.overrideWith(
              (ref) => Stream.value(const MediaOverlayPlayback()),
            ),
            audioPlaybackProvider.overrideWith(
              (ref) => Stream.value(const AudioPlayback()),
            ),
            publicationRepositoryProvider.overrideWithValue(
              _EmptyPublicationRepository(),
            ),
            bookCollectionRepositoryProvider.overrideWithValue(
              _EmptyBookCollectionRepository(),
            ),
            appSettingsRepositoryProvider.overrideWithValue(
              _FixedAppSettingsRepository(
                const AppSettings(locale: Locale('en')),
              ),
            ),
          ],
          child: const FbooksApp(),
        ),
      );
      await tester.pumpAndSettle();

      final sidebar = find.byKey(const Key('desktop-sidebar'));
      expect(tester.takeException(), isNull);
      expect(tester.getRect(sidebar).left, greaterThanOrEqualTo(40));
      expect(tester.getSize(sidebar).width, 64);
      final library = find.byTooltip('Library');
      expect(tester.getSize(library).width, greaterThanOrEqualTo(24));
      expect(tester.getRect(library).left, greaterThanOrEqualTo(40));
      final toggle = find.byKey(const Key('sidebar-brand-toggle'));
      expect(tester.getRect(toggle).bottom, lessThanOrEqualTo(411 - 16));
      await tester.tap(find.byTooltip('Expand sidebar'));
      await tester.pumpAndSettle();
      expect(tester.getSize(sidebar).width, 216);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('Collapse sidebar'));
      await tester.pumpAndSettle();
      expect(tester.getSize(sidebar).width, 64);
      final message = find.text(
        'Start by importing a local publication or connecting an OPDS source.',
      );
      await tester.ensureVisible(message);
      await tester.pumpAndSettle();
      expect(message.hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('keeps library actions beside window controls across widths', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    try {
      await _setWindowSize(tester, const Size(1199, 800));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            memoryWifiTransferOverride,
            mediaOverlayPlaybackProvider.overrideWith(
              (ref) => Stream.value(const MediaOverlayPlayback()),
            ),
            audioPlaybackProvider.overrideWith(
              (ref) => Stream.value(const AudioPlayback()),
            ),
            publicationRepositoryProvider.overrideWithValue(
              _EmptyPublicationRepository(),
            ),
            bookCollectionRepositoryProvider.overrideWithValue(
              _EmptyBookCollectionRepository(),
            ),
          ],
          child: const FbooksApp(),
        ),
      );

      for (final width in [1199.0, 1200.0, 1600.0, 1024.0, 800.0, 390.0]) {
        await _setWindowSize(tester, Size(width, 800));
        await tester.pumpAndSettle();
        final close = find.byKey(const Key('window-close'));
        expect(close, findsOneWidget);
        expect(tester.getRect(close).top, 0);
        if (width >= 1200) {
          expect(
            tester.getCenter(find.byTooltip('Add books')).dy,
            tester.getCenter(close).dy,
          );
        }
        expect(tester.takeException(), isNull);
      }
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('keeps macOS controls at the left window edge across widths', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    try {
      await _setWindowSize(tester, const Size(1199, 800));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            memoryWifiTransferOverride,
            mediaOverlayPlaybackProvider.overrideWith(
              (ref) => Stream.value(const MediaOverlayPlayback()),
            ),
            audioPlaybackProvider.overrideWith(
              (ref) => Stream.value(const AudioPlayback()),
            ),
            publicationRepositoryProvider.overrideWithValue(
              _EmptyPublicationRepository(),
            ),
            bookCollectionRepositoryProvider.overrideWithValue(
              _EmptyBookCollectionRepository(),
            ),
          ],
          child: const FbooksApp(),
        ),
      );

      for (final width in [1199.0, 1200.0, 1600.0, 1024.0, 800.0, 390.0]) {
        await _setWindowSize(tester, Size(width, 800));
        await tester.pumpAndSettle();
        final close = find.byKey(const Key('window-close'));
        expect(close, findsOneWidget);
        expect(tester.getRect(close).left, lessThan(30));
        expect(tester.getRect(close).top, 8);
        expect(
          tester.getCenter(close).dx,
          lessThan(
            tester.getCenter(find.byKey(const Key('window-minimize'))).dx,
          ),
        );
        expect(
          tester.getCenter(find.byKey(const Key('window-minimize'))).dx,
          lessThan(
            tester.getCenter(find.byKey(const Key('window-maximize'))).dx,
          ),
        );
        if (width >= 1200) {
          expect(
            tester.getCenter(find.byTooltip('Add books')).dy,
            tester.getCenter(close).dy,
          );
        }
        expect(tester.takeException(), isNull);
      }
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('switches between desktop and compact library layouts', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    try {
      await _setWindowSize(tester, const Size(1200, 800));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            memoryWifiTransferOverride,
            mediaOverlayPlaybackProvider.overrideWith(
              (ref) => Stream.value(const MediaOverlayPlayback()),
            ),
            audioPlaybackProvider.overrideWith(
              (ref) => Stream.value(const AudioPlayback()),
            ),
            publicationRepositoryProvider.overrideWithValue(
              _EmptyPublicationRepository(),
            ),
            bookCollectionRepositoryProvider.overrideWithValue(
              _EmptyBookCollectionRepository(),
            ),
          ],
          child: const FbooksApp(),
        ),
      );
      await tester.pumpAndSettle();
      final sidebar = tester.getRect(find.byKey(const Key('desktop-sidebar')));
      expect(sidebar.top, 0);
      expect(sidebar.bottom, 800);
      expect(sidebar.width, 216);
      final libraryButton = find
          .ancestor(of: find.text('Library'), matching: find.byType(InkWell))
          .first;
      expect(tester.getSize(libraryButton).height, 36);

      final brand = find.byKey(const Key('sidebar-brand-toggle'));
      expect(tester.getRect(brand).bottom, greaterThan(750));
      await tester.tap(brand);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 90));
      expect(tester.takeException(), isNull);
      await tester.pumpAndSettle();
      expect(
        tester.getSize(find.byKey(const Key('desktop-sidebar'))).width,
        64,
      );
      expect(find.byTooltip('Expand sidebar'), findsOneWidget);
      expect(find.text('fBooks'), findsNothing);
      await tester.tap(find.byTooltip('Collections'));
      await tester.pumpAndSettle();
      expect(find.text('Created collections 0'), findsOneWidget);

      await _setWindowSize(tester, const Size(800, 800));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('window-close')), findsOneWidget);
      expect(find.byType(NavigationRail), findsNothing);
      expect(find.byType(NavigationBar), findsNothing);
      expect(
        tester.getSize(find.byKey(const Key('desktop-sidebar'))).width,
        64,
      );
      await tester.tap(find.byTooltip('Collections'));
      await tester.pumpAndSettle();
      expect(find.text('Created collections 0'), findsOneWidget);

      await _setWindowSize(tester, const Size(1024, 800));
      await tester.pumpAndSettle();
      expect(find.byType(NavigationRail), findsNothing);
      expect(
        tester.getSize(find.byKey(const Key('desktop-sidebar'))).width,
        64,
      );
      expect(tester.takeException(), isNull);

      await _setWindowSize(tester, const Size(1200, 800));
      await tester.pumpAndSettle();
      expect(
        tester.getSize(find.byKey(const Key('desktop-sidebar'))).width,
        64,
      );
      await tester.tap(find.byTooltip('Expand sidebar'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 90));
      expect(tester.takeException(), isNull);
      await tester.pumpAndSettle();
      expect(
        tester.getSize(find.byKey(const Key('desktop-sidebar'))).width,
        216,
      );
      expect(find.text('Created collections 0'), findsOneWidget);

      await _setWindowSize(tester, const Size(420, 800));
      await tester.pumpAndSettle();
      expect(find.byType(NavigationRail), findsNothing);
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        1,
      );
      expect(tester.takeException(), isNull);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('shows the local diagnostics directory in settings', (
    tester,
  ) async {
    await _setWindowSize(tester, const Size(1200, 800));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          memoryWifiTransferOverride,
          pendingBackupRestoresProvider.overrideWith((ref) => Stream.value(0)),
          mediaOverlayPlaybackProvider.overrideWith(
            (ref) => Stream.value(const MediaOverlayPlayback()),
          ),
          audioPlaybackProvider.overrideWith(
            (ref) => Stream.value(const AudioPlayback()),
          ),
          publicationRepositoryProvider.overrideWithValue(
            _EmptyPublicationRepository(),
          ),
          bookCollectionRepositoryProvider.overrideWithValue(
            _EmptyBookCollectionRepository(),
          ),
          appLogDirectoryProvider.overrideWithValue('/diagnostics/fbooks/logs'),
          appSettingsRepositoryProvider.overrideWithValue(
            _FixedAppSettingsRepository(
              const AppSettings(themeMode: ThemeMode.system),
            ),
          ),
        ],
        child: const FbooksApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Settings').first);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Log directory'),
      300,
      scrollable: find
          .descendant(
            of: find.byKey(const Key('primary-content-surface')),
            matching: find.byType(Scrollable),
          )
          .last,
    );

    expect(find.text('Log directory'), findsOneWidget);
    expect(find.text('Log level'), findsOneWidget);
    expect(
      find.text('Tap to copy the path for local diagnostics.'),
      findsOneWidget,
    );
  });

  testWidgets(
    'aligns library, collections, sources and settings across window sizes',
    (tester) async {
      await _setWindowSize(tester, const Size(1280, 820));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            memoryWifiTransferOverride,
            pendingBackupRestoresProvider.overrideWith(
              (ref) => Stream.value(0),
            ),
            mediaOverlayPlaybackProvider.overrideWith(
              (ref) => Stream.value(const MediaOverlayPlayback()),
            ),
            audioPlaybackProvider.overrideWith(
              (ref) => Stream.value(const AudioPlayback()),
            ),
            librarySourcesProvider.overrideWith((ref) async => []),
            publicationRepositoryProvider.overrideWithValue(
              _EmptyPublicationRepository(),
            ),
            bookCollectionRepositoryProvider.overrideWithValue(
              _EmptyBookCollectionRepository(),
            ),
            appLogDirectoryProvider.overrideWithValue(
              '/diagnostics/fbooks/logs',
            ),
            appSettingsRepositoryProvider.overrideWithValue(
              const _FixedAppSettingsRepository(AppSettings()),
            ),
          ],
          child: const FbooksApp(),
        ),
      );
      await tester.pumpAndSettle();
      final libraryBounds = tester.getRect(
        find.byKey(const Key('library-filter-controls')),
      );
      await tester.tap(find.text('Browse'));
      await tester.pumpAndSettle();
      final pluginBounds = tester.getRect(
        find.byKey(const Key('browse-header')),
      );
      expect(pluginBounds.left, libraryBounds.left);
      expect(pluginBounds.right, libraryBounds.right);
      await tester.tap(find.byKey(const Key('sidebar-brand-toggle')));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Collections'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('sidebar-brand-toggle')));
      await tester.pumpAndSettle();
      final collectionHeading = tester.getRect(
        find.byKey(const Key('collection-overview-heading')),
      );
      expect(collectionHeading.left, libraryBounds.left);
      expect(collectionHeading.right, libraryBounds.right);
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      final firstCard = find.byType(Card).at(1);
      expect(tester.getRect(firstCard).left, pluginBounds.left);
      expect(tester.getRect(firstCard).right, pluginBounds.right);

      for (final width in [1280.0, 1024.0, 390.0]) {
        await _setWindowSize(tester, Size(width, 820));
        await tester.pumpAndSettle();
        final pageBounds = tester.getRect(find.byType(SettingsPage));
        final cardBounds = tester.getRect(firstCard);
        final padding = width >= 1200 ? 24 : 16;
        expect(cardBounds.left, pageBounds.left + padding);
        expect(cardBounds.right, pageBounds.right - padding);
        expect(
          tester.getTopLeft(find.text('Appearance')).dx,
          cardBounds.left + (width < 600 ? 12 : 16),
        );
        final pageTitle = find.descendant(
          of: find.byType(SettingsPage),
          matching: find.text('Settings'),
        );
        expect(pageTitle, width >= 1200 ? findsOneWidget : findsNothing);
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'aligns source cards with source filter across sidebar and window sizes',
    (tester) async {
      await _setWindowSize(tester, const Size(1280, 820));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            memoryWifiTransferOverride,
            pendingBackupRestoresProvider.overrideWith(
              (ref) => Stream.value(0),
            ),
            mediaOverlayPlaybackProvider.overrideWith(
              (ref) => Stream.value(const MediaOverlayPlayback()),
            ),
            audioPlaybackProvider.overrideWith(
              (ref) => Stream.value(const AudioPlayback()),
            ),
            librarySourcesProvider.overrideWith((ref) async => []),
            publicationRepositoryProvider.overrideWithValue(
              _EmptyPublicationRepository(),
            ),
            bookCollectionRepositoryProvider.overrideWithValue(
              _EmptyBookCollectionRepository(),
            ),
            appSettingsRepositoryProvider.overrideWithValue(
              _FixedAppSettingsRepository(
                const AppSettings(locale: Locale('zh')),
              ),
            ),
          ],
          child: const FbooksApp(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('设置'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('管理书源'));
      await tester.pumpAndSettle();
      final search = find.byType(TextField);
      final firstCard = find.widgetWithText(FilledButton, '添加书源');
      expect(tester.widget<TextField>(search).decoration!.hintText, '搜索书源');
      expect(firstCard, findsOneWidget);
      for (final width in [1280.0, 1024.0, 390.0]) {
        await _setWindowSize(tester, Size(width, 820));
        await tester.pumpAndSettle();
        expect(tester.getRect(search).width, greaterThan(250));
        expect(tester.takeException(), isNull);
      }
      await tester.enterText(search, 'OPDS');
      await tester.pumpAndSettle();
      expect(find.text('没有找到相关作品'), findsOneWidget);
      expect(find.text('本地文件'), findsNothing);
      await tester.enterText(search, 'no-match');
      await tester.pumpAndSettle();
      expect(find.text('没有找到相关作品'), findsOneWidget);
    },
  );

  testWidgets('uses a dark surface for every desktop primary page', (
    tester,
  ) async {
    await _setWindowSize(tester, const Size(1200, 800));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          memoryWifiTransferOverride,
          pendingBackupRestoresProvider.overrideWith((ref) => Stream.value(0)),
          mediaOverlayPlaybackProvider.overrideWith(
            (ref) => Stream.value(const MediaOverlayPlayback()),
          ),
          audioPlaybackProvider.overrideWith(
            (ref) => Stream.value(const AudioPlayback()),
          ),
          librarySourcesProvider.overrideWith((ref) async => []),
          publicationRepositoryProvider.overrideWithValue(
            _EmptyPublicationRepository(),
          ),
          bookCollectionRepositoryProvider.overrideWithValue(
            _EmptyBookCollectionRepository(),
          ),
          appSettingsRepositoryProvider.overrideWithValue(
            _FixedAppSettingsRepository(
              const AppSettings(themeMode: ThemeMode.dark),
            ),
          ),
        ],
        child: const FbooksApp(),
      ),
    );
    await tester.pumpAndSettle();

    final primarySurface = tester.widget<Material>(
      find.byKey(const Key('primary-content-surface')),
    );
    expect(primarySurface.color, const Color(0xFF242424));
    _expectDarkTheme(tester, find.text('Your library'));

    await tester.tap(
      find.byKey(const Key('sidebar-collection-system:reading-list')),
    );
    await tester.pumpAndSettle();
    _expectDarkTheme(tester, find.text('Read later').first);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Browse').first);
    await tester.pumpAndSettle();
    _expectDarkTheme(tester, find.text('Browse').last);

    await tester.tap(find.text('Settings').first);
    await tester.pumpAndSettle();
    _expectDarkTheme(tester, find.text('Settings').last);
  });

  testWidgets(
    'keeps collection navigation consistent across sidebar and window sizes',
    (tester) async {
      await _setWindowSize(tester, const Size(1200, 800));
      final collection = BookCollection(
        id: 'weekend-reads',
        name: 'Weekend reads',
        kind: BookCollectionKind.custom,
        description: 'Books for the weekend.',
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      );
      const book = Publication(
        id: 'bobby',
        source: LibrarySource(
          id: 'local-library',
          kind: LibrarySourceKind.local,
          name: 'Local library',
        ),
        title: 'Bobby Make-Believe',
        format: PublicationFormat.comicArchive,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            memoryWifiTransferOverride,
            mediaOverlayPlaybackProvider.overrideWith(
              (ref) => Stream.value(const MediaOverlayPlayback()),
            ),
            audioPlaybackProvider.overrideWith(
              (ref) => Stream.value(const AudioPlayback()),
            ),
            readingProgressRepositoryProvider.overrideWithValue(
              _EmptyReadingProgressRepository(),
            ),
            publicationRepositoryProvider.overrideWithValue(
              _FixedPublicationRepository(const [book]),
            ),
            bookCollectionRepositoryProvider.overrideWithValue(
              _FixedBookCollectionRepository(
                collections: [collection],
                memberships: const {
                  'weekend-reads': ['bobby'],
                },
              ),
            ),
          ],
          child: const FbooksApp(),
        ),
      );
      await tester.pumpAndSettle();

      final collectionItem = find.byKey(
        const Key('sidebar-collection-weekend-reads'),
      );
      expect(collectionItem, findsOneWidget);
      expect(find.byTooltip('Collapse collections'), findsOneWidget);

      await tester.tap(collectionItem);
      await tester.pumpAndSettle();

      expect(find.byType(BookCollectionDetailPage), findsNothing);
      expect(find.byType(BookCollectionDetailContent), findsOneWidget);
      expect(find.byKey(const Key('desktop-sidebar')), findsOneWidget);
      for (final width in [1200.0, 900.0, 390.0, 1200.0]) {
        await _setWindowSize(tester, Size(width, 844));
        await tester.pumpAndSettle();
        expect(find.byType(AppBar), findsOneWidget);
        expect(find.byType(SliverAppBar), findsNothing);
        final title = find.descendant(
          of: find.byType(AppBar),
          matching: find.text('Weekend reads'),
        );
        expect(title, findsOneWidget);
        expect(
          tester.getCenter(title).dy,
          tester.getCenter(find.byKey(const Key('window-close'))).dy,
        );
        expect(find.byType(BackButton), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
      expect(find.text('Bobby Make-Believe'), findsOneWidget);
      expect(find.byTooltip('Select books'), findsOneWidget);
      expect(find.byTooltip('Filter and sort'), findsOneWidget);
      expect(find.byTooltip('Add books'), findsOneWidget);
      expect(
        tester
            .getSemantics(collectionItem)
            .flagsCollection
            .isSelected
            .toBoolOrNull(),
        isTrue,
      );

      // 分组箭头只改变子列表，详情及全局边栏保持可用。
      await tester.tap(find.byTooltip('Collapse collections'));
      await tester.pumpAndSettle();
      expect(collectionItem, findsNothing);
      expect(find.byType(BookCollectionDetailContent), findsOneWidget);
      await tester.tap(find.byKey(const Key('sidebar-brand-toggle')));
      await tester.pumpAndSettle();
      expect(find.byType(BookCollectionDetailContent), findsOneWidget);
      await tester.tap(find.byKey(const Key('sidebar-brand-toggle')));
      await tester.pumpAndSettle();
      expect(collectionItem, findsNothing);
      expect(find.byTooltip('Expand collections'), findsOneWidget);
      expect(find.byType(BookCollectionDetailContent), findsOneWidget);

      // 展开时点击标题进入总览，分组继续保持收起。
      await tester.tap(find.text('Collections').first);
      await tester.pumpAndSettle();
      expect(find.text('Created collections 1'), findsOneWidget);
      expect(collectionItem, findsNothing);
      await tester.tap(find.byTooltip('Expand collections'));
      await tester.pumpAndSettle();
      expect(collectionItem, findsOneWidget);
      expect(find.text('Created collections 1'), findsOneWidget);

      // 总览卡片也在主内容区打开详情，返回按钮回到总览。
      await tester.tap(find.byKey(const Key('collection-card-weekend-reads')));
      await tester.pumpAndSettle();
      expect(find.byType(BookCollectionDetailPage), findsNothing);
      expect(find.byType(BookCollectionDetailContent), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('Created collections 1'), findsOneWidget);

      await tester.tap(collectionItem);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('sidebar-brand-toggle')));
      await tester.pumpAndSettle();
      expect(find.byType(BookCollectionDetailContent), findsOneWidget);
      await tester.tap(find.byTooltip('Collections'));
      await tester.pumpAndSettle();
      expect(find.text('Created collections 1'), findsOneWidget);

      // 平板宽度保留边栏与详情，手机从总览进入独立详情页。
      await _setWindowSize(tester, const Size(900, 800));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('system-collection-system:reading-list')),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('desktop-sidebar')), findsOneWidget);
      expect(find.byType(BookCollectionDetailPage), findsNothing);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await _setWindowSize(tester, const Size(390, 844));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('system-collection-system:reading-list')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(BookCollectionDetailPage), findsOneWidget);
      expect(find.byType(AppBar), findsOneWidget);
      expect(find.byType(SliverAppBar), findsNothing);
      final title = find.descendant(
        of: find.byType(AppBar),
        matching: find.text('Read later'),
      );
      expect(title, findsOneWidget);
      expect(
        tester.getCenter(title).dy,
        tester.getCenter(find.byKey(const Key('window-close'))).dy,
      );
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Created collections 1'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets('renders an imported book in a medium desktop window', (
    tester,
  ) async {
    await _setWindowSize(tester, const Size(900, 800));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          memoryWifiTransferOverride,
          mediaOverlayPlaybackProvider.overrideWith(
            (ref) => Stream.value(const MediaOverlayPlayback()),
          ),
          audioPlaybackProvider.overrideWith(
            (ref) => Stream.value(const AudioPlayback()),
          ),
          publicationRepositoryProvider.overrideWithValue(
            _FixedPublicationRepository(const [
              Publication(
                id: 'local-comic',
                source: LibrarySource(
                  id: 'local-library',
                  kind: LibrarySourceKind.local,
                  name: 'Local library',
                ),
                title: 'Bobby Make-Believe',
                format: PublicationFormat.comicArchive,
              ),
            ]),
          ),
          readingProgressRepositoryProvider.overrideWithValue(
            _EmptyReadingProgressRepository(),
          ),
          bookCollectionRepositoryProvider.overrideWithValue(
            _EmptyBookCollectionRepository(),
          ),
        ],
        child: const FbooksApp(),
      ),
    );
    await tester.pump();

    expect(find.text('Bobby Make-Believe'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('long press selects a book and enters selection mode', (
    tester,
  ) async {
    const book = Publication(
      id: 'gesture-book',
      source: LibrarySource(
        id: 'local-library',
        kind: LibrarySourceKind.local,
        name: 'Local library',
      ),
      title: 'Gesture Book',
      format: PublicationFormat.epub,
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          memoryWifiTransferOverride,
          mediaOverlayPlaybackProvider.overrideWith(
            (ref) => Stream.value(const MediaOverlayPlayback()),
          ),
          audioPlaybackProvider.overrideWith(
            (ref) => Stream.value(const AudioPlayback()),
          ),
          publicationRepositoryProvider.overrideWithValue(
            _FixedPublicationRepository(const [book]),
          ),
          readingProgressRepositoryProvider.overrideWithValue(
            _EmptyReadingProgressRepository(),
          ),
          bookCollectionRepositoryProvider.overrideWithValue(
            _EmptyBookCollectionRepository(),
          ),
        ],
        child: const FbooksApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.longPress(
      find.byKey(const Key('publication-card-gesture-book')),
    );
    await tester.pumpAndSettle();

    expect(find.text('1 selected'), findsOneWidget);
    expect(find.byType(Checkbox), findsOneWidget);
  });

  testWidgets('secondary click opens the single-book action menu', (
    tester,
  ) async {
    const book = Publication(
      id: 'context-book',
      source: LibrarySource(
        id: 'local-library',
        kind: LibrarySourceKind.local,
        name: 'Local library',
      ),
      title: 'Context Book',
      format: PublicationFormat.epub,
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          memoryWifiTransferOverride,
          mediaOverlayPlaybackProvider.overrideWith(
            (ref) => Stream.value(const MediaOverlayPlayback()),
          ),
          audioPlaybackProvider.overrideWith(
            (ref) => Stream.value(const AudioPlayback()),
          ),
          publicationRepositoryProvider.overrideWithValue(
            _FixedPublicationRepository(const [book]),
          ),
          readingProgressRepositoryProvider.overrideWithValue(
            _EmptyReadingProgressRepository(),
          ),
          bookCollectionRepositoryProvider.overrideWithValue(
            _EmptyBookCollectionRepository(),
          ),
        ],
        child: const FbooksApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tapAt(
      tester.getCenter(find.byKey(const Key('publication-card-context-book'))),
      buttons: kSecondaryMouseButton,
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();

    expect(find.text('Open / continue reading'), findsOneWidget);
    expect(find.text('Details'), findsOneWidget);
  });

  testWidgets(
    'uses a single-line title and places card actions beside reading percentage',
    (tester) async {
      await _setWindowSize(tester, const Size(1200, 800));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            memoryWifiTransferOverride,
            mediaOverlayPlaybackProvider.overrideWith(
              (ref) => Stream.value(const MediaOverlayPlayback()),
            ),
            audioPlaybackProvider.overrideWith(
              (ref) => Stream.value(const AudioPlayback()),
            ),
            publicationRepositoryProvider.overrideWithValue(
              _FixedPublicationRepository(const [
                Publication(
                  id: 'aligned-book',
                  source: LibrarySource(
                    id: 'local-library',
                    kind: LibrarySourceKind.local,
                    name: 'Local library',
                  ),
                  title: 'A long book title that must stay on one line with a tooltip',
                  format: PublicationFormat.epub,
                ),
              ]),
            ),
            readingProgressRepositoryProvider.overrideWithValue(
              _EmptyReadingProgressRepository(
                ReadingProgress(
                  publicationId: 'aligned-book',
                  locator: const TextOffsetLocator(
                    chapterIndex: 4,
                    offset: 500,
                  ),
                  updatedAt: DateTime(2026),
                  progression: .42,
                ),
              ),
            ),
            bookCollectionRepositoryProvider.overrideWithValue(
              _EmptyBookCollectionRepository(),
            ),
          ],
          child: const FbooksApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        tester.getTopLeft(find.byKey(const Key('desktop-library-header'))).dx,
        tester.getTopLeft(find.byKey(const Key('library-filter-controls'))).dx,
      );
      expect(
        tester
            .getTopLeft(find.byKey(const Key('publication-card-aligned-book')))
            .dx,
        tester.getTopLeft(find.byKey(const Key('library-filter-controls'))).dx,
      );
      expect(
        tester.getSize(
          find.byKey(const Key('publication-details-aligned-book')),
        ),
        const Size(32, 32),
      );
      final cardRect = tester.getRect(
        find.byKey(const Key('publication-card-aligned-book')),
      );
      final actionRect = tester.getRect(
        find.byKey(const Key('publication-details-aligned-book')),
      );
      final coverRect = tester.getRect(
        find.byKey(const Key('publication-card-cover-aligned-book')),
      );
      final progressRect = tester.getRect(
        find.byKey(const Key('publication-card-progress-aligned-book')),
      );
      expect(actionRect.top, greaterThanOrEqualTo(coverRect.bottom));
      expect(actionRect.right, closeTo(cardRect.right, .01));
      expect(actionRect.center.dy, closeTo(progressRect.center.dy, .01));
      expect(actionRect.left, greaterThanOrEqualTo(progressRect.right));
      expect(find.text('42%'), findsOneWidget);
      final title = tester.widget<Text>(
        find.byKey(const Key('publication-card-title-aligned-book')),
      );
      expect(title.maxLines, 1);
      expect(title.overflow, TextOverflow.ellipsis);
      final tooltip = find.byTooltip(title.data!);
      expect(tooltip, findsOneWidget);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(
        tester.getCenter(
          find.byKey(const Key('publication-card-title-aligned-book')),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.text(title.data!), findsNWidgets(2));
      await mouse.removePointer();
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('uses an edge-to-edge portrait cover in a narrow card', (
    tester,
  ) async {
    await _setWindowSize(tester, const Size(420, 800));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          memoryWifiTransferOverride,
          mediaOverlayPlaybackProvider.overrideWith(
            (ref) => Stream.value(const MediaOverlayPlayback()),
          ),
          audioPlaybackProvider.overrideWith(
            (ref) => Stream.value(const AudioPlayback()),
          ),
          publicationRepositoryProvider.overrideWithValue(
            _FixedPublicationRepository(const [
              Publication(
                id: 'edge-cover-book',
                source: LibrarySource(
                  id: 'local-library',
                  kind: LibrarySourceKind.local,
                  name: 'Local library',
                ),
                title: 'Edge-to-edge cover',
                format: PublicationFormat.epub,
              ),
            ]),
          ),
          readingProgressRepositoryProvider.overrideWithValue(
            _EmptyReadingProgressRepository(),
          ),
          bookCollectionRepositoryProvider.overrideWithValue(
            _EmptyBookCollectionRepository(),
          ),
        ],
        child: const FbooksApp(),
      ),
    );
    await tester.pumpAndSettle();

    final card = find.byKey(const Key('publication-card-edge-cover-book'));
    final cover = find.byKey(
      const Key('publication-card-cover-edge-cover-book'),
    );
    final cardRect = tester.getRect(card);
    final coverRect = tester.getRect(cover);

    expect(coverRect.left, closeTo(cardRect.left, .01));
    expect(coverRect.top, closeTo(cardRect.top, .01));
    expect(coverRect.width / coverRect.height, closeTo(3 / 4, .01));
    expect(cardRect.height - coverRect.height, closeTo(72, .01));
    expect(tester.takeException(), isNull);

    await _setWindowSize(tester, const Size(900, 800));
    await tester.pumpAndSettle();
    expect(tester.getSize(cover).width, greaterThanOrEqualTo(150));
    expect(tester.takeException(), isNull);

    await _setWindowSize(tester, const Size(1200, 800));
    await tester.pumpAndSettle();

    final desktopCardRect = tester.getRect(card);
    final desktopCoverRect = tester.getRect(cover);
    expect(desktopCoverRect.left, closeTo(desktopCardRect.left, .01));
    expect(desktopCoverRect.top, closeTo(desktopCardRect.top, .01));
    expect(
      desktopCoverRect.width / desktopCoverRect.height,
      closeTo(3 / 4, .01),
    );
    expect(desktopCardRect.height - desktopCoverRect.height, closeTo(72, .01));
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows the not-found page for an unknown named route', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          memoryWifiTransferOverride,
          mediaOverlayPlaybackProvider.overrideWith(
            (ref) => Stream.value(const MediaOverlayPlayback()),
          ),
          audioPlaybackProvider.overrideWith(
            (ref) => Stream.value(const AudioPlayback()),
          ),
          publicationRepositoryProvider.overrideWithValue(
            _EmptyPublicationRepository(),
          ),
        ],
        child: const FbooksApp(),
      ),
    );
    await tester.pump();

    tester.state<NavigatorState>(find.byType(Navigator)).pushNamed('/missing');
    await tester.pumpAndSettle();

    expect(find.text('This page is not in your library.'), findsOneWidget);
    expect(find.textContaining('“/missing”'), findsOneWidget);
  });

  testWidgets('searches library titles and authors', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          memoryWifiTransferOverride,
          mediaOverlayPlaybackProvider.overrideWith(
            (ref) => Stream.value(const MediaOverlayPlayback()),
          ),
          audioPlaybackProvider.overrideWith(
            (ref) => Stream.value(const AudioPlayback()),
          ),
          publicationRepositoryProvider.overrideWithValue(
            _FixedPublicationRepository(const [
              Publication(
                id: 'local-book',
                source: LibrarySource(
                  id: 'local-library',
                  kind: LibrarySourceKind.local,
                  name: 'Local library',
                ),
                title: 'The Garden',
                authors: ['Ada'],
                format: PublicationFormat.epub,
              ),
              Publication(
                id: 'remote-book',
                source: LibrarySource(
                  id: 'opds:https://books.example.org',
                  kind: LibrarySourceKind.opds,
                  name: 'Example catalog',
                ),
                title: 'Ocean Stories',
                authors: ['Grace'],
                format: PublicationFormat.text,
              ),
            ]),
          ),
          readingProgressRepositoryProvider.overrideWithValue(
            _EmptyReadingProgressRepository(),
          ),
        ],
        child: const FbooksApp(),
      ),
    );
    await tester.pump();

    expect(find.text('The Garden'), findsOneWidget);
    expect(find.text('Ocean Stories'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), 'grace');
    await tester.pump();

    expect(find.text('The Garden'), findsNothing);
    expect(find.text('Ocean Stories'), findsOneWidget);
  });

  for (final locale in ['zh', 'en']) {
    testWidgets('library category labels fit and remain reachable in $locale', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      await _setWindowSize(tester, const Size(390, 844));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            memoryWifiTransferOverride,
            mediaOverlayPlaybackProvider.overrideWith(
              (ref) => Stream.value(const MediaOverlayPlayback()),
            ),
            audioPlaybackProvider.overrideWith(
              (ref) => Stream.value(const AudioPlayback()),
            ),
            publicationRepositoryProvider.overrideWithValue(
              _EmptyPublicationRepository(),
            ),
            bookCollectionRepositoryProvider.overrideWithValue(
              _EmptyBookCollectionRepository(),
            ),
            librarySourcesProvider.overrideWith((ref) async => []),
            appSettingsRepositoryProvider.overrideWithValue(
              _FixedAppSettingsRepository(AppSettings(locale: Locale(locale))),
            ),
          ],
          child: const FbooksApp(),
        ),
      );
      await tester.pumpAndSettle();

      for (final width in [320.0, 390.0, 800.0, 1280.0, 390.0]) {
        await _setWindowSize(tester, Size(width, 844));
        await tester.pumpAndSettle();
        final labels = locale == 'zh'
            ? ['全部', '漫画', '电子书', '有声书']
            : ['All', 'Comic', 'Ebooks', 'Audiobook'];
        final dropdown = find.byKey(const Key('library-category-dropdown'));
        if (width <= 390) {
          expect(dropdown, findsOneWidget);
          expect(find.byType(TabBar), findsNothing);
        }
        if (width == 1280) {
          expect(dropdown, findsNothing);
          expect(find.byType(TabBar), findsOneWidget);
        }
        for (var index = 0; index < labels.length; index++) {
          if (dropdown.evaluate().isNotEmpty) {
            await tester.tap(dropdown);
            await tester.pumpAndSettle();
            final item = find.text(labels[index]).last;
            final paragraph = tester.renderObject<RenderParagraph>(
              find.descendant(of: item, matching: find.byType(RichText)),
            );
            expect(
              paragraph.getMaxIntrinsicWidth(double.infinity),
              lessThanOrEqualTo(paragraph.size.width + 0.01),
              reason: '${labels[index]} at width $width',
            );
            await tester.tap(item);
            await tester.pumpAndSettle();
            expect(tester.widget<DropdownButton<int>>(dropdown).value, index);
            expect(tester.takeException(), isNull);
            continue;
          }
          final tab = find.widgetWithText(Tab, labels[index]);
          final label = find.descendant(
            of: tab,
            matching: find.byType(RichText),
          );
          final paragraph = tester.renderObject<RenderParagraph>(label);
          expect(
            paragraph.getMaxIntrinsicWidth(double.infinity),
            lessThanOrEqualTo(paragraph.size.width + 0.01),
            reason: '${labels[index]} at width $width',
          );
          await tester.ensureVisible(tab);
          await tester.pumpAndSettle();
          expect(tab.hitTestable(), findsOneWidget);
          await tester.tap(tab);
          await tester.pumpAndSettle();
          expect(DefaultTabController.of(tester.element(tab)).index, index);
          expect(tester.takeException(), isNull);
        }
      }
    });
  }

  testWidgets('combines library categories and exact formats with search', (
    tester,
  ) async {
    await _setWindowSize(tester, const Size(1440, 1000));
    const source = LibrarySource(
      id: 'local-library',
      kind: LibrarySourceKind.local,
      name: 'Local library',
    );
    const books = [
      Publication(
        id: 'shared-comic',
        source: source,
        title: 'Shared comic',
        format: PublicationFormat.comicArchive,
      ),
      Publication(
        id: 'shared-epub',
        source: source,
        title: 'Shared EPUB',
        format: PublicationFormat.epub,
      ),
      Publication(
        id: 'shared-pdf',
        source: source,
        title: 'Shared PDF',
        format: PublicationFormat.pdf,
      ),
      Publication(
        id: 'shared-text',
        source: source,
        title: 'Shared TXT',
        format: PublicationFormat.text,
      ),
      Publication(
        id: 'other-epub',
        source: source,
        title: 'Other EPUB',
        format: PublicationFormat.epub,
      ),
    ];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          memoryWifiTransferOverride,
          mediaOverlayPlaybackProvider.overrideWith(
            (ref) => Stream.value(const MediaOverlayPlayback()),
          ),
          audioPlaybackProvider.overrideWith(
            (ref) => Stream.value(const AudioPlayback()),
          ),
          publicationRepositoryProvider.overrideWithValue(
            _FixedPublicationRepository(books),
          ),
          readingProgressRepositoryProvider.overrideWithValue(
            _EmptyReadingProgressRepository(),
          ),
          bookCollectionRepositoryProvider.overrideWithValue(
            _EmptyBookCollectionRepository(),
          ),
        ],
        child: const FbooksApp(),
      ),
    );
    await tester.pumpAndSettle();

    void expectBooks(Set<String> visibleIds) {
      for (final book in books) {
        expect(
          find.byKey(Key('publication-card-${book.id}')),
          visibleIds.contains(book.id) ? findsOneWidget : findsNothing,
          reason: book.title,
        );
      }
    }

    expectBooks({for (final book in books) book.id});
    await tester.enterText(find.byType(TextFormField), 'shared');
    await tester.pumpAndSettle();
    expectBooks({'shared-comic', 'shared-epub', 'shared-pdf', 'shared-text'});

    await tester.tap(find.widgetWithText(Tab, 'Comic'));
    await tester.pumpAndSettle();
    expectBooks({'shared-comic'});

    await tester.tap(find.widgetWithText(Tab, 'Ebooks'));
    await tester.pumpAndSettle();
    expectBooks({'shared-epub', 'shared-pdf', 'shared-text'});

    await tester.tap(find.widgetWithText(Tab, 'All'));
    await tester.pumpAndSettle();
    expectBooks({'shared-comic', 'shared-epub', 'shared-pdf', 'shared-text'});

    await tester.tap(find.byTooltip('Filter and sort'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Format'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.ancestor(
        of: find.text('PDF'),
        matching: find.byWidgetPredicate((widget) => widget is RadioMenuButton),
      ),
    );
    await tester.pumpAndSettle();
    expectBooks({'shared-pdf'});

    await _setWindowSize(tester, const Size(390, 844));
    await tester.pumpAndSettle();
    expectBooks({'shared-pdf'});
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller?.text,
      'shared',
    );
    final dropdown = find.byKey(const Key('library-category-dropdown'));
    expect(tester.widget<DropdownButton<int>>(dropdown).value, 2);
    await tester.tap(dropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Comic').last);
    await tester.pumpAndSettle();
    expectBooks({'shared-comic'});
    await _setWindowSize(tester, const Size(1440, 1000));
    await tester.pumpAndSettle();
    expectBooks({'shared-comic'});
    expect(
      DefaultTabController.of(tester.element(find.widgetWithText(Tab, 'Comic')))
          .index,
      1,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('source actions reach the picker and filtered local library', (
    tester,
  ) async {
    await _setWindowSize(tester, const Size(1280, 820));
    final picker = _CancelledPublicationPicker();
    const books = [
      Publication(
        id: 'local-book',
        source: LibrarySource(
          id: 'local',
          kind: LibrarySourceKind.local,
          name: 'Local',
        ),
        title: 'Local book',
        format: PublicationFormat.text,
      ),
      Publication(
        id: 'remote-book',
        source: LibrarySource(
          id: 'remote',
          kind: LibrarySourceKind.opds,
          name: 'Remote',
        ),
        title: 'Remote book',
        format: PublicationFormat.epub,
      ),
    ];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          memoryWifiTransferOverride,
          mediaOverlayPlaybackProvider.overrideWith(
            (ref) => Stream.value(const MediaOverlayPlayback()),
          ),
          audioPlaybackProvider.overrideWith(
            (ref) => Stream.value(const AudioPlayback()),
          ),
          librarySourcesProvider.overrideWith((ref) async => []),
          publicationRepositoryProvider.overrideWithValue(
            _FixedPublicationRepository(books),
          ),
          readingProgressRepositoryProvider.overrideWithValue(
            _EmptyReadingProgressRepository(),
          ),
          bookCollectionRepositoryProvider.overrideWithValue(
            _EmptyBookCollectionRepository(),
          ),
          localPublicationPickerProvider.overrideWithValue(picker),
        ],
        child: const FbooksApp(),
      ),
    );
    await tester.pumpAndSettle();
    await _openAddBooks(tester);
    await tester.tap(find.text('Local files'));
    await tester.pumpAndSettle();
    expect(picker.calls, 1);
    expect(
      find.byKey(const Key('publication-card-local-book')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('publication-card-remote-book')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}

Future<void> _setWindowSize(WidgetTester tester, Size size) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  await tester.binding.setSurfaceSize(size);
  addTearDown(() async {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    await tester.binding.setSurfaceSize(null);
  });
}

void _expectDarkTheme(WidgetTester tester, Finder finder) {
  expect(
    Theme.of(tester.element(finder)).colorScheme.brightness,
    Brightness.dark,
  );
}

class _EmptyPublicationRepository implements PublicationRepository {
  @override
  Future<void> delete(PublicationId id) => throw UnimplementedError();

  @override
  Future<Publication?> findById(PublicationId id) => throw UnimplementedError();

  @override
  Future<Publication?> findByAssetLocation(Uri location) async => null;

  @override
  Future<List<Publication>> listPublications() => Future.value(const []);

  @override
  Future<void> save(Publication publication) => throw UnimplementedError();

  @override
  Stream<List<Publication>> watchPublications() => Stream.value(const []);
}

class _FixedPublicationRepository implements PublicationRepository {
  _FixedPublicationRepository(this.publications);

  final List<Publication> publications;

  @override
  Future<void> delete(PublicationId id) => throw UnimplementedError();

  @override
  Future<Publication?> findById(PublicationId id) async =>
      publications.where((publication) => publication.id == id).firstOrNull;

  @override
  Future<Publication?> findByAssetLocation(Uri location) =>
      throw UnimplementedError();

  @override
  Future<List<Publication>> listPublications() async => publications;

  @override
  Future<void> save(Publication publication) => throw UnimplementedError();

  @override
  Stream<List<Publication>> watchPublications() => Stream.value(publications);
}

class _EmptyReadingProgressRepository implements ReadingProgressRepository {
  _EmptyReadingProgressRepository([this.initial]);

  final ReadingProgress? initial;

  @override
  Future<ReadingProgress?> load(PublicationId publicationId) async => initial;

  @override
  Future<void> save(ReadingProgress progress) async {}
}

class _EmptyBookCollectionRepository implements BookCollectionRepository {
  @override
  Future<void> setPublications(
    String collectionId,
    Set<PublicationId> publicationIds, {
    required bool included,
  }) async {
    for (final id in publicationIds) {
      if (included) {
        await addPublication(collectionId, id);
      } else {
        await removePublication(collectionId, id);
      }
    }
  }

  @override
  Future<void> addPublication(
    String collectionId,
    PublicationId publicationId,
  ) async {}

  @override
  Future<void> delete(String id) async {}

  @override
  Future<BookCollection?> findById(String id) async => null;

  @override
  Future<List<BookCollection>> listCollections() async => const [];

  @override
  Future<List<PublicationId>> listPublicationIds(String collectionId) async =>
      const [];

  @override
  Future<void> removePublication(
    String collectionId,
    PublicationId publicationId,
  ) async {}

  @override
  Future<void> createWithPublications(
    BookCollection collection,
    Set<PublicationId> publicationIds,
  ) async {
    await save(collection);
    await setPublications(collection.id, publicationIds, included: true);
  }

  @override
  Future<void> save(BookCollection collection) async {}

  @override
  Stream<List<BookCollection>> watchCollections() => Stream.value(const []);

  @override
  Stream<List<PublicationId>> watchPublicationIds(String collectionId) =>
      Stream.value(const []);
}

class _FixedBookCollectionRepository implements BookCollectionRepository {
  const _FixedBookCollectionRepository({
    required this.collections,
    required this.memberships,
  });

  final List<BookCollection> collections;
  final Map<String, List<PublicationId>> memberships;

  @override
  Future<void> setPublications(
    String collectionId,
    Set<PublicationId> publicationIds, {
    required bool included,
  }) async {
    for (final id in publicationIds) {
      if (included) {
        await addPublication(collectionId, id);
      } else {
        await removePublication(collectionId, id);
      }
    }
  }

  @override
  Future<void> addPublication(
    String collectionId,
    PublicationId publicationId,
  ) async {}

  @override
  Future<void> delete(String id) async {}

  @override
  Future<BookCollection?> findById(String id) async =>
      collections.where((collection) => collection.id == id).firstOrNull;

  @override
  Future<List<BookCollection>> listCollections() async => collections;

  @override
  Future<List<PublicationId>> listPublicationIds(String collectionId) async =>
      memberships[collectionId] ?? const [];

  @override
  Future<void> removePublication(
    String collectionId,
    PublicationId publicationId,
  ) async {}

  @override
  Future<void> createWithPublications(
    BookCollection collection,
    Set<PublicationId> publicationIds,
  ) async {
    await save(collection);
    await setPublications(collection.id, publicationIds, included: true);
  }

  @override
  Future<void> save(BookCollection collection) async {}

  @override
  Stream<List<BookCollection>> watchCollections() => Stream.value(collections);

  @override
  Stream<List<PublicationId>> watchPublicationIds(String collectionId) =>
      Stream.value(memberships[collectionId] ?? const []);
}

class _FixedAppSettingsRepository implements AppSettingsRepository {
  const _FixedAppSettingsRepository(this.settings);

  final AppSettings settings;

  @override
  Future<AppSettings> load() async => settings;

  @override
  Future<void> save(AppSettings settings) async {}
}

class _CancelledPublicationPicker implements LocalPublicationPicker {
  int calls = 0;

  @override
  Future<List<LocalPublicationCandidate>> pick() async {
    calls++;
    return [];
  }

  @override
  Future<LocalPublicationCandidate?> pickReplacement(
    PublicationFormat format,
  ) async => null;
}

class _DocumentFolderPicker
    implements LocalDocumentFolderPicker, LocalImageFolderPicker {
  int calls = 0;
  bool fail = false;
  LocalPublicationCandidate? candidate;
  @override
  Future<LocalPublicationCandidate?> pick({
    PublicationFormat? format,
    Uri? directory,
    Uri? entry,
  }) async {
    calls++;
    if (fail) throw StateError('folder picker unavailable');
    return candidate;
  }
}

class _DocumentImporter implements LocalPublicationImporter {
  final received = <List<LocalPublicationCandidate>>[];
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
  @override
  Future<LocalPublicationImportResult> importCandidates(
    List<LocalPublicationCandidate> candidates, {
    bool groupAudioByMetadata = true,
  }) async {
    received.add(candidates);
    return const LocalPublicationImportResult(
      imported: [],
      duplicates: [],
      unsupported: [],
    );
  }
}

class _DropImporter implements LocalPublicationDropImporter {
  int calls = 0;
  final result = Completer<LocalPublicationImportResult?>();
  Future<LocalPublicationImportResult?> Function(List<LocalPublicationDrop>)?
  action;
  @override
  Future<LocalPublicationImportResult?> import(
    List<LocalPublicationDrop> drops,
  ) {
    calls++;
    return action?.call(drops) ?? result.future;
  }
}

class _SystemOpenSource implements SystemFileOpenSource {
  final pending = <SystemFileOpenRequest>[];
  final events = StreamController<void>.broadcast(sync: true);
  @override
  Stream<void> get changes => events.stream;
  @override
  Future<List<SystemFileOpenRequest>> takePending() async {
    final result = List.of(pending);
    pending.clear();
    return result;
  }

  @override
  Future<void> finish(String id, {bool succeeded = true}) async {}
  @override
  Future<void> retryPending() async {}
}

class _UrlImporter implements PublicationUrlImporter {
  final received = <Uri>[];
  @override
  Future<LocalPublicationImportResult> import(
    Uri uri, {
    UrlImportCancellation? cancellation,
    void Function(UrlImportProgress)? onProgress,
  }) async {
    received.add(uri);
    return LocalPublicationImportResult(
      imported: [],
      duplicates: [],
      unsupported: [],
    );
  }
}

Future<void> _openAddBooks(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Add books'));
  await tester.pumpAndSettle();
}

VoidCallback? _addAction(WidgetTester tester) {
  final button = find.widgetWithIcon(IconButton, Icons.add);
  return button.evaluate().isNotEmpty
      ? tester.widget<IconButton>(button).onPressed
      : tester
            .widget<FloatingActionButton>(find.byType(FloatingActionButton))
            .onPressed;
}
