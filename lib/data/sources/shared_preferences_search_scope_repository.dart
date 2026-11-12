import 'package:fbooks/application/sources/search_scope_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SharedPreferencesSearchScopeRepository implements SearchScopeRepository {
  static const _key = 'search.source-ids';
  @override
  Future<Set<String>?> load() async =>
      (await SharedPreferences.getInstance()).getStringList(_key)?.toSet();
  @override
  Future<void> save(Set<String> sourceIds) async {
    await (await SharedPreferences.getInstance()).setStringList(
      _key,
      sourceIds.toList(),
    );
  }
}
