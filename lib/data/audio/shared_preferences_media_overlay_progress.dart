import 'dart:convert';

import 'package:fbooks/domain/audio/media_overlay.dart';
import 'package:shared_preferences/shared_preferences.dart';

typedef _OverlayHistory = ({
  String? selected,
  Map<String, MediaOverlayCheckpoint> books,
});

class SharedPreferencesMediaOverlayProgress
    implements MediaOverlayProgressRepository {
  static const key = 'media-overlay.playback.v1';
  Future<void> _writes = Future.value();

  @override
  Future<MediaOverlayCheckpoint?> load([String? publicationId]) async {
    final value = (await SharedPreferences.getInstance()).getString(key);
    if (value == null) return null;
    final history = _decode(value);
    return history.books[publicationId ?? history.selected];
  }

  static MediaOverlayCheckpoint _checkpoint(Map<String, dynamic> data) {
    final rate = (data['rate'] as num).toDouble();
    if (data['version'] != 1 ||
        (data['publicationId'] as String).isEmpty ||
        !RegExp(r'^[a-f0-9]{64}$').hasMatch(data['revision'] as String) ||
        (data['cueIndex'] as int) < 0 ||
        (data['positionMs'] as int) < 0 ||
        !rate.isFinite ||
        rate < .5 ||
        rate > 3 ||
        data['follow'] is! bool) {
      throw const FormatException('Invalid Media Overlay checkpoint');
    }
    return MediaOverlayCheckpoint(
      publicationId: data['publicationId'],
      revision: data['revision'],
      cueIndex: data['cueIndex'],
      position: Duration(milliseconds: data['positionMs']),
      rate: rate,
      follow: data['follow'],
    );
  }

  static _OverlayHistory _decode(String value) {
    final data = jsonDecode(value) as Map<String, dynamic>;
    if (data['version'] == 1) {
      final checkpoint = _checkpoint(data);
      return (
        selected: checkpoint.publicationId,
        books: {checkpoint.publicationId: checkpoint},
      );
    }
    if (data['version'] != 2 ||
        data['books'] is! Map ||
        (data['selected'] != null && data['selected'] is! String)) {
      throw const FormatException('Invalid Media Overlay history');
    }
    final books = <String, MediaOverlayCheckpoint>{};
    for (final entry in (data['books'] as Map).entries) {
      final checkpoint = _checkpoint(
        Map<String, dynamic>.from(entry.value as Map),
      );
      if (entry.key != checkpoint.publicationId) {
        throw const FormatException('Narration publication identity mismatch');
      }
      books[checkpoint.publicationId] = checkpoint;
    }
    final selected = data['selected'] as String?;
    if (selected != null && !books.containsKey(selected)) {
      throw const FormatException('Selected narration is missing');
    }
    return (selected: selected, books: books);
  }

  static void validate(String value) => _decode(value);

  static Map<String, Object> _encode(MediaOverlayCheckpoint checkpoint) => {
    'version': 1,
    'publicationId': checkpoint.publicationId,
    'revision': checkpoint.revision,
    'cueIndex': checkpoint.cueIndex,
    'positionMs': checkpoint.position.inMilliseconds,
    'rate': checkpoint.rate,
    'follow': checkpoint.follow,
  };

  @override
  Future<void> save(MediaOverlayCheckpoint? checkpoint) {
    _writes = _writes.catchError((Object _) {}).then((_) async {
      final preferences = await SharedPreferences.getInstance();
      final value = preferences.getString(key);
      final history = value == null
          ? <String, MediaOverlayCheckpoint>{}
          : _decode(value).books;
      if (checkpoint != null) history[checkpoint.publicationId] = checkpoint;
      final saved = await preferences.setString(
        key,
        jsonEncode({
          'version': 2,
          'selected': checkpoint?.publicationId,
          'books': {
            for (final entry in history.entries)
              entry.key: _encode(entry.value),
          },
        }),
      );
      if (!saved) throw StateError('Unable to save Media Overlay progress');
    });
    return _writes;
  }
}
