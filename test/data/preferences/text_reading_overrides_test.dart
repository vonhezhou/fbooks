import 'dart:convert';

import 'package:fbooks/data/preferences/shared_preferences_text_reading_override_repository.dart';
import 'package:fbooks/data/preferences/shared_preferences_text_reading_preferences_repository.dart';
import 'package:fbooks/data/preferences/text_reading_preferences_codec.dart';
import 'package:fbooks/domain/reading/text_reading_preferences.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  const custom = TextReadingPreferences(
    epubEngine: EpubEngine.original,
    epubPageLayout: EpubPageLayout.fixed,
    epubWritingMode: EpubWritingMode.vertical,
    plainTextVertical: true,
    fontId: 'font',
    fallbackFontId: 'cjk',
    paragraphSpacing: 12,
    firstLineIndent: 2,
    alignment: TextReadingAlignment.justify,
    letterSpacing: 1.5,
    topPadding: 32,
    bottomPadding: 24,
  );

  test('round trips typography, fonts and all remaining preferences in a versioned value', () {
    final encoded = encodeTextReadingPreferences(custom);
    final restored = decodeTextReadingPreferences(encoded);
    expect(
      restored.copyWith(fontSize: 22).epubPageLayout,
      EpubPageLayout.fixed,
    );
    for (final legacy in [
      '{"version":1}',
      '{"version":1,"epubPageLayout":"unknown"}',
    ]) {
      expect(
        decodeTextReadingPreferences(legacy).epubPageLayout,
        EpubPageLayout.reflow,
      );
    }
    expect(restored.copyWith(fontSize: 22).epubEngine, EpubEngine.original);
    expect(
      decodeTextReadingPreferences('{"version":1,"epubEngine":"other"}')
          .epubEngine,
      EpubEngine.standard,
    );
    expect(restored.copyWith(fontSize: 22).plainTextVertical, isTrue);
    expect(
      decodeTextReadingPreferences('{"version":1,"epubWritingMode":"vertical"}')
          .plainTextVertical,
      isFalse,
    );
    expect(encodeTextReadingPreferences(restored), encoded);
    expect(
      restored.copyWith(fontSize: 22).epubWritingMode,
      EpubWritingMode.vertical,
    );
    expect(
      decodeTextReadingPreferences('{"version":1}').epubWritingMode,
      EpubWritingMode.author,
    );
    expect(restored.copyWith(fontSize: 22).firstLineIndent, 2);
    expect(
      restored.copyWith(alignment: TextReadingAlignment.center).fontId,
      'font',
    );
  });

  test(
    'book snapshots remain independent, persist and clear to inheritance',
    () async {
      final global = SharedPreferencesTextReadingPreferencesRepository();
      final books = SharedPreferencesTextReadingOverrideRepository();
      expect(await books.load('one'), isNull);
      await global.save(custom);
      await books.save('one', custom.copyWith(firstLineIndent: 4));
      await global.save(custom.copyWith(letterSpacing: 3));
      expect((await books.load('one'))!.firstLineIndent, 4);
      expect((await books.load('one'))!.letterSpacing, 1.5);
      expect(await books.load('two'), isNull);
      expect((await global.load()).letterSpacing, 3);
      final restarted = SharedPreferencesTextReadingOverrideRepository();
      expect((await restarted.load('one'))!.fontId, 'font');
      await restarted.clear('one');
      expect(await books.load('one'), isNull);
      expect((await global.load()).letterSpacing, 3);
    },
  );

  test(
    'legacy globals load unchanged before the first atomic new-format save',
    () async {
      SharedPreferences.setMockInitialValues({
        'text-font-id': 'legacy',
        'text-reading-font-size': 22.0,
        'text-reading-mode': 'scroll',
        'text-reading-line-height': 1.9,
        'text-reading-horizontal-padding': 40.0,
      });
      final repository = SharedPreferencesTextReadingPreferencesRepository();
      final legacy = await repository.load();
      expect(legacy.fontId, 'legacy');
      expect(legacy.mode, TextReadingMode.scroll);
      expect(legacy.fontSize, 22);
      expect(legacy.paragraphSpacing, 0);
      await repository.save(legacy.copyWith(firstLineIndent: 2));
      final restored = await repository.load();
      expect(restored.fontSize, 22);
      expect(restored.fontId, 'legacy');
      expect(restored.firstLineIndent, 2);
      expect(
        (await SharedPreferences.getInstance()).getDouble(
          'text-reading-font-size',
        ),
        22,
      );
    },
  );

  test(
    'invalid numeric values and enum names degrade within supported controls',
    () {
      final encoded = jsonDecode(
        encodeTextReadingPreferences(custom),
      ) as Map<String, dynamic>;
      encoded.addAll({
        'fontSize': 100,
        'topPadding': -20,
        'bottomPadding': 'invalid',
        'firstLineIndent': 9,
        'letterSpacing': -10,
        'alignment': 'unknown',
      });
      final restored = decodeTextReadingPreferences(jsonEncode(encoded));
      expect(restored.fontSize, 28);
      expect(restored.topPadding, 0);
      expect(restored.bottomPadding, 8);
      expect(restored.firstLineIndent, 4);
      expect(restored.letterSpacing, 0);
      expect(restored.alignment, TextReadingAlignment.inherit);
    },
  );

  test('unknown versions and corrupt book values fail without modifying stored data', () async {
    final storage = await SharedPreferences.getInstance();
    for (final encoded in ['{"version":2}', 'invalid']) {
      await storage.setString('text-book-preferences.one', encoded);
      await expectLater(
        SharedPreferencesTextReadingOverrideRepository().load('one'),
        throwsFormatException,
      );
      expect(storage.getString('text-book-preferences.one'), encoded);
    }
  });
}
