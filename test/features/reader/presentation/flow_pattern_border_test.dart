import 'dart:ui' as ui;

import 'package:fbooks/domain/reading/flow_box_decoration.dart';
import 'package:fbooks/features/reader/presentation/flow_pattern_border.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

Border border(
  FlowBoxBorderStyle style, {
  Color color = const Color(0xffff0000),
}) => flowPatternBorder(
  Border.all(width: 6, color: color),
  FlowBoxDecoration(
    top: FlowBoxBorderSide(style: style),
    right: FlowBoxBorderSide(style: style),
    bottom: FlowBoxBorderSide(style: style),
    left: FlowBoxBorderSide(style: style),
  ),
);

Future<Color Function(int, int)> raster(
  Border border, {
  BorderRadius? radius,
  BoxShape shape = BoxShape.rectangle,
  Rect rect = const Rect.fromLTRB(10, 10, 110, 70),
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(
    const Rect.fromLTWH(0, 0, 120, 80),
    Paint()..color = const Color(0xff00ff00),
  );
  border.paint(canvas, rect, borderRadius: radius, shape: shape);
  final picture = recorder.endRecording();
  final image = await picture.toImage(120, 80);
  final data = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
  image.dispose();
  picture.dispose();
  return (x, y) {
    final offset = (y * 120 + x) * 4;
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
  const green = Color(0xff00ff00);
  for (final style in [
    FlowBoxBorderStyle.groove,
    FlowBoxBorderStyle.ridge,
    FlowBoxBorderStyle.inset,
    FlowBoxBorderStyle.outset,
  ]) {
    test('$style shades all sides without changing their widths', () async {
      const dark = Color(0xff535353);
      const light = Color(0xffacacac);
      final pixel = await raster(border(style, color: const Color(0xff808080)));
      switch (style) {
        case FlowBoxBorderStyle.inset:
        case FlowBoxBorderStyle.outset:
          final first = style == FlowBoxBorderStyle.inset ? dark : light;
          final opposite = style == FlowBoxBorderStyle.inset ? light : dark;
          expect(pixel(60, 10), first);
          expect(pixel(60, 15), first);
          expect(pixel(10, 40), first);
          expect(pixel(109, 40), opposite);
          expect(pixel(60, 69), opposite);
        default:
          final first = style == FlowBoxBorderStyle.groove ? dark : light;
          final second = style == FlowBoxBorderStyle.groove ? light : dark;
          expect(pixel(60, 10), first);
          expect(pixel(60, 14), second);
          expect(pixel(60, 64), first);
          expect(pixel(60, 68), second);
          expect(pixel(10, 40), first);
          expect(pixel(14, 40), second);
          expect(pixel(104, 40), first);
          expect(pixel(108, 40), second);
      }
      expect(pixel(60, 40), green);
      expect(border(style).dimensions, const EdgeInsets.all(6));
    });
  }

  test('bevel shading retains alpha and composites corners once', () async {
    for (final style in [
      FlowBoxBorderStyle.groove,
      FlowBoxBorderStyle.ridge,
      FlowBoxBorderStyle.inset,
      FlowBoxBorderStyle.outset,
    ]) {
      final transparent = await raster(
        border(style, color: const Color(0x00808080)),
      );
      expect(transparent(60, 10), green);
      expect(transparent(10, 10), green);
      final translucent = await raster(
        border(style, color: const Color(0x80808080)),
      );
      expect(translucent(10, 10), translucent(60, 10));
    }
  });

  test('black and white bevel colors retain distinct shade faces', () async {
    for (final color in [const Color(0xff000000), const Color(0xffffffff)]) {
      final groove = await raster(
        border(FlowBoxBorderStyle.groove, color: color),
      );
      expect(groove(60, 10), isNot(groove(60, 14)));
      final inset = await raster(
        border(FlowBoxBorderStyle.inset, color: color),
      );
      expect(inset(60, 10), isNot(inset(60, 69)));
    }
    expect(
      border(FlowBoxBorderStyle.groove),
      isNot(border(FlowBoxBorderStyle.ridge)),
    );
    expect(
      border(FlowBoxBorderStyle.inset),
      isNot(border(FlowBoxBorderStyle.outset)),
    );
  });
  test('native dimensions and scale survive pattern identity changes', () {
    final dash = border(FlowBoxBorderStyle.dashed);
    final dot = border(FlowBoxBorderStyle.dotted);
    expect(dash.dimensions, const EdgeInsets.all(6));
    expect(dash.scale(2).dimensions, const EdgeInsets.all(12));
    expect(dash, border(FlowBoxBorderStyle.dashed));
    expect(dash.hashCode, border(FlowBoxBorderStyle.dashed).hashCode);
    expect(dash, isNot(dot));
    expect(dash.isUniform, isTrue);
    expect(
      flowPatternBorder(
        Border.all(width: 6, color: red),
        const FlowBoxDecoration(
          top: FlowBoxBorderSide(style: FlowBoxBorderStyle.dashed),
        ),
      ).isUniform,
      isFalse,
    );
    expect(dash, isNot(Border.all(width: 6, color: red)));
    expect(Border.all(width: 6, color: red), isNot(dash));
    final native = Border.all(width: 6);
    expect(identical(flowPatternBorder(native, null), native), isTrue);
  });

  test(
    'double gaps reveal the existing background without erasing it',
    () async {
      final pixel = await raster(border(FlowBoxBorderStyle.double));
      expect(pixel(60, 10), red);
      expect(pixel(60, 12), green);
      expect(pixel(60, 14), red);
      expect(pixel(10, 40), red);
      expect(pixel(12, 40), green);
      expect(pixel(14, 40), red);
      expect(pixel(60, 40), green);
    },
  );

  test('dashes and dots paint actual gaps on all four sides', () async {
    final dash = await raster(border(FlowBoxBorderStyle.dashed));
    expect(dash(20, 13), red);
    expect(dash(35, 13), green);
    expect(dash(20, 67), red);
    expect(dash(13, 20), red);
    expect(dash(107, 20), red);
    final dot = await raster(border(FlowBoxBorderStyle.dotted));
    expect(dot(13, 40), isNot(green));
    expect(dot(26, 13), red);
    expect(dot(33, 13), green);
  });

  test(
    'clipped side polygons composite translucent corners only once',
    () async {
      final pixel = await raster(
        border(FlowBoxBorderStyle.double, color: const Color(0x80ff0000)),
      );
      expect(pixel(60, 10), const Color(0xff807f00));
      expect(pixel(10, 10), pixel(60, 10));
      expect(pixel(12, 12), green);
    },
  );

  for (final shape in [BoxShape.rectangle, BoxShape.circle]) {
    test('$shape non-rectangular patterns retain native fallback', () async {
      final radius = shape == BoxShape.rectangle
          ? BorderRadius.circular(12)
          : null;
      final pattern = await raster(
        border(FlowBoxBorderStyle.dashed),
        radius: radius,
        shape: shape,
      );
      final native = await raster(
        Border.all(width: 6, color: red),
        radius: radius,
        shape: shape,
      );
      for (var x = 5; x < 115; x++) {
        for (var y = 5; y < 75; y++) {
          expect(pattern(x, y), native(x, y));
        }
      }
    });
  }

  test(
    'unequal sides retain their widths, colors and independent patterns',
    () async {
      final mixed = flowPatternBorder(
        const Border(
          top: BorderSide(width: 6, color: red),
          right: BorderSide(width: 3, color: Color(0xff0000ff)),
          bottom: BorderSide(width: 4, color: Color(0xff800080)),
        ),
        const FlowBoxDecoration(
          top: FlowBoxBorderSide(style: FlowBoxBorderStyle.double),
          right: FlowBoxBorderSide(style: FlowBoxBorderStyle.dashed),
          bottom: FlowBoxBorderSide(style: FlowBoxBorderStyle.dotted),
        ),
      );
      expect(mixed.dimensions, const EdgeInsets.fromLTRB(0, 6, 3, 4));
      final pixel = await raster(mixed);
      expect(pixel(60, 11), red);
      expect(pixel(60, 13), green);
      expect(pixel(108, 14), const Color(0xff0000ff));
      expect(pixel(60, 68), const Color(0xff800080));
      expect(pixel(11, 40), green);
    },
  );

  test('too-small rectangles retain native fallback', () async {
    const rect = Rect.fromLTWH(10, 10, 8, 8);
    final pattern = await raster(border(FlowBoxBorderStyle.double), rect: rect);
    final native = await raster(Border.all(width: 6, color: red), rect: rect);
    expect(pattern(12, 12), native(12, 12));
  });
}
