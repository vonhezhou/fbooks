enum ReaderCommand { previous, next, autoScroll, ruler, focus }

class ReaderShortcut {
  const ReaderShortcut(
    this.keyId, {
    this.control = false,
    this.alt = false,
    this.shift = false,
    this.meta = false,
  });
  final int keyId;
  final bool control;
  final bool alt;
  final bool shift;
  final bool meta;

  @override
  bool operator ==(Object other) =>
      other is ReaderShortcut &&
      keyId == other.keyId &&
      control == other.control &&
      alt == other.alt &&
      shift == other.shift &&
      meta == other.meta;
  @override
  int get hashCode => Object.hash(keyId, control, alt, shift, meta);
}

class ReaderAssistancePreferences {
  const ReaderAssistancePreferences({
    this.speed = 30,
    this.ruler = false,
    this.focus = false,
    this.volumeKeys = false,
    this.position = .45,
    this.bandHeight = 120,
    this.shortcuts = const {},
  });
  final double speed;
  final bool ruler;
  final bool focus;
  final bool volumeKeys;
  final double position;
  final double bandHeight;
  // 未覆盖的命令沿用平台默认键，空列表显式禁用。
  final Map<ReaderCommand, List<ReaderShortcut>> shortcuts;

  ReaderAssistancePreferences copyWith({
    double? speed,
    bool? ruler,
    bool? focus,
    bool? volumeKeys,
    double? position,
    double? bandHeight,
    Map<ReaderCommand, List<ReaderShortcut>>? shortcuts,
  }) => ReaderAssistancePreferences(
    speed: speed ?? this.speed,
    ruler: ruler ?? this.ruler,
    focus: focus ?? this.focus,
    volumeKeys: volumeKeys ?? this.volumeKeys,
    position: position ?? this.position,
    bandHeight: bandHeight ?? this.bandHeight,
    shortcuts: shortcuts ?? this.shortcuts,
  );
}

abstract interface class ReaderAssistancePreferencesRepository {
  Future<ReaderAssistancePreferences> load();
  Future<void> save(ReaderAssistancePreferences preferences);
}
