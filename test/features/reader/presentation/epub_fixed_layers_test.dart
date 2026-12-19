import 'dart:typed_data';

import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/flow_layout_feature.dart';
import 'package:fbooks/features/reader/presentation/epub_fixed_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as image;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Uint8List png(int red) => image.encodePng(
    image.Image(width: 4, height: 4)..clear(image.ColorRgb8(red, 0, 0)),
  );
  final lower = png(100), upper = png(200);
  const source =
      '''<html><head><meta name="viewport" content="width=120,height=90"/>
 <style>body,div{margin:0;padding:0}
 #a,#b{position:absolute;left:0px;top:0px;width:60px;height:40px}
 #b{transform-origin:0% 0%;transform:translate(30px,20px)}
 img{position:absolute;left:0px;top:0px;width:100%;height:100%}</style></head>
 <body style="width:120px;height:90px"><div id="a"><img src="a.png"/></div>
 <div id="b"><img src="b.png"/></div></body></html>''';
  FlowChapter chapter({String html = source, List<FlowBlock>? blocks}) =>
      FlowChapter(
        index: 0,
        title: 'Layers',
        text: '',
        fixedLayoutHtml: html,
        layoutFeatures: {FlowLayoutFeature.fixedLayout},
        blocks: blocks ?? [FlowBlock.image(lower), FlowBlock.image(upper)],
      );

  test(
    'requires complete bounded bitmap blocks and unambiguous static placement',
    () async {
      for (final change in [
        ('30px,20px', '61px,20px'),
        ('30px,20px', '30px,51px'),
        ('30px,20px', '-1px,0px'),
        ('<head>', '<head><script/>'),
        ('<meta ', '<meta onload="run()" '),
        ('id="b"', 'id="b" onclick="click()"'),
        ('id="b"', 'id="a"'),
        ('b.png', 'https://example.org/b.png'),
        ('</style>', '#b{visibility:hidden}</style>'),
        ('</style>', 'div *{opacity:0}</style>'),
        ('</style>', '@import "style.css";</style>'),
        ('translate', 'rotate'),
        ('<img src="b.png"/>', '<button><img src="b.png"/></button>'),
        ('height:100%', 'height:99%'),
        ('width:60px', 'width:60px;z-index:-1'),
      ]) {
        expect(
          await FixedPageLayout.prepare(
            chapter(html: source.replaceFirst(change.$1, change.$2)),
          ),
          isNull,
          reason: change.toString(),
        );
      }
      final oversized = Uint8List.fromList(lower);
      ByteData.sublistView(oversized)
        ..setUint32(16, 4000)
        ..setUint32(20, 4000);
      for (final data in [
        null,
        Uint8List(0),
        oversized,
        Uint8List.sublistView(upper, 0, upper.length - 4),
      ]) {
        expect(
          await FixedPageLayout.prepare(
            chapter(blocks: [FlowBlock.image(lower), FlowBlock.image(data)]),
          ),
          isNull,
        );
      }
      expect(
        await FixedPageLayout.prepare(
          chapter(blocks: List.filled(3, FlowBlock.image(lower))),
        ),
        isNull,
      );
      expect(
        await FixedPageLayout.prepare(
          chapter(blocks: List.filled(17, FlowBlock.image(lower))),
        ),
        isNull,
      );
    },
  );

  Future<void> finishDecoding(WidgetTester tester) async {
    // 原生编解码回调和下一层的启动分别需要真实事件循环与测试帧。
    for (
      var i = 0;
      i < 100 && find.byType(CircularProgressIndicator).evaluate().isNotEmpty;
      i++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump();
    }
  }

  final jpeg = image.encodeJpg(
    image.Image(width: 7, height: 4)..clear(image.ColorRgb8(120, 30, 40)),
  );
  final mixed = source
      .replaceFirst('b.png', 'b.jpeg')
      .replaceFirst('</style>', '#a{z-index:2}</style>');
  test('rejects mismatched, truncated or rotated JPEG layers', () async {
    final exif = Uint8List.fromList(jpeg)..[3] = 0xe1;
    for (final block in [
      FlowBlock.image(upper),
      FlowBlock.image(jpeg, imageMediaType: 'image/png'),
      FlowBlock.image(exif),
      FlowBlock.image(Uint8List.sublistView(jpeg, 0, jpeg.length - 2)),
    ]) {
      expect(
        await FixedPageLayout.prepare(
          chapter(html: mixed, blocks: [FlowBlock.image(lower), block]),
        ),
        isNull,
      );
    }
  });

  testWidgets('explicit z-index reorders JPEG and PNG with their own frames', (
    tester,
  ) async {
    final layout = (await tester.runAsync(
      () async => await FixedPageLayout.prepare(
        chapter(
          html: mixed,
          blocks: [
            FlowBlock.image(lower),
            FlowBlock.image(jpeg, imageMediaType: 'image/jpeg'),
          ],
        ),
      ),
    ))!;
    await tester.pumpWidget(MaterialApp(home: layout.buildPage((_) {})));
    await finishDecoding(tester);
    final images = find.byType(RawImage);
    expect(tester.widgetList<RawImage>(images).map((w) => w.image!.width), [
      7,
      4,
    ]);
    expect(
      tester.getTopLeft(images.first).dx,
      greaterThan(tester.getTopLeft(images.last).dx),
    );
  });

  testWidgets('a corrupt upper image never exposes an incomplete page', (
    tester,
  ) async {
    final broken = Uint8List.fromList(upper);
    final payload = String.fromCharCodes(broken).indexOf('IDAT') + 4;
    broken[payload] = 0;
    final layout = (await tester.runAsync(
      () async => await FixedPageLayout.prepare(
        chapter(blocks: [FlowBlock.image(lower), FlowBlock.image(broken)]),
      ),
    ))!;
    await tester.pumpWidget(
      MaterialApp(
        home: layout.buildPage((_) {
          fail('image navigation');
        }),
      ),
    );
    await finishDecoding(tester);
    expect(find.byIcon(Icons.broken_image_outlined), findsOneWidget);
    expect(find.byType(RawImage), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
  });

  testWidgets('rotation and zoom reset reuse layers until the preview closes', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(390, 844));
    final layout = (await tester.runAsync(
      () async => await FixedPageLayout.prepare(chapter()),
    ))!;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: const Scaffold(body: Text('Open')),
      ),
    );
    final closed = showFixedPagePreview(
      tester.element(find.text('Open')),
      layout,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await finishDecoding(tester);
    await tester.pumpAndSettle();
    final images = find.byType(RawImage);
    final original = tester
        .widgetList<RawImage>(images)
        .map((layer) => layer.image!)
        .toList();
    expect(original, hasLength(2));
    await tester.binding.setSurfaceSize(const Size(844, 390));
    await tester.pump();
    expect(original.every((bitmap) => !bitmap.debugDisposed), isTrue);
    expect(
      tester.widgetList<RawImage>(images).map((w) => w.image),
      orderedEquals(original),
    );
    await tester.tap(find.byTooltip('Reset zoom'));
    await tester.pump();
    expect(
      tester.widgetList<RawImage>(images).map((w) => w.image),
      orderedEquals(original),
    );
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    expect(await closed, isNull);
    expect(original.every((bitmap) => bitmap.debugDisposed), isTrue);
  });

  testWidgets(
    'overlap follows source order with no navigation or shared cache entries',
    (tester) async {
      final layout = (await tester.runAsync(
        () async => await FixedPageLayout.prepare(
          chapter(
            blocks: [
              FlowBlock.group([FlowBlock.image(lower)]),
              FlowBlock.group([FlowBlock.image(upper)]),
            ],
          ),
        ),
      ))!;
      expect(layout.canSelect, isFalse);
      final cache = imageCache.currentSizeBytes;
      await tester.pumpWidget(
        MaterialApp(
          home: layout.buildPage((_) {
            fail('image navigation');
          }),
        ),
      );
      await finishDecoding(tester);
      final layers = tester
          .widgetList<RawImage>(find.byType(RawImage))
          .toList();
      expect(layers, hasLength(2));
      for (final (i, layer) in layers.indexed) {
        final bytes = await tester.runAsync(() => layer.image!.toByteData());
        expect(bytes!.getUint8(0), i == 0 ? 100 : 200);
        expect(layer.fit, BoxFit.fill);
      }
      final first = tester.getRect(find.byType(RawImage).first);
      final last = tester.getRect(find.byType(RawImage).last);
      expect((last.topLeft - first.center).distance, lessThan(.001));
      await tester.tapAt(first.center);
      await tester.pumpWidget(const SizedBox.shrink());
      expect(layers.every((l) => l.image!.debugDisposed), isTrue);
      expect(imageCache.currentSizeBytes, cache);
    },
  );
}
