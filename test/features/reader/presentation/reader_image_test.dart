import 'dart:convert';
import 'dart:typed_data';

import 'package:fbooks/features/reader/presentation/reader_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/svg_fixture.dart';

void main() {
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
