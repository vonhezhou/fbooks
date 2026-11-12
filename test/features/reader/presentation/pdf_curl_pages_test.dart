import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fbooks/domain/reading/pdf_reading_preferences.dart';
import 'package:fbooks/features/reader/presentation/pdf_curl_pages.dart';
import 'package:fbooks/features/reader/presentation/page_curl/page_curl_viewport.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdfrx/pdfrx.dart';

void main() {
  for (final doublePage in [false, true]) {
    testWidgets(
      'renders PDF turn faces and releases pixels doublePage=$doublePage',
      (tester) async {
        final source = [
          for (var i = 0; i < 4; i++) _Page(i.isEven ? 0xFFFF0000 : 0xFF0000FF),
        ];
        final document = _Document(source);
        final pages = await tester.runAsync(
          () => preparePdfCurlPages(
            document: document,
            currentPage: 1,
            targetPage: doublePage ? 3 : 2,
            size: const Size(300, 400),
            pixelRatio: 2,
            preferences: PdfReadingPreferences(doublePage: doublePage),
            background: const Color(0xFF888888),
          ),
        );
        expect(pages!.spread, doublePage);
        expect(pages.images.length, doublePage ? 4 : 2);
        expect(
          source.where((page) => page.rendered != null).length,
          doublePage ? 4 : 2,
        );
        expect(
          source
              .where((page) => page.rendered != null)
              .every((page) => page.rendered!.disposed),
          isTrue,
        );
        final image = pages.images.first;
        final pixels = await tester.runAsync(
          () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
        );
        final middle = (image.height ~/ 2 * image.width + image.width ~/ 2) * 4;
        expect(pixels!.buffer.asUint8List().sublist(middle, middle + 4), [
          255,
          0,
          0,
          255,
        ]);
        pages.dispose();
        expect(pages.images.every((image) => image.debugDisposed), isTrue);
      },
    );
  }

  testWidgets('width-fit long PDF pages render only bounded visible pixels', (
    tester,
  ) async {
    final source = [
      _Page(0xFFFF0000, height: 200000),
      _Page(0xFF0000FF, height: 200000),
    ];
    final pages = await tester.runAsync(
      () => preparePdfCurlPages(
        document: _Document(source),
        currentPage: 1,
        targetPage: 2,
        size: const Size(390, 844),
        pixelRatio: 3,
        preferences: const PdfReadingPreferences(fit: PdfPageFit.width),
        background: const Color(0xFF888888),
      ),
    );
    for (final page in source) {
      expect(page.rendered!.width, lessThanOrEqualTo(1170));
      expect(page.rendered!.height, lessThanOrEqualTo(2532));
      expect(page.rendered!.disposed, isTrue);
    }
    pages!.dispose();
  });

  testWidgets('render failure releases source images and allows retry', (
    tester,
  ) async {
    final source = [_Page(0xFFFF0000), _Page(0xFF0000FF)..fail = true];
    Future<CurlTurnPages> prepare() => preparePdfCurlPages(
      document: _Document(source),
      currentPage: 1,
      targetPage: 2,
      size: const Size(300, 400),
      pixelRatio: 1,
      preferences: const PdfReadingPreferences(),
      background: const Color(0xFF888888),
    );
    await tester.runAsync(() async {
      await expectLater(prepare(), throwsStateError);
      expect(source.first.rendered!.disposed, isTrue);
      source.last.fail = false;
      final pages = await prepare();
      pages.dispose();
    });
  });
}

class _Document implements PdfDocument {
  _Document(this.pages);
  @override
  final List<PdfPage> pages;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Page implements PdfPage {
  _Page(this.color, {this.height = 800});
  final int color;
  bool fail = false;
  _Image? rendered;
  @override
  final double height;
  @override
  double get width => 600;
  @override
  Future<PdfImage?> render({
    int x = 0,
    int y = 0,
    int? width,
    int? height,
    double? fullWidth,
    double? fullHeight,
    int? backgroundColor,
    PdfPageRotation? rotationOverride,
    PdfAnnotationRenderingMode annotationRenderingMode =
        PdfAnnotationRenderingMode.annotationAndForms,
    int flags = PdfPageRenderFlags.none,
    PdfPageRenderCancellationToken? cancellationToken,
  }) async {
    if (fail) throw StateError('Rendering failed');
    return rendered = _Image(width!, height!, color);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Image implements PdfImage {
  _Image(this.width, this.height, int color)
    : pixels = Uint8List(width * height * 4) {
    final data = ByteData.sublistView(pixels);
    for (var offset = 0; offset < pixels.length; offset += 4) {
      data.setUint32(offset, color, Endian.little);
    }
  }
  bool disposed = false;
  @override
  final int width;
  @override
  final int height;
  @override
  final Uint8List pixels;
  @override
  void dispose() => disposed = true;
}
