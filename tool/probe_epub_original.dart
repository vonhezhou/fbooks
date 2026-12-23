// 在独立模拟器运行 tool/flutter run -t tool/probe_epub_original.dart。
// 直接向正式宿主提供合成样章，独立验证 CSP，不依赖 EPUB 清理器提前删除脚本。
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fbooks/features/reader/presentation/epub_original_viewport.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:window_manager/window_manager.dart';

const _type = 'fbooks/epub-original';
const _url = 'epub-local://reader-probe/chapter.xhtml';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (Platform.isMacOS) {
    // 宿主默认隐藏窗口，需显示后才能等待平台视图的合成帧。
    await windowManager.ensureInitialized();
    await windowManager.show();
  }
  final created = Completer<int>();
  if (!Platform.isAndroid && !Platform.isIOS && !Platform.isMacOS) {
    throw UnsupportedError('Android, iOS or macOS required');
  }
  runApp(
    MaterialApp(
      home: Scaffold(
        body: SafeArea(
          child: Platform.isAndroid
              ? AndroidView(
                  viewType: _type,
                  onPlatformViewCreated: created.complete,
                )
              : Platform.isIOS
              ? UiKitView(
                  viewType: _type,
                  onPlatformViewCreated: created.complete,
                )
              : AppKitView(
                  viewType: _type,
                  onPlatformViewCreated: created.complete,
                ),
        ),
      ),
    ),
  );
  try {
    final id = await created.future.timeout(const Duration(seconds: 15));
    await _verify(MethodChannel('$_type/$id'));
    debugPrint('EPUB_ORIGINAL_PROBE PASS');
  } catch (error) {
    debugPrint('EPUB_ORIGINAL_PROBE FAIL $error');
    exitCode = 1;
  } finally {
    runApp(const SizedBox());
    await WidgetsBinding.instance.endOfFrame;
    exit(exitCode);
  }
}

