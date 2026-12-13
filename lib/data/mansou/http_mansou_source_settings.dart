import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/mansou/mansou_source_administration.dart';
import 'package:fbooks/application/mansou/mansou_source_settings.dart';
import 'package:fbooks/data/sources/http_mansou_catalog.dart';
import 'package:fbooks/domain/library/library_source.dart';

class HttpMansouSourceSettings implements MansouSourceSettingsClient {
  const HttpMansouSourceSettings(this.transport);
  final HttpMansouCatalog transport;
  Future<MansouSourceSettings> _request(
    LibrarySource server,
    MansouManagedSourceKey key,
    MansouImportCancellation cancellation, {
    String suffix = '',
    String method = 'GET',
    Object? body,
  }) async {
    cancellation.check();
    if (server.kind != LibrarySourceKind.mansou ||
        server.endpoint == null ||
        key.kind != MansouManagedSourceKind.comic ||
        key.id.isEmpty ||
        key.id.contains(RegExp(r'[\x00-\x1f\x7f]'))) {
      throw ArgumentError('Invalid source settings target');
    }
    try {
      return _parse(
        await transport.json(
          server,
          'sources/${Uri.encodeComponent(key.id)}/settings$suffix',
          method: method,
          body: body,
          cancellation: cancellation,
        ),
      );
    } on FormatException {
      throw const FormatException('Invalid source settings response');
    }
  }

  @override
  Future<MansouSourceSettings> read(
    LibrarySource s,
    MansouManagedSourceKey k,
    MansouImportCancellation c,
  ) => _request(s, k, c);
  @override
  Future<MansouSourceSettings> save(
    LibrarySource s,
    MansouManagedSourceKey k,
    Map<String, Object?> values,
    MansouImportCancellation c,
  ) => _request(s, k, c, method: 'PUT', body: {'values': values});
  @override
  Future<MansouSourceSettings> reset(
    LibrarySource s,
    MansouManagedSourceKey k,
    MansouImportCancellation c,
  ) => _request(s, k, c, method: 'DELETE');
  @override
  Future<MansouSourceSettings> invoke(
    LibrarySource s,
    MansouManagedSourceKey k,
    String setting,
    MansouImportCancellation c,
  ) {
    if (setting.isEmpty) throw ArgumentError('Invalid setting');
    return _request(
      s,
      k,
      c,
      method: 'POST',
      suffix: '/${Uri.encodeComponent(setting)}/invoke',
    );
  }

  @override
  Future<MansouSourceSettings> respond(
    LibrarySource s,
    MansouManagedSourceKey k,
    String dialog,
    int? buttonIndex,
    MansouImportCancellation c,
  ) async {
    if (!RegExp(r'^[a-fA-F0-9]{8}-(?:[a-fA-F0-9]{4}-){3}[a-fA-F0-9]{12}$')
            .hasMatch(dialog) ||
        buttonIndex != null && buttonIndex < 0) {
      throw ArgumentError('Invalid setting response');
    }
    return _request(
      s,
      k,
      c,
      method: 'POST',
      suffix: '/dialogs/$dialog/respond',
      body: {'buttonIndex': buttonIndex},
    );
  }
}

Never _invalid() =>
    throw const FormatException('Invalid source settings response');
MansouSourceSettings _parse(Object? raw) {
  if (raw is! Map || raw['schema'] is! Map || raw['values'] is! Map) _invalid();
  final fields = <MansouSettingField>[];
  final schema = raw['schema'] as Map;
  if (schema.length > 200) _invalid();
  for (final entry in schema.entries) {
    if (entry.key is! String || entry.value is! Map) _invalid();
    final field = entry.value as Map;
    final kind = switch (field['type']) {
      'input' => MansouSettingKind.input,
      'select' => MansouSettingKind.select,
      'switch' => MansouSettingKind.toggle,
      'callback' => MansouSettingKind.callback,
      _ => _invalid(),
    };
    final options = <MansouSettingOption>[];
    if (kind == MansouSettingKind.select) {
      if (field['options'] is! List ||
          (field['options'] as List).length > 1000) {
        _invalid();
      }
      for (final option in field['options'] as List) {
        if (option is String) {
          options.add(MansouSettingOption(option, option));
        } else if (option is Map && option.containsKey('value')) {
          options.add(
            MansouSettingOption(
              option['value'],
              option['text'] is String
                  ? option['text'] as String
                  : '${option['value']}',
            ),
          );
        } else {
          _invalid();
        }
      }
    }
    fields.add(
      MansouSettingField(
        key: entry.key as String,
        title: field['title'] is String
            ? field['title'] as String
            : entry.key as String,
        kind: kind,
        defaultValue: field['default'],
        buttonText: field['buttonText'] is String
            ? field['buttonText'] as String
            : null,
        options: options,
      ),
    );
  }
  final events = <MansouSettingEvent>[];
  final rawEvents = raw['events'] ?? [];
  if (rawEvents is! List || rawEvents.length > 100) _invalid();
  for (final event in rawEvents) {
    if (event is! Map) _invalid();
    if (event['type'] == 'message' && event['message'] is String) {
      events.add(MansouSettingMessage(event['message'] as String));
    } else if (event['type'] == 'dialog' &&
        event['id'] is String &&
        event['title'] is String &&
        event['message'] is String &&
        event['buttons'] is List &&
        (event['buttons'] as List).every((b) => b is String)) {
      events.add(
        MansouSettingDialog(
          id: event['id'] as String,
          title: event['title'] as String,
          message: event['message'] as String,
          buttons: (event['buttons'] as List).cast<String>(),
        ),
      );
    } else {
      _invalid();
    }
  }
  return MansouSourceSettings(
    fields: fields,
    values: Map<String, Object?>.from(raw['values'] as Map),
    events: events,
  );
}
