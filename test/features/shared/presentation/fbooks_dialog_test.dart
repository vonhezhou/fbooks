import 'package:fbooks/app/theme.dart';
import 'package:fbooks/features/shared/presentation/fbooks_dialog.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/source_visual_capture.dart';

void main() {
  setUpAll(loadSourcePreviewFonts);

  Future<void> pumpDialog(
    WidgetTester tester, {
    required Size size,
    required Brightness brightness,
    required WidgetBuilder builder,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      RepaintBoundary(
        key: const Key('dialog-preview'),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: sourcePreviewTheme(buildFbooksTheme(brightness)),
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () =>
                    showDialog<void>(context: context, builder: builder),
                child: const Text('打开'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('打开'));
    await tester.pumpAndSettle();
  }

  for (final size in [
    const Size(390, 844),
    const Size(800, 1000),
    const Size(1280, 820),
  ]) {
    for (final brightness in Brightness.values) {
      testWidgets('form remains operable with keyboard at $size $brightness', (
        tester,
      ) async {
        await pumpDialog(
          tester,
          size: size,
          brightness: brightness,
          builder: (context) => FbooksDialog(
            title: const Text('添加 Mansou 服务器'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final label in ['服务器地址', 'API Token（可选）', '名称']) ...[
                  TextField(decoration: InputDecoration(labelText: label)),
                  const SizedBox(height: 16),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('取消'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('保存'),
              ),
            ],
          ),
        );
        await captureSourcePreview(
          tester,
          const Key('dialog-preview'),
          '/tmp/fbooks-dialog-form-${size.width.toInt()}-${brightness.name}.png',
        );
        tester.view.viewInsets = const FakeViewPadding(bottom: 300);
        addTearDown(tester.view.resetViewInsets);
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byType(TextField).last);
        await tester.enterText(find.byType(TextField).last, 'nuc');
        await tester.pumpAndSettle();
        expect(
          tester.getBottomRight(find.text('保存')).dy,
          lessThan(size.height - 300),
        );
        await tester.tap(find.text('保存'));
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsNothing);
        expect(tester.takeException(), isNull);
      });

      testWidgets('destructive confirmation and close at $size $brightness', (
        tester,
      ) async {
        await pumpDialog(
          tester,
          size: size,
          brightness: brightness,
          builder: (context) => FbooksDialog(
            destructive: true,
            title: const Text('移除书籍'),
            content: const Text('从书库中移除这本书，并选择是否保留已下载的文件。'),
            actions: [
              TextButton(onPressed: () {}, child: const Text('取消')),
              TextButton(onPressed: () {}, child: const Text('保留文件')),
              FilledButton(onPressed: () {}, child: const Text('移除并删除文件')),
            ],
          ),
        );
        await captureSourcePreview(
          tester,
          const Key('dialog-preview'),
          '/tmp/fbooks-dialog-remove-${size.width.toInt()}-${brightness.name}.png',
        );
        await tester.tap(find.byIcon(Icons.close));
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('close and Escape respect an in-flight save', (tester) async {
    var saving = true;
    late StateSetter update;
    await pumpDialog(
      tester,
      size: const Size(390, 844),
      brightness: Brightness.light,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          update = setState;
          return PopScope(
            canPop: !saving,
            child: const FbooksDialog(
              title: Text('保存服务器'),
              content: Text('正在保存'),
            ),
          );
        },
      ),
    );
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    update(() => saving = false);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
  });
}
