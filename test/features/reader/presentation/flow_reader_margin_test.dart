import 'dart:io';

import 'package:flutter/services.dart';
import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/flow_reading_direction.dart';
import 'package:fbooks/domain/reading/flow_link.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/text_reading_preferences.dart';
import 'package:fbooks/features/reader/presentation/flow_reader_page.dart';
import 'package:fbooks/features/reader/presentation/flow_content_viewport.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pump(
    WidgetTester tester,
    String source, {
    double spacing = 0,
    double fontSize = 18,
    FlowReadingDirection direction = FlowReadingDirection.automatic,
    bool decorateMarkers = false,
    String? fontFamily,
    TextReadingMode mode = TextReadingMode.paged,
    ValueChanged<FlowPagination>? onPages,
    ValueChanged<FlowLinkTarget>? onLink,
  }) async {
    final parsed = parseFlowHtml(
      source,
      preserveBlockStyles: true,
      listMarkerMode: decorateMarkers
          ? FlowListMarkerMode.decoration
          : FlowListMarkerMode.text,
      resolveLink: (ref) => ref == '#end'
          ? const FlowLinkTarget(chapterIndex: 0, anchor: 'end')
          : null,
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: fontFamily == null ? null : ThemeData(fontFamily: fontFamily),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: FlowChapterRenderer(
            chapter: FlowChapter(
              index: 0,
              title: 'Margins',
              text: parsed.text,
              blocks: parsed.blocks,
            ),
            initialPosition: const TextOffsetLocator(
              chapterIndex: 0,
              offset: 0,
            ),
            preferences: TextReadingPreferences(
              fontSize: fontSize,
              direction: direction,
              paragraphSpacing: spacing,
              mode: mode,
            ),
            onPositionChanged: (_) {},
            onChapterSelected: (_) {},
            onPaginationChanged: onPages,
            onLinkSelected: onLink,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  RenderParagraph paragraph(WidgetTester tester, String text) => tester
      .renderObjectList<RenderParagraph>(find.byType(RichText))
      .singleWhere((p) => p.text.toPlainText().contains(text));
  Rect rect(WidgetTester tester, String text) {
    final p = paragraph(tester, text);
    return p.localToGlobal(Offset.zero) & p.size;
  }

  testWidgets(
    'parent and empty siblings collapse signed margins in actual chapter',
    (tester) async {
      await pump(
        tester,
        '''<p style="margin-bottom:20px">Before</p>
      <div style="margin:10px 0 8px"><p style="margin:30px 0 24px">Alpha</p></div>
      <div style="margin:100px 0 -90px"></div><p style="margin:12px 0 0">After</p>''',
      );
      expect(
        rect(tester, 'Alpha').top - rect(tester, 'Before').bottom,
        closeTo(30, .01),
      );
      expect(
        rect(tester, 'After').top - rect(tester, 'Alpha').bottom,
        closeTo(10, .01),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('border and padding stop parent-child margin collapse', (
    tester,
  ) async {
    await pump(tester, '''<p>Before</p><div style="margin-top:20px;padding-top:5px;border-top:3px solid red">
      <p style="margin-top:30px">Alpha</p></div>''');
    expect(
      rect(tester, 'Alpha').top - rect(tester, 'Before').bottom,
      closeTo(58, .01),
    );
    expect(tester.takeException(), isNull);
  });

  for (final spacing in [0.0, 7.0]) {
    testWidgets(
      'paragraph preference replaces publisher bottom margin at $spacing',
      (tester) async {
        await pump(
          tester,
          '<p style="margin-bottom:40px">Before</p><p style="margin-top:20px">After</p>',
          spacing: spacing,
        );
        expect(
          rect(tester, 'After').top - rect(tester, 'Before').bottom,
          closeTo(spacing == 0 ? 40 : 20, .01),
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('heading author margins replace native default outer spacing', (
    tester,
  ) async {
    await pump(
      tester,
      '<p>Before</p><h2 style="margin:4px 0 6px">Heading</h2><p>After</p>',
    );
    expect(
      rect(tester, 'Heading').top - rect(tester, 'Before').bottom,
      closeTo(4, .01),
    );
    expect(
      rect(tester, 'After').top - rect(tester, 'Heading').bottom,
      closeTo(6, .01),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'logical negative side margins use parent width and retain auto width',
    (tester) async {
      await pump(
        tester,
        '<div style="margin-inline:-10px auto;padding-inline:10%"><p>Wide</p></div><p>Reference</p>',
      );
      final reference = rect(tester, 'Reference');
      final wide = rect(tester, 'Wide');
      expect(
        wide.left - reference.left,
        closeTo(-10 + reference.width * .1, .01),
      );
      expect(
        wide.width,
        closeTo(reference.width + 10 - reference.width * .2, .01),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('link remains clickable outside a zero-height nested flow box', (
    tester,
  ) async {
    FlowLinkTarget? target;
    await pump(
      tester,
      '<p>Before</p><div style="padding-top:1px"><p style="margin:-10px 0 -1000px"><a href="#end">Link</a></p></div>',
      onLink: (value) => target = value,
    );
    final p = paragraph(tester, 'Link');
    final box = p
        .getBoxesForSelection(
          const TextSelection(baseOffset: 0, extentOffset: 4),
        )
        .first
        .toRect();
    await tester.tapAt(p.localToGlobal(box.center));
    await tester.pumpAndSettle();
    expect(target?.anchor, 'end');
    expect(tester.takeException(), isNull);
  });

  for (final nested in [false, true]) {
    testWidgets(
      'quote author margins preserve nested paragraph spacing: $nested',
      (tester) async {
        await pump(
          tester,
          '<p>Before</p><blockquote style="margin:0">${nested ? '<p>Quote</p>' : 'Quote'}</blockquote><p>After</p>',
          spacing: 7,
        );
        expect(
          rect(tester, 'After').top - rect(tester, 'Quote').bottom,
          closeTo(nested ? 7 : 0, .01),
        );
        expect(rect(tester, 'Quote').left, rect(tester, 'Before').left);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('quote margin ownership crosses generic styled containers', (
    tester,
  ) async {
    await pump(
      tester,
      '<p>Before</p><blockquote style="margin:0"><div style="padding:2px">Quote</div></blockquote><p>After</p>',
      spacing: 7,
    );
    expect(
      rect(tester, 'After').top - rect(tester, 'Quote').bottom,
      closeTo(2, .01),
    );
    expect(
      rect(tester, 'Quote').left - rect(tester, 'Before').left,
      closeTo(2, .01),
    );
    expect(tester.takeException(), isNull);
  });

  for (final rtl in [false, true]) {
    for (final outside in [false, true]) {
      testWidgets(
        'explicit text marker controls continuation alignment rtl=$rtl outside=$outside',
        (tester) async {
          tester.view.physicalSize = const Size(390, 820);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final word = rtl ? 'مرحبا بالعالم ' : 'A word ';
          await pump(
            tester,
            '<ol dir="${rtl ? 'rtl' : 'ltr'}" style="list-style-position:${outside ? 'outside' : 'inside'}"><li>${word * 25}</li></ol>',
            decorateMarkers: true,
          );
          final p = paragraph(tester, word.trim());
          final text = p.text.toPlainText();
          final boxes = p.getBoxesForSelection(
            TextSelection(
              baseOffset: text.indexOf(word.trim()),
              extentOffset: text.length,
            ),
          );
          expect(boxes.length, greaterThan(2));
          final first = rtl ? boxes.first.right : boxes.first.left;
          final second = rtl ? boxes[1].right : boxes[1].left;
          if (outside) {
            expect(first, closeTo(second, .01));
          } else {
            expect(rtl ? second - first : first - second, greaterThan(1));
          }
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets(
    'outside marker gutter remeasures when a font becomes available',
    (tester) async {
      const family = 'LateCounterWidthTest';
      await pump(
        tester,
        '<style>@counter-style Wide {system:cyclic;symbols:"888888";suffix:"";}</style><ol style="list-style-type:Wide;list-style-position:outside"><li>Font body</li></ol>',
        decorateMarkers: true,
        fontFamily: family,
      );
      final before = rect(tester, 'Font body').left;
      final markerBefore = paragraph(tester, '888888').size.width;
      // 自有测试字体仅提供 8，字宽 500/1000 em，区别于未加载时的测试回退字体。
      await tester.runAsync(() async {
        final bytes = await File('test/fixtures/fonts/counter-width.ttf')
            .readAsBytes();
        await (FontLoader(
          family,
        )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
      });
      await tester.binding.handleSystemMessage({'type': 'fontsChange'});
      await tester.pumpAndSettle();
      final markerAfter = paragraph(tester, '888888').size.width;
      expect(markerAfter, lessThan(markerBefore));
      expect(
        before - rect(tester, 'Font body').left,
        closeTo(markerBefore - markerAfter, .01),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('top-level UA list has one em gaps and one logical 40px indent', (
    tester,
  ) async {
    await pump(
      tester,
      '<p>Before</p><ol><li>Alpha</li></ol><p>After</p>',
      decorateMarkers: true,
      fontSize: 10,
    );
    expect(
      rect(tester, 'Alpha').top - rect(tester, 'Before').bottom,
      closeTo(10, .01),
    );
    expect(
      rect(tester, 'After').top - rect(tester, 'Alpha').bottom,
      closeTo(10, .01),
    );
    expect(
      rect(tester, 'Alpha').left - rect(tester, 'Before').left,
      closeTo(40, .01),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'nested UA lists use only their own indent and no repeated block gaps',
    (tester) async {
      await pump(
        tester,
        '<p>Reference</p><ol style="list-style-type:none"><li>Alpha<ol style="list-style-type:none"><li>Beta</li></ol></li><li>Gamma</li></ol>',
        decorateMarkers: true,
      );
      expect(
        rect(tester, 'Alpha').left - rect(tester, 'Reference').left,
        closeTo(40, .01),
      );
      expect(
        rect(tester, 'Beta').left - rect(tester, 'Reference').left,
        closeTo(80, .01),
      );
      expect(
        rect(tester, 'Gamma').left - rect(tester, 'Reference').left,
        closeTo(40, .01),
      );
      expect(
        rect(tester, 'Beta').top - rect(tester, 'Alpha').bottom,
        closeTo(0, .01),
      );
      expect(
        rect(tester, 'Gamma').top - rect(tester, 'Beta').bottom,
        closeTo(0, .01),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('paragraph spacing affects nested p but not bare list items', (
    tester,
  ) async {
    await pump(
      tester,
      '<ol style="list-style-type:none"><li>Alpha</li><li>Beta</li><li><p>Gamma</p></li><li>Delta</li></ol>',
      decorateMarkers: true,
      spacing: 7,
    );
    expect(
      rect(tester, 'Beta').top - rect(tester, 'Alpha').bottom,
      closeTo(0, .01),
    );
    expect(
      rect(tester, 'Gamma').top - rect(tester, 'Beta').bottom,
      closeTo(0, .01),
    );
    expect(
      rect(tester, 'Delta').top - rect(tester, 'Gamma').bottom,
      closeTo(7, .01),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'opposite-direction item reserves its marker on the unpadded side',
    (tester) async {
      await pump(
        tester,
        '<p>Reference</p><ol dir="ltr"><li dir="rtl">Alpha</li></ol>',
        decorateMarkers: true,
      );
      final marker = rect(tester, '1. ');
      expect(
        marker.right,
        lessThanOrEqualTo(rect(tester, 'Reference').right + .01),
      );
      expect(
        marker.left,
        greaterThanOrEqualTo(rect(tester, 'Alpha').right - .01),
      );
      expect(tester.takeException(), isNull);
    },
  );

  for (final rtl in [false, true]) {
    testWidgets('UA logical list indent follows root preference rtl=$rtl', (
      tester,
    ) async {
      await pump(
        tester,
        '<p>Reference</p><ul style="list-style-type:none"><li>Alpha</li></ul>',
        decorateMarkers: true,
        direction: rtl
            ? FlowReadingDirection.rightToLeft
            : FlowReadingDirection.leftToRight,
      );
      final reference = rect(tester, 'Reference');
      final item = rect(tester, 'Alpha');
      expect(
        rtl ? reference.right - item.right : item.left - reference.left,
        closeTo(40, .01),
      );
      expect(
        rtl ? item.left - reference.left : reference.right - item.right,
        closeTo(0, .01),
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('empty default list margins collapse to a single gap', (
    tester,
  ) async {
    await pump(
      tester,
      '<p>Before</p><ul></ul><p>After</p>',
      decorateMarkers: true,
    );
    expect(
      rect(tester, 'After').top - rect(tester, 'Before').bottom,
      closeTo(18, .01),
    );
    expect(tester.takeException(), isNull);
  });

  for (final mode in [TextReadingMode.paged, TextReadingMode.scroll]) {
    testWidgets(
      'negative trailing margin keeps the final painted line reachable in $mode',
      (tester) async {
        tester.view.physicalSize = const Size(390, 820);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        FlowPagination? pages;
        await pump(
          tester,
          '<div style="margin-bottom:-10000px"><p>${List.generate(80, (i) => 'Tail$i<br>').join()}</p></div>',
          mode: mode,
          onPages: (value) => pages = value,
        );
        if (mode == TextReadingMode.paged) {
          expect(pages!.pageCount, greaterThan(2));
          pages!.onPageSelected(pages!.pageCount - 1);
        } else {
          final scroll = tester
              .state<ScrollableState>(find.byType(Scrollable).first)
              .position;
          expect(scroll.maxScrollExtent, greaterThan(820));
          scroll.jumpTo(scroll.maxScrollExtent);
        }
        await tester.pumpAndSettle();
        final p = paragraph(tester, 'Tail79');
        final text = p.text.toPlainText();
        final start = text.indexOf('Tail79');
        final box = p
            .getBoxesForSelection(
              TextSelection(baseOffset: start, extentOffset: start + 6),
            )
            .first
            .toRect();
        final center = p.localToGlobal(box.center);
        expect(center.dy, inInclusiveRange(16, 812));
        expect(tester.takeException(), isNull);
      },
    );
  }
}
