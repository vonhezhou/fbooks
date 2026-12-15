import 'package:fbooks/app/providers.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/features/audiobookshelf/presentation/audiobookshelf_source_editor.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../support/audio_fakes.dart';
import '../../../support/mansou_fakes.dart';
import '../../../support/opds_fakes.dart';
import '../../../support/source_visual_capture.dart';

void main() {
  for (final width in [360.0, 800.0, 1280.0]) {
    testWidgets('listening consent persists per server at $width', (
      tester,
    ) async {
      await tester.runAsync(loadSourcePreviewFonts);
      SharedPreferences.setMockInitialValues({});
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, width == 360 ? 640 : 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final source = LibrarySource(
        id: 'abs',
        name: 'Books',
        kind: LibrarySourceKind.audiobookshelf,
        endpoint: Uri.parse('https://example.org/'),
      );
      final tokens = MemoryMansouTokens();
      await tokens.save(source.id, 'test-token');
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            librarySourceRepositoryProvider.overrideWithValue(
              FakeLibrarySourceRepository(),
            ),
            publicationRepositoryProvider.overrideWithValue(
              FakePublicationRepository(),
            ),
            audioTrackRepositoryProvider.overrideWithValue(MemoryAudioTracks()),
            audiobookshelfTokenRepositoryProvider.overrideWithValue(tokens),
          ],
          child: MaterialApp(
            theme: sourcePreviewTheme(ThemeData.light()),
            builder: (context, child) =>
                RepaintBoundary(key: const Key('abs-editor'), child: child),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: Locale(width == 360 ? 'zh' : 'en'),
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () =>
                      showAudiobookshelfSourceEditor(context, source: source),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      final tile = find.byType(SwitchListTile);
      Future<void> open() async {
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(tile);
        await tester.pumpAndSettle();
      }

      await open();
      expect(tester.widget<SwitchListTile>(tile).value, isFalse);
      await tester.tap(tile);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();
      await open();
      expect(tester.widget<SwitchListTile>(tile).value, isTrue);
      await captureSourcePreview(
        tester,
        const Key('abs-editor'),
        '/private/tmp/fbooks-abs-editor-${width.toInt()}.png',
      );
      await tester.enterText(find.byType(TextField).at(1), 'new-token');
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(tile).value, isFalse);
    });
  }
}
