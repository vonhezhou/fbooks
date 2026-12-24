import 'package:fbooks/features/reader/presentation/desktop_original_view.dart';
import 'package:fbooks/features/reader/presentation/epub_original_viewport.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const factory = MethodChannel('fbooks/epub-desktop');
  test('桌面原版只接受当前章节生成的书内链接', () {
    final page = Uri.parse('epub-local://reader-1/OPS/text.xhtml');
    expect(desktopLinkId(page, '$page?fbooks-link=0'), 0);
    for (final uri in [
      'epub-local://reader-2/OPS/text.xhtml?fbooks-link=0',
      'https://example.invalid/?fbooks-link=0',
      '$page?fbooks-link=-1',
      '$page?fbooks-link=4096',
      '$page?fbooks-link=3#other',
    ]) {
      expect(desktopLinkId(page, uri), isNull);
    }
  });

  testWidgets('桌面原版弹窗期间隐藏原生窗口，返回正文后恢复尺寸', (tester) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    final sizes = <List<int>>[];
    late DesktopOriginalChannel channel;
    messenger.setMockMethodCallHandler(factory, (call) async {
      channel = DesktopOriginalChannel(call.arguments as int);
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'bounds') {
          sizes.add((call.arguments as List).cast<int>());
        }
        if (call.method == 'evaluate') {
          expect(call.arguments, endsWith('({"page":2})'));
          return '[1]';
        }
        return null;
      });
      return true;
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Padding(
          padding: const EdgeInsets.all(12),
          child: DesktopOriginalView(
            onCreated: (_) {},
            onFailure: () => fail('create'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final initial = sizes.single;
    expect(initial, [12, 12, 776, 576]);
    expect(
      await changeOriginalPage(channel, OriginalPageAction.next),
      OriginalPageResult.applied,
    );
    final context = tester.element(find.byType(DesktopOriginalView));
    showDialog<void>(context: context, builder: (_) => const AlertDialog());
    await tester.pumpAndSettle();
    expect(sizes.last, isEmpty);
    Navigator.pop(context);
    await tester.pumpAndSettle();
    expect(sizes.last, initial);
  });

  testWidgets('桌面宿主不可用时返回阅读页的失败处理', (tester) async {
    var failures = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: DesktopOriginalView(
          onCreated: (_) => fail('unexpected view'),
          onFailure: () => failures++,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(failures, 1);
  });
}
