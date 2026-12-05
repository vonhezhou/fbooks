import 'dart:async';

import 'package:fbooks/features/reader/presentation/pdf_selection_edge_scroll.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdfrx/pdfrx.dart';

PdfPageText text(int number) => PdfPageText(
  pageNumber: number,
  fullText: 'AB',
  charRects: const [PdfRect(0, 100, 100, 0), PdfRect(100, 100, 110, 0)],
  fragments: const [],
);

// 仅替换原生PDF取字与视口边界，选择规则使用真实实现。
class NativePage extends Fake implements PdfPage {
  NativePage(this.pageText);
  final PdfPageText pageText;
  Completer<PdfPageText>? pending;
  var loads = 0;
  @override
  double get width => 100;
  @override
  double get height => 100;
  @override
  PdfPageRotation get rotation => PdfPageRotation.none;
  Future<PdfPageText> readText() async {
    loads++;
    return pending == null ? pageText : await pending!.future;
  }
}

class NativeDocument extends Fake implements PdfDocument {
  NativeDocument(this.pages);
  @override
  final List<PdfPage> pages;
}

class NativeSelection extends Fake implements PdfTextSelectionDelegate {
  NativeSelection(this.range);
  PdfTextSelectionRange range;
  var writes = 0;
  @override
  PdfTextSelectionRange get textSelectionPointRange => range;
  @override
  Future<void> setTextSelectionPointRange(PdfTextSelectionRange value) async {
    range = value;
    writes++;
  }
}

class NativeViewer extends PdfViewerController {
  NativeViewer(this.document, this.textSelectionDelegate);
  @override
  final NativeDocument document;
  @override
  final NativeSelection textSelectionDelegate;
  @override
  bool get isReady => true;
  @override
  Size get viewSize => const Size(100, 100);
  @override
  double get currentZoom => 1;
  @override
  PdfPageLayout get layout => PdfPageLayout(
    pageLayouts: const [
      Rect.fromLTWH(0, 0, 100, 100),
      Rect.fromLTWH(0, 110, 100, 100),
    ],
    documentSize: const Size(100, 210),
  );
  var matrix = Matrix4.identity();
  @override
  Matrix4 get value => matrix;
  @override
  set value(Matrix4 next) {
    next.storage[13] = next.storage[13].clamp(-110, 0);
    matrix = next;
  }

  @override
  Offset globalToLocal(Offset global) => global;
  @override
  Offset globalToDocument(Offset global) =>
      global.translate(0, -matrix.storage[13]);
  @override
  Offset documentToGlobal(Offset position) =>
      position.translate(0, matrix.storage[13]);
}

