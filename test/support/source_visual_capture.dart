import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> loadSourcePreviewFonts() async {
  final fontPath = Platform.environment['FBOOKS_VISUAL_FONT'];
  if (fontPath == null) return;
  final font = ByteData.sublistView(await File(fontPath).readAsBytes());
  final loader = FontLoader('SourcePreview')..addFont(Future.value(font));
  for (final face in ['BOLD', 'ITALIC', 'BOLD_ITALIC']) {
    final path = Platform.environment['FBOOKS_VISUAL_${face}_FONT'];
    if (path != null) {
      loader.addFont(
        Future.value(ByteData.sublistView(await File(path).readAsBytes())),
      );
    }
  }
  await loader.load();
  for (final entry in const {
    'ALTERNATE': 'SourceAlternate',
    'MONOSPACE': 'monospace',
    'SUBSET': 'SourceSubset',
  }.entries) {
    final path = Platform.environment['FBOOKS_VISUAL_${entry.key}_FONT'];
    if (path != null) {
      await (FontLoader(entry.value)..addFont(
            Future.value(ByteData.sublistView(await File(path).readAsBytes())),
          ))
          .load();
    }
  }
  final icons = Platform.environment['FBOOKS_VISUAL_ICONS'];
  if (icons != null) {
    await (FontLoader('MaterialIcons')..addFont(
          Future.value(ByteData.sublistView(await File(icons).readAsBytes())),
        ))
        .load();
  }
}

ThemeData sourcePreviewTheme(ThemeData theme) =>
    Platform.environment['FBOOKS_VISUAL_FONT'] == null
    ? theme
    : theme.copyWith(
        textTheme: theme.textTheme.apply(fontFamily: 'SourcePreview'),
        primaryTextTheme: theme.primaryTextTheme.apply(
          fontFamily: 'SourcePreview',
        ),
      );

Future<void> captureSourcePreview(
  WidgetTester tester,
  Key key,
  String path,
) async {
  if (Platform.environment['FBOOKS_VISUAL_FONT'] == null) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(key));
  await tester.runAsync(() async {
    final image = await boundary.toImage();
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    await File(path).writeAsBytes(png!.buffer.asUint8List());
    image.dispose();
  });
}

Future<Color> readSourcePreviewPixel(
  WidgetTester tester,
  Key key,
  Offset global,
) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(key));
  final point = boundary.globalToLocal(global);
  return (await tester.runAsync(() async {
    final image = await boundary.toImage();
    final data = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
    final x = point.dx.floor();
    final y = point.dy.floor();
    expect(x, inInclusiveRange(0, image.width - 1));
    expect(y, inInclusiveRange(0, image.height - 1));
    final index = (y * image.width + x) * 4;
    final color = Color.fromARGB(
      data.getUint8(index + 3),
      data.getUint8(index),
      data.getUint8(index + 1),
      data.getUint8(index + 2),
    );
    image.dispose();
    return color;
  }))!;
}
