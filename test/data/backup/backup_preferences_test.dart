import 'dart:convert';

import 'package:fbooks/data/backup/backup_preferences.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'grouping view is backed up as a boolean and local choices win on restore',
    () async {
      SharedPreferences.setMockInitialValues({
        'app.group-books-by-series': true,
      });
      final values = validateBackupPreferences(
        readBackupPreferences(await SharedPreferences.getInstance()),
      );
      expect(values['app.group-books-by-series'], isTrue);
      expect(
        selectBackupPreferences(
          values,
          {'app.group-books-by-series': false},
          {},
          {},
        ),
        isEmpty,
      );
      expect(
        () => validateBackupPreferences({'app.group-books-by-series': 'true'}),
        throwsFormatException,
      );
    },
  );
  test(
    'cover selections are backed up and preserve local app choices on restore',
    () async {
      SharedPreferences.setMockInitialValues({
        'app.book-cover-style': 'color',
        'app.audiobook-cover-style': 'ink',
      });
      final preferences = await SharedPreferences.getInstance();
      final incoming = validateBackupPreferences(
        readBackupPreferences(preferences),
      );
      expect(incoming['app.book-cover-style'], 'color');
      expect(incoming['app.audiobook-cover-style'], 'ink');
      expect(selectBackupPreferences(incoming, {}, {}, {}), incoming);
      expect(
        selectBackupPreferences(incoming, {'app.theme-mode': 'dark'}, {}, {}),
        isEmpty,
      );
      expect(
        () => validateBackupPreferences({'app.book-cover-style': 'unknown'}),
        throwsFormatException,
      );
    },
  );
  test(
    'local groups and per-book inheritance choices survive incoming settings',
    () {
      final result = selectBackupPreferences(
        {
          'app.locale': 'zh',
          'text-reading-preferences.v1': '{}',
          'text-book-preferences.existing': '{}',
          'text-book-preferences.new': '{}',
          'comic-archive-file-name-encodings': jsonEncode({
            'existing': 'gbk',
            'new': 'utf8',
          }),
          'search.source-ids': ['old', 'other'],
        },
        {'app.theme-mode': 'dark', 'text-font-id': 'system'},
        {'existing'},
        {'old': 'remapped'},
      );
      expect(result.containsKey('app.locale'), false);
      expect(result.containsKey('text-reading-preferences.v1'), false);
      expect(result.containsKey('text-book-preferences.existing'), false);
      expect(result['text-book-preferences.new'], '{}');
      expect(
        jsonDecode(result['comic-archive-file-name-encodings'] as String),
        {'new': 'utf8'},
      );
      expect(result['search.source-ids'], ['remapped', 'other']);
    },
  );
  test(
    'repeated archive preference application preserves current choices',
    () async {
      SharedPreferences.setMockInitialValues({
        'comic-archive-file-name-encodings': jsonEncode({'old': 'utf8'}),
      });
      final prefs = await SharedPreferences.getInstance();
      for (var i = 0; i < 2; i++) {
        await applyBackupPreference(
          prefs,
          'comic-archive-file-name-encodings',
          jsonEncode({'old': 'gbk', 'new': 'gbk'}),
        );
      }
      expect(
        jsonDecode(prefs.getString('comic-archive-file-name-encodings')!),
        {'old': 'utf8', 'new': 'gbk'},
      );
    },
  );
  test('invalid or unapproved settings fail validation', () {
    for (final values in <Map<String, Object?>>[
      {'token': 'secret'},
      {'pdf-double-page': 'true'},
      {'pdf-page-gap': double.nan},
      {
        'search.history': [1],
      },
      {'app.locale': ''},
      {'text-reading-preferences.v1': '{"version":2}'},
      {'comic-archive-file-name-encodings': '[]'},
    ]) {
      expect(() => validateBackupPreferences(values), throwsA(anything));
    }
  });
}
