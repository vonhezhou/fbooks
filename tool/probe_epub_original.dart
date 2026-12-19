// 在独立模拟器运行 tool/flutter run -t tool/probe_epub_original.dart。
// 直接向正式宿主提供合成样章，独立验证 CSP，不依赖 EPUB 清理器提前删除脚本。
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fbooks/features/reader/presentation/epub_original_viewport.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const _type = 'fbooks/epub-original';
const _url = 'epub-local://reader-probe/chapter.xhtml';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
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
  final text = subtitle + lines.join();
  final html = '''<!doctype html><html><head>
<meta name="viewport" content="width=device-width, initial-scale=1">
<script>window.addEventListener("load",()=>document.body.append("SCRIPT"))</script>
</head><body onload="document.body.append('EVENT')"><h2><span>一</span></h2><h3>$subtitle</h3>${lines.map((line) => '<p style="height:60px">$line</p>').join()}</body></html>''';
  final ready = Completer<bool>();
  channel.setMethodCallHandler((call) async {
    if (call.method == 'read' && call.arguments == _url) {
      return {'type': 'text/html', 'bytes': utf8.encode(html)};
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
