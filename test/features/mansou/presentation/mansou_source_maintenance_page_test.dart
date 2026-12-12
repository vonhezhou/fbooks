import 'dart:async';
import 'dart:io';

import 'package:fbooks/app/providers.dart';
import 'package:fbooks/app/theme.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/features/mansou/presentation/mansou_source_maintenance_page.dart';
import 'package:fbooks/features/shared/presentation/fbooks_dialog.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/mansou_maintenance_fakes.dart';
import '../../../support/source_visual_capture.dart';

void main() {
  final source = LibrarySource(
    id: 'test',
    kind: LibrarySourceKind.mansou,
    name: 'Owned server',
    endpoint: Uri.parse('https://server.test/'),
  );
  setUpAll(loadSourcePreviewFonts);
  Future<void> pump(
    WidgetTester t,
    MaintenanceServerFake fake, {
    double width = 390,
    Brightness brightness = Brightness.light,
  }) async {
    t.view.physicalSize = Size(width, 900);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final baseTheme = sourcePreviewTheme(buildFbooksTheme(brightness));
    final theme = Platform.environment['FBOOKS_VISUAL_FONT'] == null
        ? baseTheme
        : baseTheme.copyWith(
            appBarTheme: baseTheme.appBarTheme.copyWith(
              titleTextStyle: baseTheme.appBarTheme.titleTextStyle?.copyWith(
                fontFamily: 'SourcePreview',
              ),
            ),
          );
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          mansouSourceMaintenanceClientProvider.overrideWithValue(fake),
          mansouSourceAdministrationClientProvider.overrideWithValue(fake),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          theme: theme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: RepaintBoundary(
            key: const Key('maintenance-preview'),
            child: MansouSourceMaintenancePage(source: source),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  Finder dialogText(String text) => find.ancestor(
    of: find.descendant(
      of: find.byType(FbooksDialog),
      matching: find.text(text),
    ),
    matching: find.byWidgetPredicate((widget) => widget is ButtonStyleButton),
  );

  for (final width in [390.0, 800.0, 1280.0]) {
    for (final brightness in Brightness.values) {
      testWidgets('明确删除范围、内置保护及只重试原失败目标 $width $brightness', (t) async {
        final fake = MaintenanceServerFake()..failedRemovals.add('b');
        await pump(t, fake, width: width, brightness: brightness);
        await tap(t, find.text('Select filtered results'));
        await tap(t, find.text('Remove selected sources (2)'));
        expect(find.textContaining('Owned server\nTargets:'), findsOneWidget);
        expect(find.textContaining('Source builtin (builtin)'), findsNothing);
        await tap(t, dialogText('Cancel'));
        expect(fake.calls, isEmpty);
        await tap(t, find.text('Remove selected sources (2)'));
        await tap(t, dialogText('Remove selected sources'));
        expect(
          fake.calls.where((c) => c.action == 'remove').map((c) => c.ids),
          [
            ['a'],
            ['b'],
          ],
        );
        expect(find.textContaining('Pause or cancel'), findsOneWidget);
        fake.failedRemovals.clear();
        await tap(t, find.text('Retry'));
        expect(
          fake.calls.where((c) => c.action == 'remove').map((c) => c.ids),
          [
            ['a'],
            ['b'],
            ['b'],
          ],
        );
        expect(fake.installed.single.canRemove, isFalse);
        expect(t.takeException(), isNull);
      });
    }
  }

  testWidgets('安装先确认准确脚本变体，显示无更新并回读新版本', (t) async {
    final fake = MaintenanceServerFake();
    await pump(t, fake);
    await tap(t, find.text('Available comic sources'));
    expect(find.text('Already at this version'), findsOneWidget);
    await tap(t, find.byKey(const ValueKey('install-a#new.js')));
    expect(find.textContaining('new.js'), findsWidgets);
    expect(fake.calls, isEmpty);
    await tap(t, dialogText('Install'));
    expect(fake.calls.single.ids, ['a#new.js']);
    expect(find.text('Available: 2.0.0 · Installed: 2.0.0'), findsOneWidget);
  });

  testWidgets('失去连接保留旧列表，重新读取前禁用写入', (t) async {
    final fake = MaintenanceServerFake();
    await pump(t, fake);
    fake.failLoad = true;
    await tap(t, find.byTooltip('Retry'));
    expect(find.text('Source a'), findsOneWidget);
    expect(find.textContaining('previous list is retained'), findsOneWidget);
    final button = t.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Remove selected sources (0)'),
    );
    expect(button.onPressed, isNull);
    fake.failLoad = false;
    await tap(t, find.byTooltip('Retry'));
    expect(find.textContaining('previous list is retained'), findsNothing);
  });

  testWidgets('订阅新增编辑和删除确认保持准确类型，内置小说组不可修改', (t) async {
    final fake = MaintenanceServerFake();
    await pump(t, fake);
    await tap(t, find.text('Subscriptions'));
    await tap(t, find.text('Add subscription'));
    await t.enterText(find.byKey(const Key('subscription-name')), 'New repo');
    await t.enterText(
      find.byKey(const Key('subscription-url')),
      'https://rules.test/index.json',
    );
    await tap(t, dialogText('Cancel'));
    expect(fake.calls, isEmpty);
    await tap(t, find.text('Add subscription'));
    await t.enterText(find.byKey(const Key('subscription-name')), 'New repo');
    await t.enterText(
      find.byKey(const Key('subscription-url')),
      'https://rules.test/index.json',
    );
    await tap(t, dialogText('Save'));
    expect(fake.calls.single.ids.take(4), [
      'comic',
      'new',
      'New repo',
      'https://rules.test/index.json',
    ]);
    // 每行按钮通过其卡片范围定位，避免操作另一订阅。
    final card = find.ancestor(
      of: find.text('New repo'),
      matching: find.byType(Card),
    );
    await tap(
      t,
      find.descendant(of: card, matching: find.text('Remove subscription')),
    );
    expect(find.textContaining('Installed plugins remain'), findsOneWidget);
    await tap(t, dialogText('Cancel'));
    expect(fake.calls, hasLength(1));
    await tap(
      t,
      find.descendant(of: card, matching: find.text('Remove subscription')),
    );
    await tap(t, dialogText('Remove subscription'));
    expect(fake.calls.last.ids, ['new']);
    expect(fake.groups.any((r) => r.id == 'local'), isTrue);
    expect(t.takeException(), isNull);
  });

  testWidgets('小说导入展示拒绝数与原因，取消在途请求不自动重放', (t) async {
    final fake = MaintenanceServerFake();
    await pump(t, fake);
    await tap(t, find.text('Import novel JSON'));
    await t.enterText(
      find.byKey(const Key('novel-rules-json')),
      '[{"bookSourceName":"Owned"}]',
    );
    await tap(t, dialogText('Import novel JSON'));
    expect(find.text('1 imported; 1 rejected.'), findsOneWidget);
    expect(find.textContaining('Browser-dependent download'), findsOneWidget);
    await tap(t, dialogText('Close'));
    expect(fake.calls, hasLength(1));
    fake.gate = Completer<void>();
    await tap(t, find.text('Import novel JSON'));
    await t.enterText(find.byKey(const Key('novel-rules-json')), '{}');
    await t.tap(dialogText('Import novel JSON'));
    await t.pump();
    await t.tap(dialogText('Cancel'));
    await t.pumpAndSettle();
    fake.gate!.complete();
    await t.pumpAndSettle();
    expect(fake.calls, hasLength(2));
    expect(
      find.textContaining('nothing retries automatically'),
      findsOneWidget,
    );
  });

  testWidgets('横竖屏和键盘占用下的订阅表单保持可取消', (t) async {
    final fake = MaintenanceServerFake();
    await pump(t, fake, width: 800);
    await tap(t, find.text('Subscriptions'));
    await tap(t, find.text('Add subscription'));
    t.view.physicalSize = const Size(900, 390);
    t.view.viewInsets = const FakeViewPadding(bottom: 150);
    addTearDown(t.view.resetViewInsets);
    await t.pumpAndSettle();
    await tap(t, dialogText('Cancel'));
    expect(fake.calls, isEmpty);
    expect(t.takeException(), isNull);
  });

  if (Platform.environment['FBOOKS_VISUAL_FONT'] != null) {
    testWidgets('实际受影响页面三尺寸明暗视觉副本', (t) async {
      for (final width in [390.0, 800.0, 1280.0]) {
        for (final brightness in Brightness.values) {
          await pump(
            t,
            MaintenanceServerFake(),
            width: width,
            brightness: brightness,
          );
          for (final tab in [
            'Installed sources',
            'Available comic sources',
            'Subscriptions',
          ]) {
            await tap(t, find.text(tab));
            await captureSourcePreview(
              t,
              const Key('maintenance-preview'),
              '/private/tmp/fbooks-src01-${width.toInt()}-${brightness.name}-${tab.split(' ').first}.png',
            );
          }
        }
      }
    });
  }
}