void main() {
  test('edge velocity stops in the middle and caps outside the viewport', () {
    expect(pdfSelectionEdgeVelocity(50, 100), 0);
    expect(pdfSelectionEdgeVelocity(-20, 100), -320);
    expect(pdfSelectionEdgeVelocity(120, 100), 320);
    expect(pdfSelectionEdgeVelocity(176, 200), 160);
    expect(pdfSelectionEdgeVelocity(12, 24), 0);
  });

  test(
    'selection hit preserves UTF-16 character indices and rejects whitespace',
    () {
      final page = PdfPageText(
        pageNumber: 2,
        fullText: '😀X',
        charRects: const [
          PdfRect(0, 10, 10, 0),
          PdfRect(0, 10, 10, 0),
          PdfRect(20, 10, 30, 0),
        ],
        fragments: const [],
      );
      expect(pdfSelectionPointAt(page, const PdfPoint(25, 5))?.index, 2);
      expect(pdfSelectionPointAt(page, const PdfPoint(80, 5)), isNull);
    },
  );

  for (final startHandle in [false, true]) {
    testWidgets(
      'edge hold expands across pages with the opposite end fixed start=$startHandle',
      (tester) async {
        final first = text(1), second = text(2);
        final selection = NativeSelection(
          PdfTextSelectionRange.fromPoints(
            PdfTextSelectionPoint(startHandle ? second : first, 0),
            PdfTextSelectionPoint(startHandle ? second : first, 1),
          ),
        );
        final viewer = NativeViewer(
          NativeDocument([NativePage(first), NativePage(second)]),
          selection,
        );
        if (startHandle) {
          viewer.value = Matrix4.identity()..translateByDouble(0, -110, 0, 1);
        }
        final origin = tester.binding.clock.now();
        final scroll = PdfSelectionEdgeScroll(
          viewer,
          elapsed: () => tester.binding.clock.now().difference(origin),
          loadText: (page) => (page as NativePage).readText(),
        );
        scroll.pointer(
          PointerDownEvent(position: Offset(20, startHandle ? 10 : 80)),
        );
        scroll.start(
          PdfTextSelectionAnchor(
            startHandle
                ? const Rect.fromLTWH(20, 120, 10, 10)
                : const Rect.fromLTWH(10, 70, 10, 10),
            PdfTextDirection.ltr,
            startHandle
                ? PdfTextSelectionAnchorType.a
                : PdfTextSelectionAnchorType.b,
            startHandle ? second : first,
            startHandle ? 0 : 1,
          ),
          horizontal: false,
        );
        scroll.pointer(
          PointerMoveEvent(position: Offset(20, startHandle ? 2 : 98)),
        );
        scroll.update();
        for (var i = 0; i < 8; i++) {
          await tester.pump(const Duration(milliseconds: 16));
        }
        expect(selection.range.start.text.pageNumber, 1);
        expect(selection.range.end.text.pageNumber, 2);
        expect(
          startHandle ? selection.range.end.index : selection.range.start.index,
          startHandle ? 1 : 0,
        );
        final saved = selection.range;
        scroll.end();
        final matrix = Matrix4.copy(viewer.value);
        await tester.pump(const Duration(seconds: 1));
        expect(selection.range, saved);
        expect(viewer.value, matrix);
      },
    );
  }

  for (final interruption in [
    'cancel',
    'second pointer',
    'native text error',
  ]) {
    testWidgets(
      '$interruption during next-page loading preserves the last range and stops scrolling',
      (tester) async {
        final first = text(1), second = text(2);
        final next = NativePage(second)..pending = Completer<PdfPageText>();
        final selection = NativeSelection(
          PdfTextSelectionRange.fromPoints(
            PdfTextSelectionPoint(first, 0),
            PdfTextSelectionPoint(first, 1),
          ),
        );
        final viewer = NativeViewer(
          NativeDocument([NativePage(first), next]),
          selection,
        );
        final origin = tester.binding.clock.now();
        final scroll = PdfSelectionEdgeScroll(
          viewer,
          elapsed: () => tester.binding.clock.now().difference(origin),
          loadText: (page) => (page as NativePage).readText(),
        );
        scroll.pointer(const PointerDownEvent(position: Offset(20, 80)));
        scroll.start(
          PdfTextSelectionAnchor(
            const Rect.fromLTWH(10, 70, 10, 10),
            PdfTextDirection.ltr,
            PdfTextSelectionAnchorType.b,
            first,
            1,
          ),
          horizontal: false,
        );
        scroll.pointer(const PointerMoveEvent(position: Offset(20, 98)));
        scroll.update();
        for (var i = 0; i < 8; i++) {
          await tester.pump(const Duration(milliseconds: 16));
        }
        expect(next.loads, 1);
        final saved = selection.range;
        switch (interruption) {
          case 'cancel':
            scroll.pointer(const PointerCancelEvent(position: Offset(20, 98)));
            next.pending!.complete(second);
          case 'second pointer':
            scroll.pointer(
              const PointerDownEvent(pointer: 2, position: Offset(40, 50)),
            );
            next.pending!.complete(second);
          case 'native text error':
            next.pending!.completeError(
              StateError('native PDF text unavailable'),
            );
        }
        await tester.pump();
        final writes = selection.writes;
        final matrix = Matrix4.copy(viewer.value);
        await tester.pump(const Duration(seconds: 1));
        expect(selection.writes, writes);
        expect(viewer.value, matrix);
        expect(selection.range, saved);
        expect(selection.range.end.text.pageNumber, 1);
      },
    );
  }
}
