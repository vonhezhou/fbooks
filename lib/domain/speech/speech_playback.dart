import 'package:fbooks/domain/reading/reading_locator.dart';

enum SpeechSource { system, edge, mimo }

enum SpeechGender {
  female,
  male;

  static SpeechGender? parse(Object? value) =>
      switch (value?.toString().toLowerCase()) {
        'female' => female,
        'male' => male,
        _ => null,
      };
}

class SpeechVoice {
  const SpeechVoice({
    required this.id,
    required this.name,
    required this.locale,
    this.gender,
  });
  final String id;
  final String name;
  final String locale;
  final SpeechGender? gender;

  String get tag => locale.replaceAll('_', '-').toLowerCase();
  String get language => switch (tag.split('-').first) {
    'yue' || 'cmn' || 'wuu' => 'zh',
    final code => code,
  };

  // 只使用固定示例，未收录的语言用数字让引擎按自身语言读出。
  String get sample => switch (language) {
    'zh' => '你好，欢迎和我一起阅读。让我们翻开新的一页。',
    'en' => 'Hello, welcome to your library. Let’s turn the page together.',
    'ja' => 'こんにちは。一緒に新しいページを開きましょう。',
    'ko' => '안녕하세요. 함께 새로운 페이지를 열어 보세요.',
    'fr' => 'Bonjour, ouvrons ensemble une nouvelle page.',
    'es' => 'Hola, abramos juntos una nueva página.',
    'de' => 'Hallo, schlagen wir gemeinsam eine neue Seite auf.',
    'it' => 'Ciao, apriamo insieme una nuova pagina.',
    'pt' => 'Olá, vamos abrir uma nova página juntos.',
    'ru' => 'Здравствуйте! Давайте откроем новую страницу.',
    'ar' => 'مرحبًا، لنفتح صفحة جديدة معًا.',
    'hi' => 'नमस्ते, आइए एक नया पन्ना खोलें।',
    _ => '1, 2, 3. 10, 20, 30. 100, 200, 300.',
  };
}

abstract interface class SpeechEngine {
  Future<List<SpeechVoice>> initialize();

  /// 完成朗读时返回 true，被停止时返回 false。
  Future<bool> speak(String text, SpeechVoice voice, double rate);
  Future<void> stop();
}

class SpeechQueueItem {
  const SpeechQueueItem({
    required this.publicationId,
    required this.title,
    required this.locator,
  });
  final String publicationId;
  final String title;
  final TextOffsetLocator locator;

  SpeechQueueItem at(TextOffsetLocator value) => SpeechQueueItem(
    publicationId: publicationId,
    title: title,
    locator: value,
  );
}

class SpeechCheckpoint {
  const SpeechCheckpoint({
    this.queue = const [],
    this.index = 0,
    this.voiceId,
    this.rate = .5,
    this.recentSystem = const [],
    this.recentEdge = const [],
    this.recentMimo = const [],
  });
  final List<SpeechQueueItem> queue;
  final int index;
  final String? voiceId;
  final double rate;
  final List<String> recentSystem;
  final List<String> recentEdge;
  final List<String> recentMimo;

  SpeechCheckpoint copyWith({
    List<SpeechQueueItem>? queue,
    int? index,
    String? voiceId,
    double? rate,
    List<String>? recentSystem,
    List<String>? recentEdge,
    List<String>? recentMimo,
  }) => SpeechCheckpoint(
    queue: queue ?? this.queue,
    index: index ?? this.index,
    voiceId: voiceId ?? this.voiceId,
    rate: rate ?? this.rate,
    recentSystem: recentSystem ?? this.recentSystem,
    recentEdge: recentEdge ?? this.recentEdge,
    recentMimo: recentMimo ?? this.recentMimo,
  );
}

abstract interface class SpeechPlaybackRepository {
  Future<SpeechCheckpoint> load();
  Future<void> save(SpeechCheckpoint value);
}

enum SpeechPlaybackStatus { idle, loading, playing, paused, completed, failed }

class SpeechPlayback {
  const SpeechPlayback({
    this.checkpoint = const SpeechCheckpoint(),
    this.status = SpeechPlaybackStatus.idle,
    this.voices = const [],
    this.passage = '',
    this.error,
  });
  final SpeechCheckpoint checkpoint;
  final SpeechPlaybackStatus status;
  final List<SpeechVoice> voices;
  final String passage;
  final Object? error;
  SpeechQueueItem? get current =>
      checkpoint.queue.isEmpty ? null : checkpoint.queue[checkpoint.index];
  bool get running =>
      status == SpeechPlaybackStatus.playing ||
      status == SpeechPlaybackStatus.loading;
}
