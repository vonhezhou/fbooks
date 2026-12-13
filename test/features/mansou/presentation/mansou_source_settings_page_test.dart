import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/mansou/mansou_source_settings.dart';
import 'package:fbooks/application/mansou/mansou_source_administration.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/features/mansou/presentation/mansou_source_settings_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Settings implements MansouSourceSettingsClient {
  Map<String, Object?> saved = {};
  bool failSave = false;
  final calls = <({String method, String path, Object? body})>[];
  final fields = [
    MansouSettingField(
      key: 'text',
      title: 'Text',
      kind: MansouSettingKind.input,
      defaultValue: 'original',
    ),
    MansouSettingField(
      key: 'number',
      title: 'Number',
      kind: MansouSettingKind.input,
      defaultValue: 2,
    ),
    MansouSettingField(
      key: 'flag',
      title: 'Enabled',
      kind: MansouSettingKind.toggle,
      defaultValue: false,
    ),
    MansouSettingField(
      key: 'choice',
      title: 'Choice',
      kind: MansouSettingKind.select,
      defaultValue: 1,
      options: const [
        MansouSettingOption(1, 'One'),
        MansouSettingOption(2, 'Two'),
      ],
    ),
    MansouSettingField(
      key: 'action',
      title: 'Source action',
      kind: MansouSettingKind.callback,
      buttonText: 'Invoke',
    ),
  ];
  MansouSourceSettings state([List<MansouSettingEvent> events = const []]) =>
      MansouSourceSettings(fields: fields, values: saved, events: events);
  @override
  Future<MansouSourceSettings> read(
    LibrarySource s,
    MansouManagedSourceKey k,
    MansouImportCancellation c,
  ) async {
    calls.add((method: 'GET', path: 'settings', body: null));
    return state();
  }

  @override
  Future<MansouSourceSettings> save(
    LibrarySource s,
    MansouManagedSourceKey k,
    Map<String, Object?> values,
    MansouImportCancellation c,
  ) async {
    calls.add((
      method: 'PUT',
      path: 'settings',
      body: {'values': Map.of(values)},
    ));
    if (failSave) {
      throw const MansouRequestException(422, code: 'SOURCE_SETTINGS_INVALID');
    }
    saved.addAll(values);
    return state();
  }

  @override
  Future<MansouSourceSettings> reset(
    LibrarySource s,
    MansouManagedSourceKey k,
    MansouImportCancellation c,
  ) async {
    calls.add((method: 'DELETE', path: 'settings', body: null));
    saved.clear();
    return state();
  }

  @override
  Future<MansouSourceSettings> invoke(
    LibrarySource s,
    MansouManagedSourceKey k,
    String setting,
    MansouImportCancellation c,
  ) async {
    calls.add((method: 'POST', path: '/invoke', body: null));
    return state([
      MansouSettingDialog(
        id: '01234567-1234-1234-1234-0123456789ab',
        title: 'Confirm callback',
        message: 'Apply source action?',
        buttons: ['Apply'],
      ),
    ]);
  }

  @override
  Future<MansouSourceSettings> respond(
    LibrarySource s,
    MansouManagedSourceKey k,
    String dialog,
    int? buttonIndex,
    MansouImportCancellation c,
  ) async {
    calls.add((
      method: 'POST',
      path: '/respond',
      body: {'buttonIndex': buttonIndex},
    ));
    saved['text'] = 'server change';
    return state([const MansouSettingMessage('Callback completed')]);
  }
}

void main() {
  final server = LibrarySource(
    id: 's',
    kind: LibrarySourceKind.mansou,
    name: 'Server',
    endpoint: Uri.parse('https://server.test/'),
  );
  const source = MansouManagedSource(
    key: (kind: MansouManagedSourceKind.comic, id: 'fixture'),
    name: 'Fixture source',
    enabled: true,
    favorite: false,
  );
  late _Settings api;
  setUp(() {
    api = _Settings();
  });
  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(600, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [mansouSourceSettingsClientProvider.overrideWithValue(api)],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: MansouSourceSettingsPage(server: server, source: source),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.pump();
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'callback cancel sends null and preserves unsaved input while accepting server state',
    (tester) async {
      await open(tester);
      final field = find.byKey(const ValueKey(('setting-input', 'text')));
      await tester.enterText(field, 'local unsaved');
      await tap(
        tester,
        find.byKey(const ValueKey(('setting-action', 'action'))),
      );
      expect(find.text('Confirm callback'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(api.calls.last.body, {'buttonIndex': null});
      expect(api.calls.where((r) => r.path.endsWith('/invoke')).length, 1);
      expect(
        tester.widget<TextFormField>(field).controller!.text,
        'local unsaved',
      );
      expect(find.text('Callback completed'), findsOneWidget);
      await tap(tester, find.byKey(const ValueKey('settings-save')));
      expect(api.calls.last.body, {
        'values': {'text': 'local unsaved'},
      });
    },
  );
  testWidgets(
    'numeric and select settings preserve types and invalid numeric input is not sent',
    (tester) async {
      await open(tester);
      final field = find.byKey(const ValueKey(('setting-input', 'number')));
      await tester.enterText(field, 'not-a-number');
      await tap(tester, find.byKey(const ValueKey('settings-save')));
      expect(api.calls.where((r) => r.method == 'PUT'), isEmpty);
      await tester.enterText(field, '7');
      await tap(tester, find.byType(DropdownButtonFormField<int>));
      await tester.tap(find.text('Two').last);
      await tester.pumpAndSettle();
      await tap(tester, find.byKey(const ValueKey('settings-save')));
      expect(api.calls.last.body, {
        'values': {'number': 7, 'choice': 2},
      });
    },
  );
  testWidgets(
    'server validation is safe and retry remains an explicit user action',
    (tester) async {
      await open(tester);
      await tester.enterText(
        find.byKey(const ValueKey(('setting-input', 'text'))),
        'private-setting-value',
      );
      api.failSave = true;
      await tap(tester, find.byKey(const ValueKey('settings-save')));
      expect(
        find.text('Source settings validation failed. Check your inputs.'),
        findsOneWidget,
      );
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('settings-error'))).data,
        isNot(contains('private-setting-value')),
      );
      expect(
        tester
            .widget<TextField>(
              find.descendant(
                of: find.byKey(const ValueKey(('setting-input', 'text'))),
                matching: find.byType(TextField),
              ),
            )
            .obscureText,
        isTrue,
      );
      expect(api.calls.where((r) => r.method == 'PUT').length, 1);
      api.failSave = false;
      await tap(tester, find.byKey(const ValueKey('settings-save')));
      expect(api.calls.where((r) => r.method == 'PUT').length, 2);
      expect(find.byKey(const ValueKey('settings-error')), findsNothing);
    },
  );
}
