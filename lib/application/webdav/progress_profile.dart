import 'dart:convert';

import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/mansou/mansou_token_repository.dart';
import 'package:fbooks/application/remote_files/remote_file_source.dart';
import 'package:fbooks/application/webdav/epub_progress_sync.dart';

typedef SavedProgressProfile = ({ProgressTarget target, Set<String> automatic});

/// 地址、凭据和逐书授权作为同一条安全记录读写。替换连接不继承授权。
class ProgressProfile {
  ProgressProfile(this._storage);

  final MansouTokenRepository _storage;
  static const _key = 'profile-v1';
  final _sessions = <MansouImportCancellation, String>{};
  bool _writing = false;

  Future<ProgressTarget?> load() async => (await read())?.target;

  Future<SavedProgressProfile?> read() async {
    final raw = await _storage.load(_key);
    if (raw == null) return null;
    final data = jsonDecode(raw);
    if (data case {
      'root': String root,
      'user': String user,
      'password': String password,
    }) {
      final ids = data['automatic'];
      return (
        target: ProgressTarget(root, RemoteFileLogin(user, password)),
        automatic: ids == null ? <String>{} : Set<String>.from(ids as List),
      );
    }
    throw const FormatException('Invalid sync profile');
  }

  // 从读取授权到退出上传结束都跟踪会话，撤销时中止仍在等待的请求。
  Future<ProgressTarget?> attach(
    String id,
    MansouImportCancellation cancel,
  ) async {
    if (_writing) return null;
    _sessions[cancel] = id;
    final saved = await read();
    cancel.check();
    return saved != null && saved.automatic.contains(id) ? saved.target : null;
  }

  void detach(MansouImportCancellation cancel) => _sessions.remove(cancel);

  Future<void> _change(String? id, Future<void> Function() write) async {
    if (_writing) throw ProgressFailure.busy;
    _writing = true;
    try {
      for (final entry in _sessions.entries) {
        if (id == null || entry.value == id) entry.key.isCancelled = true;
      }
      await write();
    } finally {
      _writing = false;
    }
  }

  Future<SavedProgressProfile> _matching(ProgressTarget expected) async {
    final saved = await read();
    if (saved == null ||
        saved.target.root != expected.root ||
        saved.target.login.user != expected.login.user ||
        saved.target.login.password != expected.login.password) {
      throw ProgressFailure.changed;
    }
    return saved;
  }

  // 长时间阅读或等待冲突选择后，其他窗口可能已替换连接或撤销授权。
  Future<void> verifyAutomatic(String id, ProgressTarget expected) async {
    if (!(await _matching(expected)).automatic.contains(id)) {
      throw ProgressFailure.changed;
    }
  }

  Future<void> setAutomatic(String id, ProgressTarget expected, bool enabled) =>
      _change(id, () async {
        final saved = await _matching(expected);
        final ids = saved.automatic;
        if (enabled) {
          ids.add(id);
        } else {
          ids.remove(id);
        }
        await _save(expected, ids);
      });

  Future<void> save(ProgressTarget target) =>
      _change(null, () => _save(target, {}));

  Future<void> _save(ProgressTarget target, Set<String> ids) => _storage.save(
    _key,
    jsonEncode({
      'root': target.root.toString(),
      'user': target.login.user,
      'password': target.login.password,
      if (ids.isNotEmpty) 'automatic': ids.toList(),
    }),
  );

  Future<void> forget() => _change(null, () => _storage.save(_key, null));
}
