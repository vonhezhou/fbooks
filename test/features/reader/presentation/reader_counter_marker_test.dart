import 'dart:convert';
import 'dart:typed_data';

import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/features/reader/presentation/reader_counter_marker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

const _png =
    'iVBORw0KGgoAAAANSUhEUgAAAAIAAAADCAYAAAC56t6BAAAAEUlEQVR4nGNwTOn5D8IMGAwAqiUNIaGw7yQAAAAASUVORK5CYII=';
const _style = TextStyle(fontSize: 20, height: 1.5);

class _BaselineProbe extends SingleChildRenderObjectWidget {
  const _BaselineProbe({required super.child});
  @override
  RenderObject createRenderObject(BuildContext context) => _ProbeBox();
}

class _ProbeBox extends RenderProxyBox {
  double? baseline;
  @override
  void performLayout() {
    super.performLayout();
    baseline = child!.getDistanceToBaseline(
      TextBaseline.alphabetic,
      onlyReal: true,
    );
  }
}

Future<void> _pump(
  WidgetTester tester,
  List<FlowListMarkerPart> parts, {
  TextDirection direction = TextDirection.ltr,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Align(
        alignment: Alignment.topLeft,
        child: _BaselineProbe(
          child: ReaderCounterMarker(
            key: const Key('marker'),
            parts: parts,
            size: 20,
            style: _style,
            direction: direction,
            fallback: '12.',
          ),
        ),
      ),
    ),
  );
  final context = tester.element(find.byType(ReaderCounterMarker));
  await tester.runAsync(() async {
    await Future.wait([
      for (final bytes
          in parts
              .whereType<FlowListMarkerRaster>()
              .map((part) => part.bytes)
              .toSet())
        precacheImage(MemoryImage(bytes), context, onError: (_, _) {}),
    ]);
  });
  await tester.pumpAndSettle();
}

void main() {
  for (final direction in TextDirection.values) {
    testWidgets(
      'mixed marker keeps measured geometry and baseline $direction',
      (tester) async {
        final bytes = base64Decode(_png);
        final parts = <FlowListMarkerPart>[
          const FlowListMarkerText('[B'),
          FlowListMarkerRaster(bytes),
          const FlowListMarkerText(']'),
        ];
        final measured = measureReaderCounterMarker(
          parts,
          style: _style,
          size: 20,
          direction: direction,
        );
        await _pump(tester, parts, direction: direction);
        expect(find.byType(Image), findsOneWidget);
        expect(find.text('12.'), findsNothing);
        final box = tester.renderObject<RenderBox>(
          find.byType(ReaderCounterMarker),
        );
        expect(box.size.width, closeTo(measured.width, .01));
        expect(box.size.height, closeTo(measured.height, .01));
        final baseline = tester
            .renderObject<_ProbeBox>(find.byType(_BaselineProbe))
            .baseline;
        expect(baseline, isNotNull);
        expect(
          box.getDryBaseline(
            BoxConstraints.loose(const Size(500, 500)),
            TextBaseline.alphabetic,
          ),
          closeTo(baseline!, .01),
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'one corrupt picture hides all picture parts and recovery keeps geometry',
    (tester) async {
      final good = base64Decode(_png);
      final bad = Uint8List.fromList([1, 2, 3]);
      List<FlowListMarkerPart> parts(Uint8List second) => [
        const FlowListMarkerText('['),
        FlowListMarkerRaster(good),
        const FlowListMarkerText('B'),
        FlowListMarkerRaster(second),
        const FlowListMarkerText(']'),
      ];
      await _pump(tester, parts(bad));
      final failed = tester.renderObject<RenderBox>(
        find.byType(ReaderCounterMarker),
      );
      final size = failed.size;
      final baseline = tester
          .renderObject<_ProbeBox>(find.byType(_BaselineProbe))
          .baseline;
      expect(find.byType(Image), findsNothing);
      expect(find.text('12.'), findsOneWidget);
      await _pump(tester, parts(good));
      final restored = tester.renderObject<RenderBox>(
        find.byType(ReaderCounterMarker),
      );
      expect(find.byType(Image), findsNWidgets(2));
      expect(find.text('12.'), findsNothing);
      expect(restored.size, size);
      expect(
        tester.renderObject<_ProbeBox>(find.byType(_BaselineProbe)).baseline,
        baseline,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('pending old decoding cannot overwrite replacement parts', (
    tester,
  ) async {
    final bad = [
      FlowListMarkerRaster(Uint8List.fromList([3, 2, 1])),
    ];
    await tester.pumpWidget(
      MaterialApp(
        home: Align(
          alignment: Alignment.topLeft,
          child: _BaselineProbe(
            child: ReaderCounterMarker(
              key: const Key('marker'),
              parts: bad,
              size: 20,
              style: _style,
              direction: TextDirection.ltr,
              fallback: 'old',
            ),
          ),
        ),
      ),
    );
    final state = tester.state(find.byType(ReaderCounterMarker));
    await _pump(tester, [FlowListMarkerRaster(base64Decode(_png))]);
    expect(
      identical(state, tester.state(find.byType(ReaderCounterMarker))),
      isTrue,
    );
    expect(find.byType(Image), findsOneWidget);
    expect(find.text('old'), findsNothing);
    expect(find.text('12.'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
