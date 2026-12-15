import 'dart:convert';

import 'package:fbooks/application/audiobookshelf/audiobookshelf_sessions.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SharedPreferencesListeningStore implements ListeningStore {
  static const _grant = 'abs.listening.grant.';
  static const _session = 'abs.listening.session.';

  @override
  Future<Map<String, String>> grants() async {
    final prefs = await SharedPreferences.getInstance();
    return {
      for (final key in prefs.getKeys().where((k) => k.startsWith(_grant)))
        key.substring(_grant.length): prefs.getString(key)!,
    };
  }

  @override
  Future<void> configure(String source, String? grant) async {
    final prefs = await SharedPreferences.getInstance();
    final key = '$_grant$source';
    if (prefs.containsKey(key) && !await prefs.remove(key)) {
      throw StateError('Cannot revoke session reporting');
    }
    for (final session in await pending()) {
      if (session.source == source) await remove(session.id);
    }
    if (grant != null && !await prefs.setString(key, grant)) {
      throw StateError('Cannot enable session reporting');
    }
  }

  @override
  Future<List<ListeningSession>> pending() async {
    final prefs = await SharedPreferences.getInstance();
    final sessions = <ListeningSession>[];
    for (final key in prefs.getKeys().where((k) => k.startsWith(_session))) {
      try {
        final row = jsonDecode(prefs.getString(key)!);
        if (row is! Map<String, dynamic> || row['id'] is! String) continue;
        if (key == '$_session${row['id']}' &&
            row['source'] is String &&
            row['updatedAt'] is int) {
          sessions.add(ListeningSession(row));
        }
      } on FormatException {
        // 单条记录损坏不阻塞其他书籍。
      }
    }
    return sessions;
  }

  @override
  Future<void> put(ListeningSession session) async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString(
      '$_session${session.id}',
      jsonEncode(session.data),
    )) {
      throw StateError('Cannot save listening session');
    }
  }

  @override
  Future<void> remove(String id) async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.remove('$_session$id')) {
      throw StateError('Cannot remove listening session');
    }
  }
}
