import 'package:fbooks/domain/audio/audio_playback.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SharedPreferencesAudioSelection implements AudioSelectionRepository {
  static const _key = 'audio-playback.last-track';
  @override
  Future<String?> load() async =>
      (await SharedPreferences.getInstance()).getString(_key);
  @override
  Future<void> save(String? trackId) async {
    final preferences = await SharedPreferences.getInstance();
    final saved = trackId == null
        ? await preferences.remove(_key)
        : await preferences.setString(_key, trackId);
    if (!saved) throw StateError('Unable to save audio selection');
  }
}
