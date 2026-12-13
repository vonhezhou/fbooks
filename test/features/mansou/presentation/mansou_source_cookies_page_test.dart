import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/mansou/mansou_source_account.dart';
import 'package:fbooks/application/mansou/mansou_source_administration.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/features/mansou/presentation/mansou_source_cookies_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Cookies implements MansouSourceAccountClient {
  var items = const [MansouStoredCookie('session', 'source.test')];
  int imports = 0, clears = 0;
  bool failImport = false;
  @override
  Future<List<MansouStoredCookie>> cookies(
    LibrarySource s,
    MansouManagedSourceKey k,
    MansouImportCancellation c,
  ) async => items;
  @override
  Future<void> importCookies(
    LibrarySource s,
    MansouManagedSourceKey k,
    Uri target,
    String text,
    MansouImportCancellation c,
  ) async {
    imports++;
    if (failImport) throw StateError('private-cookie-value');
    expect(target, Uri.parse('https://source.test/'));
    expect(text, 'session=private-cookie-value');
  }

  @override
  Future<void> clearCookies(
    LibrarySource s,
    MansouManagedSourceKey k,
    MansouImportCancellation c,
  ) async {
    clears++;
    items = [];
  }

  @override
  Future<MansouSourceAccount> account(
    LibrarySource s,
    MansouManagedSourceKey k,
    MansouImportCancellation c,
  ) => throw UnimplementedError();
  @override
  Future<MansouSourceAccount> login(
    LibrarySource s,
    MansouManagedSourceKey k,
    MansouSourceAccount a,
    MansouLoginMethod m,
    Map<String, String> v,
    MansouImportCancellation c,
  ) => throw UnimplementedError();
  @override
  Future<MansouSourceAccount> logout(
    LibrarySource s,
    MansouManagedSourceKey k,
    MansouImportCancellation c,
  ) => throw UnimplementedError();
}

void main() {
  const server = LibrarySource(
    id: 's',
    kind: LibrarySourceKind.mansou,
    name: 'Shared server',
  );
  const source = MansouManagedSource(
    key: (kind: MansouManagedSourceKind.comic, id: 'source'),
    name: 'Source',
    enabled: true,
    favorite: false,
  );
  Future<void> open(WidgetTester tester, _Cookies client) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          mansouSourceAccountClientProvider.overrideWithValue(client),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const MansouSourceCookiesPage(server: server, source: source),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> import(WidgetTester tester) async {
    await tester.enterText(
      find.byKey(const ValueKey('cookie-url')),
      'https://source.test/',
    );
    await tester.enterText(
      find.byKey(const ValueKey('cookie-text')),
      'session=private-cookie-value',
    );
    await tester.pump();
    final button = find.byKey(const ValueKey('cookie-import'));
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'Cookie import clears input and a failed request is never automatically replayed',
    (tester) async {
      final client = _Cookies()..failImport = true;
      await open(tester, client);
      await import(tester);
      expect(client.imports, 1);
      expect(find.textContaining('private-cookie-value'), findsNothing);
      final retry = find.widgetWithText(TextButton, 'Retry');
      await tester.ensureVisible(retry);
      await tester.tap(retry);
      await tester.pumpAndSettle();
      expect(client.imports, 1);
      expect(
        tester
            .widget<TextFormField>(find.byKey(const ValueKey('cookie-text')))
            .controller!
            .text,
        isEmpty,
      );
    },
  );
  testWidgets(
    'shared Cookie clear requires confirmation and refreshes metadata',
    (tester) async {
      final client = _Cookies();
      await open(tester, client);
      expect(find.text('session'), findsOneWidget);
      final clear = find.byKey(const ValueKey('cookie-clear'));
      await tester.ensureVisible(clear);
      await tester.tap(clear);
      await tester.pumpAndSettle();
      expect(client.clears, 0);
      await tester.tap(find.widgetWithText(FilledButton, 'Clear Cookies'));
      await tester.pumpAndSettle();
      expect(client.clears, 1);
      expect(find.text('session'), findsNothing);
      expect(find.text('No saved Cookies.'), findsOneWidget);
    },
  );
}
