import 'package:fbooks/data/sources/shared_preferences_search_scope_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Preferences implements SharedPreferences {
  List<String> durable = ['old-id'];
  List<String> cached = ['old-id'];
  bool fail = true;
  @override
  Future<bool> setStringList(String key, List<String> values) async {
    cached = values;
    if (fail) return false;
    durable = values;
    return true;
  }

  @override
  Future<void> reload() async {
    cached = List.of(durable);
  }

  @override
  List<String>? getStringList(String key) => cached;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('failed preference write never makes cached ids appear durable and can retry', () async {
    final preferences = _Preferences();
    final repository = SharedPreferencesSearchScopeRepository(
      preferences: () async => preferences,
    );
    await expectLater(repository.save({'new-id'}), throwsStateError);
    expect(await repository.load(), {'old-id'});
    preferences.fail = false;
    await repository.save({'new-id'});
    expect(await repository.load(), {'new-id'});
  });
}
