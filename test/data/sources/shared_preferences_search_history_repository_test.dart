import 'package:fbooks/data/sources/shared_preferences_search_history_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    'records trimmed keywords with most recent first across instances',
    () async {
      final repository = SharedPreferencesSearchHistoryRepository();
      await repository.record(' First ');
      await repository.record('Second');
      await repository.record('First');
      await repository.record('   ');
      expect(await SharedPreferencesSearchHistoryRepository().load(), [
        'First',
        'Second',
      ]);
    },
  );

  test('retains the twenty latest distinct keywords', () async {
    final repository = SharedPreferencesSearchHistoryRepository();
    await Future.wait([
      for (var index = 0; index < 25; index++)
        repository.record('query-$index'),
    ]);
    expect(await repository.load(), [
      for (var index = 24; index >= 5; index--) 'query-$index',
    ]);
  });

  test('clear waits for earlier writes and preserves later searches', () async {
    final repository = SharedPreferencesSearchHistoryRepository();
    await Future.wait([
      repository.record('old'),
      repository.clear(),
      repository.record('new'),
    ]);
    expect(await repository.load(), ['new']);
    await repository.clear();
    expect(await SharedPreferencesSearchHistoryRepository().load(), isEmpty);
  });

  test('normalizes stored empty and duplicate entries', () async {
    SharedPreferences.setMockInitialValues({
      'search.history': ['first', ' ', ' first ', 'second'],
    });
    expect(await SharedPreferencesSearchHistoryRepository().load(), [
      'first',
      'second',
    ]);
  });
}
