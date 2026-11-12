import 'package:fbooks/application/sources/search_history_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SharedPreferencesSearchHistoryRepository
    implements SearchHistoryRepository {
  static const _key = 'search.history';
  static const _limit = 20;
  Future<void> _pending = Future.value();

  @override
  Future<List<String>> load() async {
    await _pending;
    final preferences = await SharedPreferences.getInstance();
    return _normalize(preferences.getStringList(_key) ?? []);
  }

  @override
  Future<void> record(String query) {
    final keyword = query.trim();
    if (keyword.isEmpty) return Future.value();
    return _update((history) => [keyword, ...history]);
  }

  @override
  Future<void> clear() => _update((_) => []);

  Future<void> _update(List<String> Function(List<String>) update) {
    // 按用户操作顺序写入，避免清除后被尚未完成的旧搜索写回。
    final operation = _pending.then((_) async {
      final preferences = await SharedPreferences.getInstance();
      final history = preferences.getStringList(_key) ?? [];
      try {
        final saved = await preferences.setStringList(
          _key,
          _normalize(update(history)),
        );
        if (!saved) throw StateError('Search history could not be saved');
      } catch (_) {
        // SharedPreferences 会先改内存缓存，写入失败后从持久化值恢复。
        await preferences.reload();
        rethrow;
      }
    });
    _pending = operation.catchError((Object _) {});
    return operation;
  }

  List<String> _normalize(List<String> history) => {
    for (final query in history)
      if (query.trim().isNotEmpty) query.trim(),
  }.take(_limit).toList();
}
