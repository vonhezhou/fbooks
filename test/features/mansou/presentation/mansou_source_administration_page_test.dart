import 'dart:io';

import 'package:flutter/services.dart';

import 'dart:async';

import 'package:fbooks/app/providers.dart';
import 'package:fbooks/app/theme.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/mansou/mansou_source_administration.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/features/mansou/presentation/mansou_source_administration_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/source_visual_capture.dart';

MansouManagedSource _item(
  String id, {
  bool enabled = true,
  bool favorite = false,
  MansouManagedSourceKind kind = MansouManagedSourceKind.comic,
  MansouSourceHealth health = MansouSourceHealth.unknown,
}) => MansouManagedSource(
  key: (kind: kind, id: id),
  name: 'Source $id',
  enabled: enabled,
  favorite: favorite,
  version: '1.2.3',
  health: health,
);

class _Client implements MansouSourceAdministrationClient {
  List<MansouManagedSource> items = [
    _item('one'),
    _item('two'),
    _item('three', kind: MansouManagedSourceKind.novel),
  ];
  bool failList = false;
  bool failFavorite = false;
  Completer<void>? loadGate;
  final failedKeys = <MansouManagedSourceKey>{};
  final calls =
      <({List<MansouManagedSourceKey> keys, bool value, bool favorite})>[];
  @override
  Future<List<MansouManagedSource>> list(
    LibrarySource source,
    MansouImportCancellation cancellation,
  ) async {
    await loadGate?.future;
    if (failList) throw const MansouRequestException(401);
    return List.of(items);
  }

  void update(MansouManagedSourceKey key, {bool? enabled, bool? favorite}) {
    items = [
      for (final item in items)
        item.key != key
            ? item
            : _item(
                key.id,
                kind: key.kind,
                enabled: enabled ?? item.enabled,
                favorite: favorite ?? item.favorite,
              ),
    ];
  }

  @override
  Future<void> setEnabled(
    LibrarySource source,
    List<MansouManagedSourceKey> keys,
    bool enabled,
    MansouImportCancellation cancellation,
  ) async {
    calls.add((keys: List.of(keys), value: enabled, favorite: false));
    if (keys.any(failedKeys.contains)) throw const MansouRequestException(503);
    for (final key in keys) {
      update(key, enabled: enabled);
    }
  }

  @override
  Future<void> setFavorite(
    LibrarySource source,
    MansouManagedSourceKey key,
    bool favorite,
    MansouImportCancellation cancellation,
  ) async {
    calls.add((keys: [key], value: favorite, favorite: true));
    if (failFavorite) throw const MansouRequestException(401);
    update(key, favorite: favorite);
  }
}

