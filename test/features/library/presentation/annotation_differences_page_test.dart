import 'package:fbooks/features/reader/presentation/reader_workspace_page.dart';

import 'dart:async';

import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/library/annotation_difference_migration.dart';
import 'package:fbooks/features/library/presentation/annotation_differences_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/annotation_difference_fixture.dart';

void main() {
  for (final size in [
    const Size(360, 800),
    const Size(800, 1000),
    const Size(1280, 900),
  ]) {
    testWidgets('自动恢复与整批撤销保留原记录：$size', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final fixture = AnnotationDifferenceFixture();
      await tester.runAsync(() async {
        await fixture.init();
        await fixture.seed();
      });
      addTearDown(fixture.close);
      final stamps = await tester.runAsync(fixture.stamps);
      await _show(tester, fixture);
      final undo = find.byKey(const Key('annotation-differences-undo'));
      await _settle(tester, () => undo.evaluate().isNotEmpty);
      await tester.scrollUntilVisible(
        undo,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining('Restored: 2'), findsOneWidget);
      expect(await tester.runAsync(fixture.stamps), stamps);
      expect(
        await tester.runAsync(() => fixture.repository.bindings('book')),
        hasLength(2),
      );
      await tester.runAsync(() => tester.tap(undo));
      await _settle(
        tester,
        () =>
            undo.evaluate().isEmpty &&
            find.text('Pending confirmation').evaluate().isNotEmpty,
      );
      final undoneNotice = find.textContaining('This batch was undone.');
      await tester.scrollUntilVisible(
        undoneNotice,
        -200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(undoneNotice, findsOneWidget);
      expect(
        (await tester.runAsync(() => fixture.repository.bindings('book')))!
            .every((b) => b.revokedAt != null),
        isTrue,
      );
      expect(await tester.runAsync(fixture.stamps), stamps);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('撤销后缩放仍能从差异页打开最新版本阅读器', (tester) async {
    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final fixture = AnnotationDifferenceFixture();
    await tester.runAsync(() async {
      await fixture.init();
      await fixture.seed();
    });
    addTearDown(fixture.close);
    final observer = _PagePushObserver();
    await _show(tester, fixture, navigatorObservers: [observer]);
    final undo = find.byKey(const Key('annotation-differences-undo'));
    await _settle(tester, () => undo.evaluate().isNotEmpty);
    await tester.runAsync(() => tester.tap(undo));
    await _settle(
      tester,
      () => find.textContaining('This batch was undone.').evaluate().isNotEmpty,
    );
    tester.view.physicalSize = const Size(1280, 800);
    await tester.pumpAndSettle();
    final entry = find.text('Open latest version to select a new position');
    await tester.runAsync(() async {
      await tester.tap(entry);
      final deadline = DateTime.now().add(const Duration(seconds: 5));
      while (observer.pushed.length < 2) {
        if (DateTime.now().isAfter(deadline)) {
          fail('Latest-reader route was not pushed after resize');
        }
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    });
    final route = observer.pushed.last as MaterialPageRoute<void>;
    final page = route.builder(
      tester.element(find.byType(AnnotationDifferencesPage)),
    );
    expect(page, isA<ReaderWorkspacePage>());
    expect((page as ReaderWorkspacePage).publication.id, 'book');
    expect(page.publication.assets, isNotEmpty);
    // 这里只验收跨页接线；正文、平台插件与持久化有各自的真实契约覆盖。
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  });

  testWidgets('变更引文保留新旧对照并提供正文手动选择入口', (tester) async {
    final fixture = AnnotationDifferenceFixture();
    await tester.runAsync(() async {
      await fixture.init();
      await fixture.seed(
        updated: 'First changed phrase.\nSecond target phrase.\n',
      );
    });
    addTearDown(fixture.close);
    await _show(tester, fixture);
    await _settle(
      tester,
      () => find.textContaining('Needs review: 1').evaluate().isNotEmpty,
    );
    expect(
      find.text('Open latest version to select a new position'),
      findsOneWidget,
    );
    final first = find.byKey(const ValueKey('annotation-difference-a'));
    await tester.scrollUntilVisible(
      first,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    final quotes = tester
        .widgetList<SelectableText>(
          find.descendant(of: first, matching: find.byType(SelectableText)),
        )
        .map((t) => t.data ?? '')
        .toList();
    expect(quotes, contains('First target'));
    expect(quotes.any((q) => q.contains('changed')), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('取消分析不提交绑定，失败重试仍使用正式迁移规则', (tester) async {
    final fixture = AnnotationDifferenceFixture();
    await tester.runAsync(() async {
      await fixture.init();
      await fixture.seed();
    });
    addTearDown(fixture.close);
    final gate = Completer<void>();
    final migration = _migration(fixture, gated: gate.future);
    await _show(tester, fixture, migration: migration);
    await tester.tap(find.byKey(const Key('annotation-differences-cancel')));
    gate.complete();
    await _settle(
      tester,
      () => find
          .text('Analysis cancelled. No migration was saved.')
          .evaluate()
          .isNotEmpty,
    );
    expect(
      await tester.runAsync(() => fixture.repository.bindings('book')),
      isEmpty,
    );
    await tester.pumpWidget(const SizedBox());
    var failOnce = true;
    final retryable = AnnotationDifferenceMigration(
      versions: fixture.repository,
      publications: fixture.books,
      annotations: fixture.annotations,
      files: fixture.files,
      codec: differenceCodec,
      openSource: (book, version) async {
        if (failOnce) {
          failOnce = false;
          throw StateError('Controlled external file-open failure');
        }
        return fixture.sources.open(book, version);
      },
    );
    await _show(tester, fixture, migration: retryable);
    await _settle(tester, () => find.text('Retry').evaluate().isNotEmpty);
    expect(
      await tester.runAsync(() => fixture.repository.bindings('book')),
      isEmpty,
    );
    await tester.runAsync(() => tester.tap(find.text('Retry')));
    await _settle(
      tester,
      () => find.textContaining('Restored: 2').evaluate().isNotEmpty,
    );
    expect(
      await tester.runAsync(() => fixture.repository.bindings('book')),
      hasLength(2),
    );
  });
}

AnnotationDifferenceMigration _migration(
  AnnotationDifferenceFixture fixture, {
  required Future<void> gated,
}) => AnnotationDifferenceMigration(
  versions: fixture.repository,
  publications: fixture.books,
  annotations: fixture.annotations,
  files: fixture.files,
  codec: differenceCodec,
  openSource: (book, version) async {
    await gated;
    return fixture.sources.open(book, version);
  },
);

Future<void> _show(
  WidgetTester tester,
  AnnotationDifferenceFixture fixture, {
  AnnotationDifferenceMigration? migration,
  List<NavigatorObserver> navigatorObservers = const [],
}) async {
  final publication = await tester.runAsync(
    () => fixture.books.findById('book'),
  );
  await tester.runAsync(
    () => tester.pumpWidget(
      ProviderScope(
        overrides: [
          localDatabaseProvider.overrideWithValue(fixture.db),
          publicationRepositoryProvider.overrideWithValue(fixture.books),
          publicationVersionRepositoryProvider.overrideWithValue(
            fixture.repository,
          ),
          readingAnnotationRepositoryProvider.overrideWithValue(
            fixture.annotations,
          ),
          publicationVersionsProvider.overrideWithValue(fixture.service),
          annotationDifferenceMigrationProvider.overrideWithValue(
            migration ?? fixture.migration,
          ),
        ],
        child: MaterialApp(
          navigatorObservers: navigatorObservers,
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: AnnotationDifferencesPage(
            publication: publication!,
            sourceVersion: fixture.oldVersion,
          ),
        ),
      ),
    ),
  );
}

Future<void> _settle(WidgetTester tester, bool Function() ready) async {
  final deadline = DateTime.now().add(const Duration(seconds: 5));
  while (!ready()) {
    if (DateTime.now().isAfter(deadline)) {
      fail(
        'The external file/SQLite operation did not reach its expected UI state: ${tester.widgetList<Text>(find.byType(Text)).map((t) => t.data).toList()}',
      );
    }
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

class _PagePushObserver extends NavigatorObserver {
  final pushed = <Route<dynamic>>[];
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    pushed.add(route);
  }
}
