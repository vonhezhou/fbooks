import 'dart:async';

import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/mansou/mansou_source_account.dart';
import 'package:fbooks/application/mansou/mansou_source_administration.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/features/mansou/presentation/mansou_source_account_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Accounts implements MansouSourceAccountClient {
  bool loggedIn = true;
  bool supported = true;
  String usernameLabel = 'Username';
  bool cookieNeedsInput = true;
  bool failLogin = false;
  bool failRefresh = false;
  int reads = 0, logins = 0, logouts = 0;
  Completer<void>? gate;
  MansouImportCancellation? pending;
  Map<String, String>? submitted;
  MansouSourceAccount state() => MansouSourceAccount(
    loggedIn: loggedIn,
    methods: supported
        ? [MansouLoginMethod.password, MansouLoginMethod.cookies]
        : [],
    fields: [
      MansouLoginField('username', usernameLabel),
      const MansouLoginField('password', 'Password', secret: true),
    ],
    cookieFields: cookieNeedsInput
        ? const [MansouLoginField('cookie-0', 'session', secret: true)]
        : const [],
  );
  @override
  Future<MansouSourceAccount> account(
    LibrarySource server,
    MansouManagedSourceKey key,
    MansouImportCancellation cancellation,
  ) async {
    reads++;
    if (failRefresh && reads > 1) throw StateError('private-refresh-secret');
    return state();
  }

  @override
  Future<MansouSourceAccount> login(
    LibrarySource server,
    MansouManagedSourceKey key,
    MansouSourceAccount capability,
    MansouLoginMethod method,
    Map<String, String> values,
    MansouImportCancellation cancellation,
  ) async {
    logins++;
    submitted = Map.of(values);
    pending = cancellation;
    await gate?.future;
    cancellation.check();
    if (failLogin) {
      loggedIn = false;
      throw StateError('private-submitted-password');
    }
    loggedIn = true;
    return state();
  }

  @override
  Future<MansouSourceAccount> logout(
    LibrarySource server,
    MansouManagedSourceKey key,
    MansouImportCancellation cancellation,
  ) async {
    logouts++;
    loggedIn = false;
    return state();
  }

  @override
  Future<List<MansouStoredCookie>> cookies(
    LibrarySource s,
    MansouManagedSourceKey k,
    MansouImportCancellation c,
  ) async => [];
  @override
  Future<void> importCookies(
    LibrarySource s,
    MansouManagedSourceKey k,
    Uri u,
    String text,
    MansouImportCancellation c,
  ) async => throw UnimplementedError();
  @override
  Future<void> clearCookies(
    LibrarySource s,
    MansouManagedSourceKey k,
    MansouImportCancellation c,
  ) async => throw UnimplementedError();
}

