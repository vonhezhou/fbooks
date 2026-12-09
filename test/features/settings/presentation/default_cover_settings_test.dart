import 'dart:io';

import 'package:fbooks/app/providers.dart';
import 'package:fbooks/data/preferences/shared_preferences_app_settings_repository.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/settings/app_settings.dart';
import 'package:fbooks/domain/settings/app_settings_repository.dart';
import 'package:fbooks/features/library/presentation/default_cover_scope.dart';
import 'package:fbooks/features/library/presentation/publication_cover.dart';
import 'package:fbooks/features/settings/presentation/default_cover_settings.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../support/source_visual_capture.dart';

const _source = LibrarySource(
  id: 'local',
  kind: LibrarySourceKind.local,
  name: 'Local',
);

Widget _host(AppSettingsRepository repository) => ProviderScope(
  overrides: [appSettingsRepositoryProvider.overrideWithValue(repository)],
  child: Consumer(
    builder: (context, ref, _) {
      final settings =
          ref.watch(appSettingsProvider).asData?.value ?? const AppSettings();
      return MaterialApp(
        theme: sourcePreviewTheme(ThemeData()),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => DefaultCoverScope(
          bookStyle: settings.bookCoverStyle,
          audiobookStyle: settings.audiobookCoverStyle,
          child: child!,
        ),
        home: Scaffold(
          body: ListView(
            children: [
              DefaultCoverSettingsTile(audio: false, settings: settings),
              DefaultCoverSettingsTile(audio: true, settings: settings),
              Row(
                children: [
                  for (final format in [
                    PublicationFormat.epub,
                    PublicationFormat.audio,
                  ])
                    PublicationCover(
                      key: ValueKey(format),
                      width: 90,
                      height: 120,
                      publication: Publication(
                        id: format.name,
                        source: _source,
                        title: 'Preview',
                        format: format,
                      ),
                    ),
                  PublicationCover(
                    key: const Key('real-cover'),
                    width: 90,
                    height: 120,
                    publication: Publication(
                      id: 'real',
                      source: _source,
                      title: 'Real cover',
                      format: PublicationFormat.epub,
                      coverUri: File('assets/images/default_book_cover.png')
                          .absolute
                          .uri,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  ),
);

String _asset(WidgetTester tester, PublicationFormat format) =>
    (tester
                .widget<Image>(
                  find.descendant(
                    of: find.byKey(ValueKey(format)),
                    matching: find.byType(Image),
                  ),
                )
                .image
            as AssetImage)
        .assetName;

Future<void> _choose(WidgetTester tester, String title, String style) async {
  await tester.tap(find.text(title));
  await tester.pumpAndSettle();
  final option = find.descendant(
    of: find.byType(AlertDialog),
    matching: find.text(style),
  );
  await tester.ensureVisible(option);
  await captureSourcePreview(
    tester,
    const Key('cover-preview'),
    '/tmp/fbooks-cover-choice-${title.split(" ").first}-${tester.getSize(find.byType(MaterialApp)).width}.png',
  );
  await tester.tap(option);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadSourcePreviewFonts);
  for (final size in [
    const Size(390, 420),
    const Size(800, 1000),
    const Size(1280, 820),
  ]) {
    testWidgets(
      'independent cover selections refresh fallbacks and preserve real covers at $size',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        await tester.binding.setSurfaceSize(size);
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final repository = SharedPreferencesAppSettingsRepository();
        await tester.pumpWidget(
          RepaintBoundary(
            key: const Key('cover-preview'),
            child: _host(repository),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          _asset(tester, PublicationFormat.epub),
          'assets/images/default_book_cover.png',
        );
        await _choose(tester, 'Book default cover', 'Color');
        expect(
          _asset(tester, PublicationFormat.epub),
          'assets/images/default_book_cover_color.jpg',
        );
        expect(
          _asset(tester, PublicationFormat.audio),
          'assets/images/default_audiobook_cover.jpg',
        );
        await _choose(tester, 'Audiobook default cover', 'Ink wash');
        expect(
          _asset(tester, PublicationFormat.audio),
          'assets/images/default_audiobook_cover_ink.jpg',
        );
        final saved = await repository.load();
        expect(saved.bookCoverStyle, DefaultCoverStyle.color);
        expect(saved.audiobookCoverStyle, DefaultCoverStyle.ink);
        expect(
          tester
              .widget<Image>(
                find.descendant(
                  of: find.byKey(const Key('real-cover')),
                  matching: find.byType(Image),
                ),
              )
              .image,
          isA<FileImage>(),
        );
        await _choose(tester, 'Book default cover', 'Ink wash');
        expect(
          _asset(tester, PublicationFormat.epub),
          'assets/images/default_book_cover.png',
        );
        expect(
          _asset(tester, PublicationFormat.audio),
          'assets/images/default_audiobook_cover_ink.jpg',
        );
        expect(tester.takeException(), isNull);
      },
    );
  }
  testWidgets('failed persistence keeps selection and permits retry', (
    tester,
  ) async {
    final repository = _FailingRepository();
    await tester.pumpWidget(
      RepaintBoundary(
        key: const Key('cover-preview'),
        child: _host(repository),
      ),
    );
    await tester.pumpAndSettle();
    await _choose(tester, 'Book default cover', 'Color');
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(
      _asset(tester, PublicationFormat.epub),
      'assets/images/default_book_cover.png',
    );
    repository.fail = false;
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Color'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(
      _asset(tester, PublicationFormat.epub),
      'assets/images/default_book_cover_color.jpg',
    );
    expect(tester.takeException(), isNull);
  });
}

class _FailingRepository implements AppSettingsRepository {
  bool fail = true;
  AppSettings settings = const AppSettings();
  @override
  Future<AppSettings> load() async => settings;
  @override
  Future<void> save(AppSettings value) async {
    if (fail) throw StateError('Disk unavailable');
    settings = value;
  }
}
