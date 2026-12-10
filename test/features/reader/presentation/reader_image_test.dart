import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fbooks/features/reader/presentation/reader_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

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
