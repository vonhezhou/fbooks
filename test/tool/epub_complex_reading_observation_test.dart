import 'dart:ui' as ui;

import 'package:fbooks/features/reader/presentation/flow_table_layout.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../tool/epub_complex_reading_observation.dart';

void main() {
  testWidgets(
    'padded four-row table is observed through visible cell content',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              key: const Key('table-viewport'),
              width: 300,
              height: 240,
              child: Align(
                alignment: Alignment.topLeft,
                child: FlowTableLayout(
                  columns: 3,
                  textDirection: TextDirection.ltr,
                  children: [
                    for (var i = 0; i < 12; i++)
                      Padding(
                        padding: const EdgeInsets.all(8),
                        child: const Text(
                          'Cell',
                          style: TextStyle(fontSize: 14, height: 1),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final observed = observeEpubComplexContent(
        tester.element(find.byKey(const Key('table-viewport'))),
      );
      expect(observed['tables'], 1);
    },
  );

  testWidgets(
    'complex proof excludes offscreen, hidden, covered and undecoded content',
    (tester) async {
      final image = await tester.runAsync(() async {
        final recorder = ui.PictureRecorder();
        ui.Canvas(recorder).drawColor(Colors.blue, ui.BlendMode.src);
        final picture = recorder.endRecording();
        final result = await picture.toImage(8, 8);
        picture.dispose();
        return result;
      });
      addTearDown(image!.dispose);
      Widget table() => FlowTableLayout(
        columns: 2,
        textDirection: TextDirection.ltr,
        children: const [
          SizedBox(height: 64, child: Text('Cell one')),
          SizedBox(height: 64, child: Text('Cell two')),
        ],
      );
      for (final scene in [
        (covered: false, transparent: false, decoded: true),
        (covered: true, transparent: false, decoded: true),
        (covered: false, transparent: true, decoded: true),
        (covered: false, transparent: false, decoded: false),
      ]) {
        await tester.pumpWidget(
          MaterialApp(
            home: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                key: const Key('viewport'),
                width: 240,
                height: 200,
                child: ClipRect(
                  child: Stack(
                    children: [
                      Positioned(
                        left: 0,
                        top: 0,
                        right: 0,
                        child: Opacity(
                          opacity: scene.transparent ? 0 : 1,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              table(),
                              RawImage(
                                image: scene.decoded ? image : null,
                                width: 160,
                                height: 80,
                              ),
                              Offstage(
                                child: RawImage(
                                  image: image,
                                  width: 160,
                                  height: 80,
                                ),
                              ),
                              Opacity(opacity: 0, child: table()),
                              const SizedBox(height: 240),
                              table(),
                              RawImage(image: image, width: 160, height: 80),
                            ],
                          ),
                        ),
                      ),
                      if (scene.covered)
                        const Positioned.fill(
                          child: ColoredBox(color: Colors.black),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final observed = observeEpubComplexContent(
          tester.element(find.byKey(const Key('viewport'))),
        );
        expect(observed['tables'], scene.covered || scene.transparent ? 0 : 1);
        expect(
          observed['decodedImages'],
          scene.covered || scene.transparent || !scene.decoded ? 0 : 1,
        );
        expect(
          observed['visibleDecodedPixels'],
          scene.covered || scene.transparent || !scene.decoded ? 0 : 64,
        );
        expect(observed['decodedImageInstances'], scene.decoded ? 3 : 2);
        expect(observed['decodedPixelInstances'], (scene.decoded ? 3 : 2) * 64);
        expect(tester.takeException(), isNull);
      }
      await tester.pumpWidget(const SizedBox());
    },
  );
}
