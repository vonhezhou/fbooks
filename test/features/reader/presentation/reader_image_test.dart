import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fbooks/features/reader/presentation/reader_image.dart';
import 'package:fbooks/features/reader/presentation/reader_svg_loader.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:xml/xml.dart';

import '../../../support/svg_fixture.dart';
import '../../../../tool/epub_raster_image_readiness.dart';

Future<Uint8List> _png(Size size) async {
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawColor(Colors.blue, BlendMode.src);
  final picture = recorder.endRecording();
  final image = await picture.toImage(size.width.toInt(), size.height.toInt());
  try {
    return (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer
        .asUint8List();
  } finally {
    image.dispose();
    picture.dispose();
  }
}

Future<void> _decode(WidgetTester tester) async {
  final headers = find.byType(FutureBuilder<Size>);
  if (headers.evaluate().isNotEmpty) {
    final future = tester.widget<FutureBuilder<Size>>(headers).future!;
    await tester.runAsync(() async {
      try {
        await future;
      } catch (_) {
        /* 损坏输入由实际控件显示错误。 */
      }
    });
    await tester.pump();
  }
  final images = find.byType(Image);
  if (images.evaluate().isNotEmpty) {
    final image = tester.widget<Image>(images);
    await tester.runAsync(
      () => precacheImage(
        image.image,
        tester.element(images),
        onError: (_, _) {},
      ),
    );
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

void main() {
  test('SVG x lists preserve spaces, trailing text, style and baseline', () {
    const source =
        '<svg xmlns="http://www.w3.org/2000/svg">'
        '<style>.title {font-size:12px;fill:#771122}</style>'
        '<text transform="translate(2 3)">'
        '<tspan class="title" x="0, 7 12.5" y="18">É ʀ!</tspan>'
        '</text></svg>';
    final output = XmlDocument.parse(positionSvgText(source));
    final line = output.findAllElements('text').single;
    expect(line.getAttribute('transform'), 'translate(2 3)');
    final span = line.childElements.single;
    expect(span.innerText, 'É ʀ!');
    expect(span.getAttribute('y'), '18');
    expect(span.getAttribute('font-size'), '12px');
    expect(span.getAttribute('fill'), '#771122');
    expect(span.childElements.map((e) => (e.getAttribute('x'), e.innerText)), [
      ('0', 'É'),
      ('7', ' '),
      ('12.5', 'ʀ!'),
    ]);
  });

  test(
    'SVG leaves ambiguous or oversized text runs to the existing fallback',
    () {
      for (final (x, text) in [
        ('1,2', 'e\u0301'),
        ('1,2', 'A😀'),
        ('0,1,2', 'AB'),
        ('0,NaN', 'AB'),
        ('0,1', '<tspan>AB</tspan>'),
        (List.filled(10000, '1').join(','), 'X' * 10000),
      ]) {
        final source = '<svg><text><tspan x="$x">$text</tspan></text></svg>';
        expect(positionSvgText(source), same(source));
      }
    },
  );

  testWidgets('reader paints both glyphs at the given SVG x coordinates', (
    tester,
  ) async {
    const source =
        '<svg xmlns="http://www.w3.org/2000/svg" width="100" height="32">'
        '<text font-size="12"><tspan x="5,70" y="20">AB</tspan></text></svg>';
    final bytes = Uint8List.fromList(utf8.encode(source));
    await tester.pumpWidget(
      MaterialApp(
        home: ReaderImage(
          bytes: bytes,
          mediaType: 'image/svg+xml',
          intrinsicWidth: 100,
          intrinsicHeight: 32,
          maxWidth: 100,
          maxHeight: 32,
        ),
      ),
    );
    final loader = tester
        .widget<SvgPicture>(find.byType(SvgPicture))
        .bytesLoader;
    final bands = await tester.runAsync(() async {
      final pic = await vg.loadPicture(loader, null);
      final frame = await pic.picture.toImage(100, 32);
      try {
        final data = (await frame.toByteData())!;
        final painted = <int>{};
        for (var y = 0; y < 32; y++) {
          for (var x = 0; x < 100; x++) {
            if (data.getUint8((100 * y + x) * 4 + 3) > 0) painted.add(x ~/ 25);
          }
        }
        return painted;
      } finally {
        frame.dispose();
        pic.picture.dispose();
      }
    });
    expect(bands, containsAll([0, 2]));
    expect(bands, isNot(contains(1)));
    expect(utf8.decode(bytes), source);
  });

  for (final (name, source, bounds, ratio, decoded) in [
    (
      'wide',
      const Size(1200, 600),
      const Size(200, 100),
      3.0,
      const Size(600, 300),
    ),
    (
      'tall',
      const Size(600, 1200),
      const Size(200, 100),
      3.0,
      const Size(150, 300),
    ),
    (
      'small original',
      const Size(32, 16),
      const Size(200, 100),
      3.0,
      const Size(32, 16),
    ),
    (
      'low pixel ratio',
      const Size(1200, 600),
      const Size(200, 100),
      0.75,
      const Size(200, 100),
    ),
    (
      'height only',
      const Size(600, 1200),
      const Size(double.infinity, 100),
      3.0,
      const Size(150, 300),
    ),
    (
      'unbounded',
      const Size(320, 160),
      Size.infinite,
      3.0,
      const Size(320, 160),
    ),
    (
      'fractional bounds',
      const Size(1201, 601),
      const Size(201.5, 80.25),
      2.75,
      const Size(441, 221),
    ),
  ]) {
    testWidgets('raster $name preserves layout at bounded decode size', (
      tester,
    ) async {
      tester.view.devicePixelRatio = ratio;
      tester.view.physicalSize = Size(1200 * ratio, 900 * ratio);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final bytes = (await tester.runAsync(() => _png(source)))!;
      Widget app(Widget child) => MaterialApp(
        home: Scaffold(
          body: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: bounds.width,
                maxHeight: bounds.height,
              ),
              child: child,
            ),
          ),
        ),
      );
      await tester.pumpWidget(app(Image.memory(bytes, fit: BoxFit.contain)));
      await _decode(tester);
      final before = tester.getSize(find.byType(RawImage));
      List<double> intrinsic(RenderBox box) => [
        box.getMinIntrinsicWidth(80),
        box.getMaxIntrinsicWidth(80),
        box.getMinIntrinsicHeight(120),
        box.getMaxIntrinsicHeight(120),
        box.getMaxIntrinsicWidth(double.infinity),
        box.getMaxIntrinsicHeight(double.infinity),
      ];
      final beforeIntrinsic = intrinsic(
        tester.renderObject<RenderBox>(find.byType(RawImage)),
      );

      await tester.pumpWidget(
        app(
          ReaderImage(
            bytes: bytes,
            maxWidth: bounds.width,
            maxHeight: bounds.height,
          ),
        ),
      );
      await _decode(tester);
      final raw = tester.widget<RawImage>(find.byType(RawImage));
      expect(
        Size(raw.image!.width.toDouble(), raw.image!.height.toDouble()),
        decoded,
      );
      expect(tester.getSize(find.byType(ReaderImage)), before);
      expect(
        observeEpubRasterImages(tester.element(find.byType(ReaderImage))),
        {'rasterImages': 1, 'decodedRasterImages': 1, 'pendingRasterImages': 0},
      );
      expect(
        intrinsic(tester.renderObject<RenderBox>(find.byType(ReaderImage))),
        beforeIntrinsic,
      );

      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      tester.binding.imageCache.clear();
      tester.binding.imageCache.clearLiveImages();
    });
  }

  testWidgets('JPEG orientation keeps the original reader geometry', (
    tester,
  ) async {
    final source = img.Image(width: 480, height: 240);
    source.exif.imageIfd.orientation = 6;
    final bytes = img.encodeJpg(source);
    Widget app(Widget child) => MaterialApp(
      home: Scaffold(
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 200, maxHeight: 100),
            child: child,
          ),
        ),
      ),
    );
    await tester.pumpWidget(app(Image.memory(bytes, fit: BoxFit.contain)));
    await _decode(tester);
    final before = tester.getSize(find.byType(RawImage));
    await tester.pumpWidget(
      app(ReaderImage(bytes: bytes, maxWidth: 200, maxHeight: 100)),
    );
    await _decode(tester);
    expect(tester.getSize(find.byType(ReaderImage)), before);
    expect(before, const Size(50, 100));
    expect(tester.takeException(), isNull);
  });

  testWidgets('invalid raster retains the reader error fallback', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ReaderImage(
          bytes: Uint8List.fromList([1, 2, 3]),
          maxWidth: 200,
          maxHeight: 100,
        ),
      ),
    );
    await _decode(tester);
    expect(find.byIcon(Icons.broken_image_outlined), findsOneWidget);
    expect(observeEpubRasterImages(tester.element(find.byType(ReaderImage))), {
      'rasterImages': 1,
      'decodedRasterImages': 0,
      'pendingRasterImages': 1,
    });
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'SVG viewport remains stable before and after decoding at reader bounds',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: ReaderImage(
                bytes: Uint8List.fromList(utf8.encode(svgFixture)),
                mediaType: 'image/svg+xml',
                intrinsicWidth: 480,
                intrinsicHeight: 240,
                maxWidth: 300,
                maxHeight: 120,
              ),
            ),
          ),
        ),
      );
      final before = tester.getSize(find.byType(ReaderImage));
      expect(before, const Size(240, 120));
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(ReaderImage)), before);
      expect(find.byType(SvgPicture), findsOneWidget);
      expect(find.byIcon(Icons.broken_image_outlined), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