void main() {
  setUpAll(() async {
    await loadSourcePreviewFonts();
    if (Platform.environment['FBOOKS_VISUAL_FONT'] case final font?) {
      await (FontLoader('Roboto')..addFont(
            Future.value(ByteData.sublistView(await File(font).readAsBytes())),
          ))
          .load();
    }
  });
  final source = LibrarySource(
    id: 'server',
    name: 'Isolated server',
    kind: LibrarySourceKind.mansou,
    endpoint: Uri.parse('https://server.test/'),
  );
  Future<void> pump(
    WidgetTester tester,
    _Client client, {
    double width = 390,
    Brightness brightness = Brightness.light,
  }) async {
    tester.view.physicalSize = Size(width, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          mansouSourceAdministrationClientProvider.overrideWithValue(client),
        ],
        child: MaterialApp(
          theme: sourcePreviewTheme(buildFbooksTheme(brightness)),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: RepaintBoundary(
            key: const Key('administration-preview'),
            child: MansouSourceAdministrationPage(source: source),
          ),
        ),
      ),
    );
    if (client.loadGate == null) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
    }
  }

  for (final width in [390.0, 800.0, 1280.0]) {
    for (final brightness in Brightness.values) {
      testWidgets(
        'partial writes retry original failed targets at $width $brightness',
        (tester) async {
          const failed = (kind: MansouManagedSourceKind.comic, id: 'two');
          final client = _Client()..failedKeys.add(failed);
          await pump(tester, client, width: width, brightness: brightness);
          expect(
            find.textContaining('everyone using this server'),
            findsOneWidget,
          );
          await tester.tap(
            find.byKey(const Key('select-visible-managed-sources')),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text('Disable'));
          await tester.pumpAndSettle();
          expect(
            client.items.where((item) => item.enabled).map((item) => item.key),
            [failed],
          );
          expect(
            find.textContaining('1 source changes failed'),
            findsOneWidget,
          );
          expect(
            tester
                .widget<Switch>(find.byKey(const ValueKey(('enabled', failed))))
                .onChanged,
            isNull,
          );
          await captureSourcePreview(
            tester,
            const Key('administration-preview'),
            '/tmp/fbooks-mansou-management-${width.toInt()}-${brightness.name}.png',
          );
          // Another client has already reached the target; retry must not toggle it back.
          client.update(failed, enabled: false);
          client.failedKeys.clear();
          await tester.tap(find.text('Retry'));
          await tester.pumpAndSettle();
          expect(client.calls.last.keys, [failed]);
          expect(client.calls.last.value, isFalse);
          expect(client.items.every((item) => !item.enabled), isTrue);
          expect(find.textContaining('source changes failed'), findsNothing);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets(
    'reading failure disables writes, refresh recovers, favorites keep retry target',
    (tester) async {
      final client = _Client()..failList = true;
      await pump(tester, client);
      expect(find.text('Retry'), findsOneWidget);
      client.failList = false;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      const first = (kind: MansouManagedSourceKind.comic, id: 'one');
      client.failFavorite = true;
      await tester.tap(find.byKey(const ValueKey(('favorite', first))));
      await tester.pumpAndSettle();
      expect(find.textContaining('HTTP 401'), findsWidgets);
      client.update(first, favorite: true);
      client.failFavorite = false;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(client.calls.last.favorite, isTrue);
      expect(client.calls.last.value, isTrue);
      expect(client.items.first.favorite, isTrue);
    },
  );

  testWidgets(
    'large lists filter without dropping disabled or restricted entries',
    (tester) async {
      final client = _Client()
        ..items = List.generate(
          320,
          (i) => _item(
            '$i',
            enabled: i.isEven,
            favorite: i == 319,
            kind: i.isEven
                ? MansouManagedSourceKind.comic
                : MansouManagedSourceKind.novel,
            health: i == 319
                ? MansouSourceHealth.restricted
                : MansouSourceHealth.suspectedBroken,
          ),
        );
      await pump(tester, client, width: 390);
      await tester.scrollUntilVisible(
        find.text('Source 319'),
        900,
        scrollable: find.byType(Scrollable).first,
        maxScrolls: 80,
      );
      await tester.pumpAndSettle();
      expect(find.text('Source 319'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.byType(TextField),
        -900,
        scrollable: find.byType(Scrollable).first,
        maxScrolls: 80,
      );
      await tester.enterText(find.byType(TextField), '319');
      await tester.pumpAndSettle();
      expect(find.text('Source 319'), findsOneWidget);
      expect(find.textContaining('Access restricted'), findsOneWidget);
      expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
      await tester.tap(find.text('Favorites'));
      await tester.pumpAndSettle();
      expect(find.text('Source 319'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'none');
      await tester.pumpAndSettle();
      expect(find.text('No matching sources'), findsOneWidget);
      expect(client.calls, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'type and enabled filters retain selections without remote writes',
    (tester) async {
      final client = _Client();
      await pump(tester, client);
      await tester.tap(find.byType(DropdownButton<MansouManagedSourceKind>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Books').last);
      await tester.pumpAndSettle();
      expect(find.text('Source one'), findsNothing);
      expect(find.text('Source three'), findsOneWidget);
      await tester.tap(find.byKey(const Key('select-visible-managed-sources')));
      await tester.pumpAndSettle();
      expect(find.text('1 selected'), findsOneWidget);
      await tester.tap(find.byType(DropdownButton<MansouManagedSourceKind>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('All').last);
      await tester.pumpAndSettle();
      expect(find.text('Source one'), findsOneWidget);
      expect(find.text('1 selected'), findsOneWidget);
      await tester.tap(find.byType(DropdownButton<bool>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Disabled').last);
      await tester.pumpAndSettle();
      expect(find.text('No matching sources'), findsOneWidget);
      expect(client.calls, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'long source names and keyboard-sized viewports remain scrollable',
    (tester) async {
      final client = _Client()
        ..items = [
          _item(
            'A very long source name with 中文 and many words to wrap across narrow screens',
          ),
        ];
      await pump(tester, client);
      tester.view.viewInsets = const FakeViewPadding(bottom: 340);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField));
      await tester.enterText(find.byType(TextField), 'source');
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byType(Switch));
      expect(find.byType(Switch), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'a late initial load after page exit cannot change UI or start writes',
    (tester) async {
      final gate = Completer<void>();
      final client = _Client()..loadGate = gate;
      await pump(tester, client);
      await tester.pumpWidget(const SizedBox());
      gate.complete();
      await tester.pumpAndSettle();
      expect(client.calls, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );
}