void main() {
  const server = LibrarySource(
    id: 'server',
    kind: LibrarySourceKind.mansou,
    name: 'Shared server',
  );
  const source = MansouManagedSource(
    key: (kind: MansouManagedSourceKind.novel, id: 'source'),
    name: 'Source',
    enabled: true,
    favorite: false,
  );
  Future<void> open(WidgetTester tester, _Accounts client) async {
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
          home: const MansouSourceAccountPage(server: server, source: source),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> fill(WidgetTester tester) async {
    await tester.enterText(
      find.byKey(const ValueKey(('account-field', 'username'))),
      'reader',
    );
    await tester.enterText(
      find.byKey(const ValueKey(('account-field', 'password'))),
      'private-submitted-password',
    );
  }

  Future<void> signIn(WidgetTester tester) async {
    final button = find.byKey(const ValueKey('account-login'));
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'login failure refreshes server state and clears all inputs without echoing secrets',
    (tester) async {
      final client = _Accounts()..failLogin = true;
      await open(tester, client);
      expect(find.text('Signed in to this source'), findsOneWidget);
      await fill(tester);
      await signIn(tester);
      expect(client.logins, 1);
      expect(client.reads, 2);
      expect(client.submitted, {
        'username': 'reader',
        'password': 'private-submitted-password',
      });
      expect(find.text('Not signed in to this source'), findsOneWidget);
      for (final field in tester.widgetList<TextFormField>(
        find.byType(TextFormField),
      )) {
        expect(field.controller!.text, isEmpty);
      }
      expect(find.textContaining('private-submitted-password'), findsNothing);
      expect(find.byKey(const ValueKey('account-error')), findsOneWidget);
    },
  );
  testWidgets(
    'failed state refresh cannot leave stale signed-in controls enabled',
    (tester) async {
      final client = _Accounts()
        ..failLogin = true
        ..failRefresh = true;
      await open(tester, client);
      await fill(tester);
      await signIn(tester);
      expect(find.text('Signed in to this source'), findsNothing);
      expect(find.byKey(const ValueKey('account-login')), findsNothing);
      expect(find.byKey(const ValueKey('account-logout')), findsNothing);
      expect(find.textContaining('private-refresh-secret'), findsNothing);
    },
  );
  testWidgets('changing login method removes previously typed credentials', (
    tester,
  ) async {
    final client = _Accounts();
    await open(tester, client);
    await fill(tester);
    await tester.tap(find.byType(DropdownButtonFormField<MansouLoginMethod>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cookie sign-in').last);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey(('account-field', 'password'))),
      findsNothing,
    );
    final field = tester.widget<TextFormField>(
      find.byKey(const ValueKey(('account-field', 'cookie-0'))),
    );
    expect(field.controller!.text, isEmpty);
    expect(
      tester
          .widget<TextField>(
            find.descendant(
              of: find.byKey(const ValueKey(('account-field', 'cookie-0'))),
              matching: find.byType(TextField),
            ),
          )
          .obscureText,
      isTrue,
    );
    expect(client.logins, 0);
  });
  testWidgets('shared session logout requires explicit confirmation', (
    tester,
  ) async {
    final client = _Accounts();
    await open(tester, client);
    final button = find.byKey(const ValueKey('account-logout'));
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(client.logouts, 0);
    await tester.tap(
      find.widgetWithText(FilledButton, 'Sign out and clear session'),
    );
    await tester.pumpAndSettle();
    expect(client.logouts, 1);
    expect(find.text('Not signed in to this source'), findsOneWidget);
  });
  testWidgets('advertised login with no input fields can still be submitted', (
    tester,
  ) async {
    final client = _Accounts()..cookieNeedsInput = false;
    await open(tester, client);
    await tester.tap(find.byType(DropdownButtonFormField<MansouLoginMethod>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cookie sign-in').last);
    await tester.pumpAndSettle();
    expect(find.byType(TextFormField), findsNothing);
    final button = find.byKey(const ValueKey('account-login'));
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(client.logins, 1);
    expect(client.submitted, isEmpty);
  });

  testWidgets(
    'novel field labels come from the server while request keys stay stable',
    (tester) async {
      final client = _Accounts()..usernameLabel = 'Email address';
      await open(tester, client);
      expect(find.text('Email address'), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey(('account-field', 'username'))),
        'reader@example.invalid',
      );
      await tester.enterText(
        find.byKey(const ValueKey(('account-field', 'password'))),
        'fixture-password',
      );
      await signIn(tester);
      expect(client.submitted, {
        'username': 'reader@example.invalid',
        'password': 'fixture-password',
      });
    },
  );

  testWidgets('unsupported capability never exposes a login submit', (
    tester,
  ) async {
    final client = _Accounts()..supported = false;
    await open(tester, client);
    expect(find.byKey(const ValueKey('account-login')), findsNothing);
    expect(find.byType(TextFormField), findsNothing);
    expect(client.logins, 0);
  });
  testWidgets(
    'closing a pending login cancels its response without resubmission',
    (tester) async {
      final gate = Completer<void>();
      final client = _Accounts()..gate = gate;
      await open(tester, client);
      await fill(tester);
      final button = find.byKey(const ValueKey('account-login'));
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pump();
      expect(client.logins, 1);
      await tester.pumpWidget(const SizedBox());
      expect(client.pending!.isCancelled, isTrue);
      gate.complete();
      await tester.pumpAndSettle();
      expect(client.logins, 1);
      expect(tester.takeException(), isNull);
    },
  );
}