Future<void> _verify(MethodChannel channel) async {
  final lines = List.generate(200, (i) => '段落𠮷$i');
  // 只移除首个章标题，后续同名小节仍计入偏移。
  const subtitle = '一';
  const tableText = '表首表尾';
  final rows = List.generate(8, (i) => '长表第$i行');
  final text = '$subtitle${lines.join()}插图${rows.join()}表前$tableText';
  final illustrated =
      '<div style="break-before:column">插图'
      '<img src="figure.svg" data-fbooks-image="3" '
      'style="display:block;width:50%;height:35vh"></div>'
      '<table style="break-before:column"><tbody>'
      '${rows.map((row) => '<tr><td style="height:30vh">$row</td></tr>').join()}'
      '</tbody></table>';
  const table =
      '<div style="break-before:column;height:60vh">表前</div>'
      '<table style="border-spacing:0"><tbody>'
      '<tr><td style="height:25vh">表首</td></tr>'
      '<tr><td style="height:25vh">表尾</td></tr>'
      '</tbody></table>';
  final html = '''<!doctype html><html><head>
<meta name="viewport" content="width=device-width, initial-scale=1">
<script>window.addEventListener("load",()=>document.body.append("SCRIPT"))</script>
</head><body onload="document.body.append('EVENT')"><h2><span>一</span></h2><h3>$subtitle</h3>${lines.map((line) => '<p style="height:60px">$line</p>').join()}$illustrated$table</body></html>''';
  final ready = Completer<bool>();
  channel.setMethodCallHandler((call) async {
    if (call.method == 'read' && call.arguments == _url) {
      return {'type': 'text/html', 'bytes': utf8.encode(html)};
    }
    if (call.method == 'read' &&
        call.arguments == 'epub-local://reader-probe/figure.svg') {
      const svg = '<svg xmlns="http://www.w3.org/2000/svg" width="100" '
          'height="100"><rect width="100" height="100" fill="blue"/></svg>';
      return {'type': 'image/svg+xml', 'bytes': utf8.encode(svg)};
    }
    if (!ready.isCompleted &&
        (call.method == 'ready' || call.method == 'failed')) {
      ready.complete(call.method == 'ready');
    }
    return null;
  });
  try {
    final opened = await channel.invokeMethod<bool>('open', {
      'url': _url,
      'fixed': false,
      'measure': true,
    });
    if (opened != true ||
        !await ready.future.timeout(const Duration(seconds: 15))) {
      throw StateError('Chapter failed to load');
    }
    if (await readOriginalSelection(channel) != null) {
      throw StateError('Unexpected selection');
    }
    // 章末无法把末字滚到页首，关闭时应回读合成后稳定的首字。
    final end = await readOriginalViewport(channel, seek: text.length - 1);
    await WidgetsBinding.instance.endOfFrame;
    final settled = await readOriginalViewport(channel);
    if (end == null ||
        end.body != text ||
        end.start < text.indexOf(lines.last) ||
        end != settled) {
      throw StateError(
        'Unstable chapter end: ${end?.start} -> ${settled?.start}, '
        'scroll=${end?.scroll} -> ${settled?.scroll}',
      );
    }
    for (final line in [50, 120]) {
      final offset = text.indexOf(lines[line]);
      final ranges = [offset, offset + lines[line].length, line == 50 ? 0 : 3];
      if (!await paintOriginalHighlights(channel, ranges)) {
        throw StateError('Highlight unavailable at $line');
      }
      final moved = await readOriginalViewport(channel, seek: offset);
      // 平台视图在下一帧合成，先核对合成后的视口，再按比例测试命中。
      await WidgetsBinding.instance.endOfFrame;
      final current = await readOriginalViewport(channel);
      if (moved?.body != text || current?.body != text) {
        throw StateError('Missing or modified chapter text at $line');
      }
      // 定位后第一行靠近视口左上角，右侧留白不应触发编辑。
      final hit = await readOriginalHits(channel, .04, .01);
      final blank = await readOriginalHits(channel, .9, .01);
      if (hit.length != 1 ||
          hit.single != (ranges.first, ranges[1]) ||
          blank.isNotEmpty) {
        throw StateError(
          'Unexpected hit at $line: $hit / $blank, '
          'view=${current?.size} start=${current?.start} scroll=${current?.scroll}',
        );
      }
      if (moved?.start != offset || current?.start != offset) {
        throw StateError(
          'Expected $offset, got ${moved?.start}, ${current?.start}',
        );
      }
    }
    // 使用正式通道，核对跨栏往返、重排和切回滚动模式后的原文。
    Future<int> page(OriginalPageAction action) async {
      final result = await changeOriginalPage(channel, action);
      await WidgetsBinding.instance.endOfFrame;
      final view = await readOriginalViewport(channel);
      if (result != OriginalPageResult.applied ||
          view == null ||
          view.body != text) {
        throw StateError('Pagination failed: $action $result');
      }
      return view.start;
    }

    final first = await page(OriginalPageAction.paginate);
    final next = await page(OriginalPageAction.next);
    final back = await page(OriginalPageAction.previous);
    if (next <= first || back != first) {
      throw StateError('Unexpected page offsets: $first $next $back');
    }
    final figure = await readOriginalViewport(channel, seek: text.indexOf('插图'));
    final images = <int>[];
    await readOriginalHits(channel, .25, .2, onImage: images.add);
    if (figure == null || images.length != 1 || images.single != 3) {
      throw StateError('Image missed: $images');
    }
    await readOriginalHits(channel, .85, .2, onImage: images.add);
    if (images.length != 1) throw StateError('Blank area triggered image');
    // 超过两页的长表应可逐行定位，且不能逆序或全部挤在同一页。
    final columns = <num>{};
    for (final row in rows) {
      final view = await readOriginalViewport(channel, seek: text.indexOf(row));
      if (view == null ||
          view.body != text ||
          (columns.isNotEmpty && view.scroll.$1 < columns.last)) {
        throw StateError('Unreachable or out-of-order row: $row');
      }
      columns.add(view.scroll.$1);
    }
    if (columns.length < 3) throw StateError('Long table clipped: $columns');
    // 栏末只够放第一行，两行合起来能放进新的一栏。
    final start = text.indexOf(tableText);
    final top = await readOriginalViewport(channel, seek: start);
    final bottom = await readOriginalViewport(channel, seek: start + 2);
    if (top == null || bottom == null || top.scroll != bottom.scroll) {
      throw StateError('Short table split across pages');
    }
    final pin = text.indexOf(lines[120]);
    if (await readOriginalViewport(channel, seek: pin) == null ||
        !await applyOriginalFontScale(channel, 150) ||
        await page(OriginalPageAction.scroll) != pin ||
        !await applyOriginalFontScale(channel, 100) ||
        (await readOriginalViewport(channel, seek: pin))?.start != pin) {
      throw StateError('Original position lost after reflow');
    }
    if (!await paintOriginalHighlights(channel, [])) {
      throw StateError('Could not clear highlights');
    }
    if (const bool.fromEnvironment('VERIFY_SELECTION')) {
      debugPrint('SELECT_TEXT_NOW');
      for (var i = 0; i < 60; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 250));
        final selection = await readOriginalSelection(channel);
        if (selection == null) continue;
        if (selection.body != text ||
            selection.start < text.indexOf(lines[120]) ||
            selection.end > text.length) {
          throw StateError('Incorrect selected range');
        }
        debugPrint('Selected ${selection.start}..${selection.end}');
        return;
      }
      throw StateError('No selection received');
    }
  } finally {
    channel.setMethodCallHandler(null);
    await channel.invokeMethod<void>('close');
  }
}
