import 'package:fbooks/application/sources/search_scope_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SharedPreferencesSearchScopeRepository implements SearchScopeRepository {
  SharedPreferencesSearchScopeRepository({
    Future<SharedPreferences> Function()? preferences,
  }) : _preferences = preferences ?? SharedPreferences.getInstance;

  final Future<SharedPreferences> Function() _preferences;
  static const _key = 'search.source-ids';
  @override
  Future<Set<String>?> load() async {
    final preferences = await _preferences();
    // setStringList 失败时插件的内存缓存也可能已改变；恢复判断只信持久化值。
    await preferences.reload();
    return preferences.getStringList(_key)?.toSet();
  }

  @override
  Future<void> save(Set<String> sourceIds) async {
    final saved = await (await _preferences()).setStringList(
      _key,
      sourceIds.toList(),
    );
    if (!saved) throw StateError('Search scope could not be saved');
  }
}
