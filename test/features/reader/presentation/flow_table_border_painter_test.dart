import 'dart:ui' as ui;

import 'package:fbooks/application/reader/flow_collapsed_border.dart';
import 'package:fbooks/application/reader/flow_collapsed_border_grid.dart';
import 'package:fbooks/domain/reading/flow_box_decoration.dart';
import 'package:fbooks/features/reader/presentation/flow_table_border_painter.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

FlowTableBorderSegment edge(
  FlowBoxBorderStyle style, {
  bool vertical = false,
  int color = 0xffff0000,
  double width = 6,
  FlowCollapsedBorderOrigin origin = FlowCollapsedBorderOrigin.cell,
}) => FlowTableBorderSegment(
  axis: vertical
      ? FlowTableBorderAxis.vertical
      : FlowTableBorderAxis.horizontal,
  line: 0,
  start: 0,
  end: 1,
  winner: FlowCollapsedBorderCandidate(
    side: FlowBoxBorderSide(style: style, color: FlowBoxColor(color)),
    width: width,
    origin: origin,
  ),
);

Future<Color Function(int, int)> raster(
  List<FlowTableBorderSegment> segments, {
  bool rtl = false,
  Rect? clip,
  double length = 160,
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(
    const Rect.fromLTWH(0, 0, 200, 120),
    Paint()..color = const Color(0xffffffff),
  );
  canvas.clipRect(clip ?? const Rect.fromLTWH(0, 0, 200, 120));
  FlowTableBorderPainter(
    borders: FlowCollapsedBorderGrid(rows: 1, columns: 1, segments: segments),
    columns: [20, 20 + length],
    rows: [30, 90],
    logicalWidth: 200,
    rightToLeft: rtl,
    foreground: const Color(0xff000000),
  ).paint(canvas, Offset.zero);
  final picture = recorder.endRecording();
  final image = await picture.toImage(200, 120);
  final data = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
  image.dispose();
  picture.dispose();
  return (x, y) {
    final offset = (y * 200 + x) * 4;
    return Color.fromARGB(
      data.getUint8(offset + 3),
      data.getUint8(offset),
      data.getUint8(offset + 1),
      data.getUint8(offset + 2),
    );
  };
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const red = Color(0xffff0000);
  const white = Color(0xffffffff);
  for (final (style, mapped) in [
    (FlowBoxBorderStyle.inset, FlowBoxBorderStyle.ridge),
    (FlowBoxBorderStyle.outset, FlowBoxBorderStyle.groove),
  ]) {
    test('collapsed $style paints as $mapped on both axes', () async {
      for (final vertical in [false, true]) {
        final original = await raster([
          edge(style, vertical: vertical, color: 0xff808080),
        ]);
        final target = await raster([
          edge(mapped, vertical: vertical, color: 0xff808080),
        ]);
        for (var x = 17; x < 183; x++) {
          for (var y = 27; y < 93; y++) {
            expect(original(x, y), target(x, y));
          }
        }
        expect(
          original(vertical ? 17 : 80, vertical ? 50 : 27),
          isNot(original(vertical ? 21 : 80, vertical ? 50 : 31)),
        );
      }
    });
  }

  test(
    'collapsed bevel mapping preserves original conflict paint order and alpha',
    () async {
      final pixel = await raster([
        edge(FlowBoxBorderStyle.ridge, color: 0xff0000ff),
        edge(FlowBoxBorderStyle.inset),
      ]);
      expect(pixel(80, 27), const Color(0xff5959ff));
      for (final style in [
        FlowBoxBorderStyle.groove,
        FlowBoxBorderStyle.ridge,
        FlowBoxBorderStyle.inset,
        FlowBoxBorderStyle.outset,
      ]) {
        final transparent = await raster([
          edge(
            FlowBoxBorderStyle.dotted,
            vertical: true,
            color: 0xff0000ff,
            origin: FlowCollapsedBorderOrigin.table,
          ),
          edge(style, color: 0, width: 8),
        ]);
        expect(transparent(20, 30), white);
      }
    },
  );
  test(
    'double keeps two bands and clears the stronger-edge gap at a join',
    () async {
      final pixel = await raster([
        edge(FlowBoxBorderStyle.solid, vertical: true, color: 0xff0000ff),
        edge(FlowBoxBorderStyle.double),
      ]);
      expect(pixel(80, 27), red);
      expect(pixel(80, 28), red);
      expect(pixel(80, 29), white);
      expect(pixel(80, 30), white);
      expect(pixel(80, 31), red);
      expect(pixel(80, 32), red);
      expect(pixel(20, 30), white);
    },
  );

  test('dashes have visible gaps and dots have circular corners', () async {
    final dash = await raster([edge(FlowBoxBorderStyle.dashed)]);
    expect(dash(25, 30), red);
    expect(dash(42, 30), white);
    final dot = await raster([edge(FlowBoxBorderStyle.dotted)]);
    expect(dot(23, 30), red);
    expect(dot(29, 30), white);
    expect(dot(20, 27), isNot(red));
  });

  for (final style in [
    FlowBoxBorderStyle.dashed,
    FlowBoxBorderStyle.dotted,
    FlowBoxBorderStyle.double,
  ]) {
    test(
      '$style is stable under viewport clipping and RTL mirroring',
      () async {
        final segments = [edge(style)];
        final full = await raster(segments);
        final clipped = await raster(
          segments,
          clip: const Rect.fromLTRB(55, 0, 125, 120),
        );
        final rtl = await raster(segments, rtl: true);
        for (var x = 56; x < 124; x++) {
          for (var y = 27; y < 33; y++) {
            if (style == FlowBoxBorderStyle.dotted) {
              // 被裁断圆弧的抗锯齿覆盖率受 Skia 裁剪影响；比较完整圆点以验证相位。
              if (x >= 61 && x < 119) {
                expect(clipped(x, y), full(x, y), reason: '$x/$y');
              }
              expect(
                rtl(199 - x, y).g,
                closeTo(full(x, y).g, .06),
                reason: 'rtl $x/$y',
              );
            } else {
              expect(clipped(x, y), full(x, y), reason: '$x/$y');
              expect(rtl(199 - x, y), full(x, y), reason: 'rtl $x/$y');
            }
          }
        }
      },
    );
    test(
      '$style paints vertical edges without changing its thickness',
      () async {
        final pixel = await raster([edge(style, vertical: true)]);
        expect(pixel(15, 50), white);
        expect(pixel(24, 50), white);
        if (style == FlowBoxBorderStyle.double) {
          expect(pixel(17, 50), red);
          expect(pixel(20, 50), white);
          expect(pixel(22, 50), red);
        } else {
          expect(pixel(20, 33), red);
          expect(
            pixel(20, style == FlowBoxBorderStyle.dotted ? 39 : 50),
            white,
          );
        }
      },
    );
  }

  test(
    'transparent winning patterns suppress weaker joins without alpha stacking',
    () async {
      for (final style in [
        FlowBoxBorderStyle.dashed,
        FlowBoxBorderStyle.dotted,
        FlowBoxBorderStyle.double,
      ]) {
        final pixel = await raster([
          edge(
            FlowBoxBorderStyle.dotted,
            vertical: true,
            color: 0xff0000ff,
            origin: FlowCollapsedBorderOrigin.table,
          ),
          edge(style, color: 0),
        ]);
        expect(pixel(20, 30), white);
      }
      final translucent = await raster([
        edge(FlowBoxBorderStyle.double, color: 0x80ff0000),
      ]);
      expect(translucent(80, 27), const Color(0xffff7f7f));
      expect(translucent(80, 30), white);
    },
  );

  test(
    'very long and subpixel patterned edges stay bounded and visible',
    () async {
      final tiny = await raster([edge(FlowBoxBorderStyle.dashed, width: .25)]);
      final solid = await raster([edge(FlowBoxBorderStyle.solid, width: .25)]);
      expect(tiny(80, 29), solid(80, 29));
      expect(tiny(80, 30), solid(80, 30));
      final long = await raster([
        edge(FlowBoxBorderStyle.dashed),
      ], length: 1e12);
      expect(long(25, 30), red);
      final dense = await raster(
        List.generate(9000, (_) => edge(FlowBoxBorderStyle.dotted)),
      );
      expect(dense(23, 30), red);
      expect(dense(29, 30), red);
    },
  );
}
