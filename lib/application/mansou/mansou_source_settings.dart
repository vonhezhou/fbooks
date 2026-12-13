import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/mansou/mansou_source_administration.dart';
import 'package:fbooks/domain/library/library_source.dart';

enum MansouSettingKind { input, select, toggle, callback }

class MansouSettingOption {
  const MansouSettingOption(this.value, this.label);
  final Object? value;
  final String label;
}

class MansouSettingField {
  MansouSettingField({
    required this.key,
    required this.title,
    required this.kind,
    this.defaultValue,
    this.buttonText,
    List<MansouSettingOption> options = const [],
  }) : options = List.unmodifiable(options);
  final String key, title;
  final MansouSettingKind kind;
  final Object? defaultValue;
  final String? buttonText;
  final List<MansouSettingOption> options;
}

sealed class MansouSettingEvent {
  const MansouSettingEvent();
}

class MansouSettingMessage extends MansouSettingEvent {
  const MansouSettingMessage(this.message);
  final String message;
}

class MansouSettingDialog extends MansouSettingEvent {
  MansouSettingDialog({
    required this.id,
    required this.title,
    required this.message,
    required List<String> buttons,
  }) : buttons = List.unmodifiable(buttons);
  final String id, title, message;
  final List<String> buttons;
}

class MansouSourceSettings {
  MansouSourceSettings({
    required List<MansouSettingField> fields,
    required Map<String, Object?> values,
    List<MansouSettingEvent> events = const [],
  }) : fields = List.unmodifiable(fields),
       values = Map.unmodifiable(values),
       events = List.unmodifiable(events);
  final List<MansouSettingField> fields;
  final Map<String, Object?> values;
  final List<MansouSettingEvent> events;
}

abstract interface class MansouSourceSettingsClient {
  Future<MansouSourceSettings> read(
    LibrarySource server,
    MansouManagedSourceKey key,
    MansouImportCancellation cancellation,
  );
  Future<MansouSourceSettings> save(
    LibrarySource server,
    MansouManagedSourceKey key,
    Map<String, Object?> values,
    MansouImportCancellation cancellation,
  );
  Future<MansouSourceSettings> reset(
    LibrarySource server,
    MansouManagedSourceKey key,
    MansouImportCancellation cancellation,
  );
  Future<MansouSourceSettings> invoke(
    LibrarySource server,
    MansouManagedSourceKey key,
    String setting,
    MansouImportCancellation cancellation,
  );
  Future<MansouSourceSettings> respond(
    LibrarySource server,
    MansouManagedSourceKey key,
    String dialog,
    int? buttonIndex,
    MansouImportCancellation cancellation,
  );
}

bool mansouSettingValueEquals(Object? a, Object? b) {
  if (a is List && b is List) {
    return a.length == b.length &&
        Iterable<int>.generate(a.length)
            .every((i) => mansouSettingValueEquals(a[i], b[i]));
  }
  if (a is Map && b is Map) {
    return a.length == b.length &&
        a.keys.every(
          (k) => b.containsKey(k) && mansouSettingValueEquals(a[k], b[k]),
        );
  }
  return a == b;
}
