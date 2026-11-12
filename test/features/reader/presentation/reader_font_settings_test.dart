import 'package:fbooks/app/providers.dart';
import 'package:fbooks/domain/reading/reader_font.dart';
import 'package:fbooks/domain/reading/text_reading_preferences.dart';
import 'package:fbooks/features/reader/presentation/reader_font_settings.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class Fonts implements ReaderFontRepository {
  bool fail = false;
  ReaderFont? imported;
  @override
  Future<ReaderFont?> pickAndImport() async {
    if (fail) throw StateError('disk');
    return imported;
  }

  @override
  Future<List<ReaderFont>> load() async => [
    const ReaderFont(id: '', name: '', family: null),
    const ReaderFont(id: 'custom', name: 'Custom CJK.ttf', family: 'Custom'),
    ?imported,
  ];
}

void main() {
  testWidgets(
    'font choices preserve primary and fallback independently and expose missing font',
    (tester) async {
      final fonts = Fonts();
      var preferences = const TextReadingPreferences(fontId: 'missing');
      await tester.pumpWidget(
        ProviderScope(
          overrides: [readerFontRepositoryProvider.overrideWithValue(fonts)],
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: StatefulBuilder(
                builder: (context, setState) => ReaderFontSettings(
                  preferences: preferences,
                  onChanged: (next) async => setState(() => preferences = next),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text(
          'The selected font is unavailable. System fallback is being used.',
        ),
        findsOneWidget,
      );
      var dropdowns = tester
          .widgetList<DropdownButton<String>>(
            find.byType(DropdownButton<String>),
          )
          .toList();
      dropdowns[1].onChanged!('custom');
      await tester.pumpAndSettle();
      expect(preferences.fontId, 'missing');
      expect(preferences.fallbackFontId, 'custom');
      dropdowns = tester
          .widgetList<DropdownButton<String>>(
            find.byType(DropdownButton<String>),
          )
          .toList();
      dropdowns[0].onChanged!('');
      await tester.pumpAndSettle();
      expect(preferences.fontId, '');
      expect(preferences.fallbackFontId, 'custom');
      expect(
        find.text(
          'The selected font is unavailable. System fallback is being used.',
        ),
        findsNothing,
      );
    },
  );

  testWidgets(
    'import cancellation and failure preserve preferences and retry selects imported font',
    (tester) async {
      final fonts = Fonts();
      var preferences = TextReadingPreferences.defaults;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [readerFontRepositoryProvider.overrideWithValue(fonts)],
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: StatefulBuilder(
                builder: (context, setState) => ReaderFontSettings(
                  preferences: preferences,
                  onChanged: (next) async => setState(() => preferences = next),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Import TTF / OTF'));
      await tester.pumpAndSettle();
      expect(preferences.fontId, '');
      fonts.fail = true;
      await tester.tap(find.text('Import TTF / OTF'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Font import failed.'), findsOneWidget);
      expect(preferences.fontId, '');
      fonts.fail = false;
      fonts.imported = const ReaderFont(
        id: 'new',
        name: 'Imported.ttf',
        family: 'New',
      );
      await tester.tap(find.text('Import TTF / OTF'));
      await tester.pumpAndSettle();
      expect(preferences.fontId, 'new');
      expect(find.textContaining('Font import failed.'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
