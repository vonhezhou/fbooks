import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/flow_layout_feature.dart';
import 'package:fbooks/domain/reading/reading_locator.dart' as reading;
import 'package:fbooks/features/reader/presentation/epub_fixed_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';

void main() {
  FlowChapter chapter({
    String css = 'body{writing-mode:vertical-rl}',
    String body = '<p>山</p>',
    String text = '山',
    Set<FlowLayoutFeature> features = const {FlowLayoutFeature.verticalWriting},
  }) => FlowChapter(
    index: 0,
    title: '山',
    text: text,
    layoutFeatures: features,
    fixedLayoutHtml: '<style>$css</style>$body',
  );

  test(
    'requires explicit and uniform vertical text matching canonical content',
    () {
      expect(
        VerticalTextPreview.parse(
          chapter(css: 'body{writing-mode:vertical-lr}'),
        )!.rightToLeft,
        isFalse,
      );
      for (final c in [
        chapter(features: {}),
        chapter(
          features: {
            FlowLayoutFeature.fixedLayout,
            FlowLayoutFeature.verticalWriting,
          },
        ),
        chapter(css: ''),
        chapter(
          css: 'body{writing-mode:vertical-rl}p{writing-mode:horizontal-tb}',
        ),
        chapter(body: '<p hidden>山</p>'),
        chapter(body: '<p style="display:none">山</p>'),
        chapter(body: '<script></script><p>山</p>'),
        chapter(body: '<p>山<img src="a"/></p>'),
        chapter(body: '<p><ruby>山<rt></rt></ruby></p>'),
        chapter(
          body: '<p><ruby>山<img src="old.png"/><rt>やま</rt></ruby></p>',
          text: '山やま',
        ),
        chapter(body: '<p>\u3099山</p>', text: '\u3099山'),
        chapter(
          body: '<p>山\u{E0100}\u{E0100}</p>',
          text: '山\u{E0100}\u{E0100}',
        ),
        chapter(body: '<p>山👩‍💻</p>', text: '山👩‍💻'),
        chapter(text: '川'),
      ]) {
        expect(VerticalTextPreview.parse(c), isNull, reason: c.fixedLayoutHtml);
      }
    },
  );
  testWidgets('vertical CJK cells keep graphemes and UTF-16 ruby ranges', (
    tester,
  ) async {
    const base = '𠮷';
    const kana = 'か\u3099';
    const variant = '葛\u{E0100}';
    const text = '$base$kana$variant韓글山';
    final c = chapter(
      text: text,
      body: '<p><ruby>$base<rt>$kana</rt></ruby>$variant韓글山</p>',
    );
    final hits = <reading.TextRange>[];
    await tester.pumpWidget(
      MaterialApp(home: VerticalTextPreview.parse(c)!.buildColumns(hits.add)),
    );
    for (final glyph in [base, kana, variant, '韓', '글', '山']) {
      await tester.tap(find.text(glyph));
    }
    expect(hits.map((r) => r.start), [0, 2, 4, 7, 8, 9]);
    expect(hits.map(FlowTextIndex(c).textFor).join(), text);
    final y = tester.getCenter(find.text(base)).dy;
    expect(tester.getCenter(find.text(variant)).dy - y, 22);
    expect(tester.getCenter(find.text('韓')).dy - y, 44);
  });

  testWidgets(
    'vertical book title brackets wrap with text and copy unchanged',
    (tester) async {
      const text = '甲乙丙丁戊《書中自有玉》';
      final c = chapter(text: text, body: '<p>$text</p>');
      final hits = <reading.TextRange>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox(
              height: 156,
              child: VerticalTextPreview.parse(c)!.buildColumns(hits.add),
            ),
          ),
        ),
      );
      final x = tester.getCenter(find.text('書')).dx;
      expect(tester.getCenter(find.text('︽')).dx, x);
      expect(x, lessThan(tester.getCenter(find.text('戊')).dx));
      expect(tester.getCenter(find.text('玉')).dx, lessThan(x));
      await tester.tap(find.text('︽'));
      await tester.tap(find.text('︾'));
      expect(hits.map(FlowTextIndex(c).textFor).join(), '《》');
      expect(hits.last.start, text.length - 1);
    },
  );

  testWidgets('普通竖排保留原书缺字占位符和小型花括号的位置', (tester) async {
    const c = FlowChapter(index: 0, title: '書', text: '甲乙丙丁戊﹛窄□襖﹜');
    final hits = <reading.TextRange>[];
    final preview = VerticalTextPreview.fromText(c);
    expect(preview, isNotNull);
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox(height: 156, child: preview!.buildColumns(hits.add)),
        ),
      ),
    );
    double column(String glyph) => tester.getCenter(find.text(glyph)).dx;
    expect(column('︷'), lessThan(column('戊')));
    expect(column('︷'), column('窄'));
    for (final glyph in ['︷', '窄', '□', '襖', '︸']) {
      await tester.tap(find.text(glyph));
    }
    expect(hits.map(FlowTextIndex(c).textFor).join(), '﹛窄□襖﹜');
  });

  testWidgets('普通竖排保留弯引号和日文符号的原文位置', (tester) async {
    const c = FlowChapter(index: 0, title: '書', text: '甲乙丙丁戊“二〇×年―”');
    final hits = <reading.TextRange>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox(
            height: 156,
            child: VerticalTextPreview.fromText(c)!.buildColumns(hits.add),
          ),
        ),
      ),
    );
    double column(String glyph) => tester.getCenter(find.text(glyph)).dx;
    expect(column('﹃'), lessThan(column('戊')));
    expect(column('﹃'), column('二'));
    expect(column('﹄'), column('―'));
    for (final glyph in ['﹃', '二', '〇', '×', '年', '―', '﹄']) {
      await tester.tap(find.text(glyph));
    }
    expect(hits.map(FlowTextIndex(c).textFor).join(), '“二〇×年―”');
  });

  testWidgets(
    'Latin word space has no locator and does not shift the next hit',
    (tester) async {
      final c = chapter(text: '山A B', body: '<p>山A B</p>');
      final hits = <reading.TextRange>[];
      await tester.pumpWidget(
        MaterialApp(home: VerticalTextPreview.parse(c)!.buildColumns(hits.add)),
      );
      final a = tester.getCenter(find.text('A'));
      final b = tester.getCenter(find.text('B'));
      expect(b.dy - a.dy, 44);
      await tester.tapAt((a + b) / 2);
      await tester.tap(find.text('B'));
      expect(hits.single.start, 2);
      expect(FlowTextIndex(c).textFor(hits.single), 'B');
    },
  );

  testWidgets('mixed text wraps whole English words and keeps source offsets', (
    tester,
  ) async {
    final c = chapter(
      text: '甲乙丙丁WebKit山やま22WebKit。',
      body:
          '<p>甲乙丙丁Web<span>Kit</span><ruby>山<rt>やま</rt></ruby>'
          '<span style="text-combine-upright:all">22</span>WebKit。</p>',
    );
    final hits = <reading.TextRange>[];
    final layout = VerticalTextPreview.parse(c)!;
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox(
            width: 360,
            height: 222,
            child: layout.buildColumns(hits.add),
          ),
        ),
      ),
    );
    final words = find.text('WebKit', findRichText: true);
    expect(words, findsNWidgets(2));
    expect(
      tester.getCenter(words.first).dx,
      lessThan(tester.getCenter(find.text('丁')).dx),
    );
    expect(
      tester.getCenter(words.last).dx,
      lessThan(tester.getCenter(words.first).dx),
    );
    for (final word in [words.first, words.last]) {
      final paragraph = tester.renderObject<RenderParagraph>(word);
      final box = paragraph
          .getBoxesForSelection(
            const TextSelection(baseOffset: 3, extentOffset: 4),
          )
          .single
          .toRect();
      await tester.tapAt(paragraph.localToGlobal(box.center));
    }
    await tester.tap(find.text('ま'));
    await tester.tap(find.text('22'));
    expect(hits.map((r) => (r.start, r.end)), [
      (7, 8),
      (18, 19),
      (12, 13),
      (13, 15),
    ]);
    expect(hits.map(FlowTextIndex(c).textFor), ['K', 'K', 'ま', '22']);
  });

  testWidgets(
    'mixed columns keep punctuation with words and wrap oversized tokens',
    (tester) async {
      final c = chapter(
        text: '年EPUB3。章ABCDEFG末',
        body: '<p>年EPUB3。</p><p>章ABCDEFG末</p>',
      );
      final hits = <reading.TextRange>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox(
              width: 360,
              height: 156,
              child: VerticalTextPreview.parse(c)!.buildColumns(hits.add),
            ),
          ),
        ),
      );
      // 每列六格，若把 EPUB3 填在第一列，会把句号挤到下一列的开头。
      final word = find.text('EPUB3', findRichText: true);
      final x = tester.getCenter(word).dx;
      expect(x, lessThan(tester.getCenter(find.text('年')).dx));
      final stop = find
          .ancestor(of: find.text('。'), matching: find.byType(GestureDetector))
          .first;
      expect(tester.getCenter(stop).dx, closeTo(x, 0.01));
      expect(
        tester.getCenter(find.text('G')).dx,
        lessThan(tester.getCenter(find.text('A')).dx),
      );
      await tester.tap(find.text('G'));
      await tester.tap(find.text('末'));
      expect(hits.map((r) => r.start), [14, 15]);
    },
  );

  testWidgets('English lines wrap by word and preserve repeated word hits', (
    tester,
  ) async {
    const text = 'One two two ABCDEFGHI';
    final layout = VerticalTextPreview.parse(
      chapter(text: text, body: '<p>$text</p>'),
    )!;
    final hits = <reading.TextRange>[];
    Future<void> show(double height) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox(
              width: 360,
              height: height,
              child: layout.buildColumns(hits.add),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> tap(String line, int i) async {
      final paragraph = tester.renderObject<RenderParagraph>(
        find.text(line, findRichText: true),
      );
      final box = paragraph
          .getBoxesForSelection(
            TextSelection(baseOffset: i, extentOffset: i + 1),
          )
          .single
          .toRect();
      await tester.tapAt(paragraph.localToGlobal(box.center));
    }

    // 测试字体 Ahem 为等宽，首列可容纳八个字符。
    await show(200);
    await tap('One two', 3);
    expect(hits, isEmpty);
    await tap('One two', 4);
    await tap('two', 0);
    await tap('ABCDEFGH', 7);
    await tap('I', 0);
    await show(400);
    await tap('One two two', 8);
    expect(hits.map((range) => range.start), [3, 6, 16, 17, 6]);
    expect(hits.map(FlowTextIndex(layout.chapter).textFor), [
      't',
      't',
      'H',
      'I',
      't',
    ]);
  });

  testWidgets(
    'marked digits occupy one cell and either half selects the group',
    (tester) async {
      final c = chapter(
        css: 'body{writing-mode:vertical-rl}span.tcy{-epub-text-combine:horizontal}',
        body:
            '<p>甲乙丙丁戊<span class="tcy">22</span>年'
            '<span style="text-combine-upright:all">3</span>月</p>',
        text: '甲乙丙丁戊22年3月',
      );
      final hits = <reading.TextRange>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox(
              width: 240,
              height: 156,
              child: VerticalTextPreview.parse(c)!.buildColumns(hits.add),
            ),
          ),
        ),
      );
      Offset pos(String t) => tester.getCenter(find.text(t));
      expect(pos('22').dx, pos('戊').dx);
      expect(pos('22').dy - pos('戊').dy, 22);
      expect(pos('年').dx, lessThan(pos('22').dx));
      expect(
        find.ancestor(of: find.text('3'), matching: find.byType(RotatedBox)),
        findsNothing,
      );
      for (final dx in [-6.0, 6.0]) {
        await tester.tapAt(pos('22') + Offset(dx, 0));
      }
      await tester.tap(find.text('年'));
      await tester.tap(find.text('3'));
      expect(hits.map((r) => (r.start, r.end)), [
        (5, 7),
        (5, 7),
        (7, 8),
        (8, 9),
      ]);
      expect(hits.map(FlowTextIndex(c).textFor), ['22', '22', '年', '3']);
    },
  );

  testWidgets('unmarked, overridden and longer numbers retain individual hits', (
    tester,
  ) async {
    final c = chapter(
      css:
          'body{writing-mode:vertical-rl}.tcy{-webkit-text-combine:horizontal}'
          '#off{text-combine-upright:none}',
      body:
          '<p>年12<span class="tcy" id="off">34</span>'
          '<span class="tcy">567</span><span class="tcy">８９</span></p>',
      text: '年1234567８９',
    );
    final hits = <reading.TextRange>[];
    await tester.pumpWidget(
      MaterialApp(home: VerticalTextPreview.parse(c)!.buildColumns(hits.add)),
    );
    for (final t in ['1', '4', '6', '８９']) {
      await tester.tap(find.text(t));
    }
    expect(hits.map((r) => (r.start, r.end)), [
      (1, 2),
      (4, 5),
      (6, 7),
      (8, 10),
    ]);
  });

  testWidgets(
    'paged preview follows right swipes and leaves the last page right aligned',
    (tester) async {
      final c = chapter(
        text: '甲乙丙丁戊',
        body: '<p>甲</p><p>乙</p><p>丙</p><p>丁</p><p>戊</p>',
      );
      final layout = VerticalTextPreview.parse(c)!;
      final hits = <reading.TextRange>[];
      Future<void> show(double width, {bool paged = true}) async {
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: width,
                  height: 300,
                  child: layout.buildColumns(hits.add, paged: paged),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await show(116);
      expect(find.text('Page 1 of 3'), findsOneWidget);
      final right = tester.getCenter(find.text('甲')).dx;
      expect(right, greaterThan(tester.getCenter(find.text('乙')).dx));
      await tester.drag(find.byType(PageView), const Offset(90, 0));
      await tester.pumpAndSettle();
      expect(find.text('Page 2 of 3'), findsOneWidget);
      expect(find.text('丙').hitTestable(), findsOneWidget);
      await tester.tap(find.byTooltip('Next page'));
      await tester.pumpAndSettle();
      expect(find.text('Page 3 of 3'), findsOneWidget);
      expect(tester.getCenter(find.text('戊')).dx, closeTo(right, 0.01));
      expect(find.text('丁').hitTestable(), findsNothing);
      await tester.tapAt(
        tester.getCenter(find.byType(PageView)) - const Offset(30, 0),
      );
      expect(hits, isEmpty);
      await show(170);
      expect(find.text('Page 2 of 2'), findsOneWidget);
      await tester.tap(find.text('戊'));
      expect(hits.single.start, 4);
      await show(116, paged: false);
      expect(find.text('戊').hitTestable(), findsOneWidget);
      await show(116);
      expect(find.text('Page 3 of 3'), findsOneWidget);
      await tester.tap(find.byTooltip('Previous page'));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(PageView), const Offset(-90, 0));
      await tester.pumpAndSettle();
      expect(find.text('Page 1 of 3'), findsOneWidget);
    },
  );

  testWidgets('resizing and scaling keep the same ruby group in view', (
    tester,
  ) async {
    final prefix = '川' * 120;
    final suffix = '${'水' * 300}終';
    final layout = VerticalTextPreview.parse(
      chapter(
        text: '$prefix山やま$suffix',
        body: '<p>$prefix<ruby>山<rt>やま</rt></ruby>$suffix</p>',
      ),
    )!;
    final hits = <reading.TextRange>[];
    Future<void> show(double height, double scale, {bool paged = false}) async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(scale)),
            child: Center(
              child: SizedBox(
                width: 180,
                height: height,
                child: layout.buildColumns(hits.add, paged: paged),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await show(288, 1);
    final list = tester.widget<ListView>(find.byType(ListView));
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable));
    scroll.position.jumpTo(10 * list.itemExtent!);
    await tester.pumpAndSettle();
    expect(find.text('山').hitTestable(), findsOneWidget);
    await show(288, 1, paged: true);
    expect(find.text('山').hitTestable(), findsOneWidget);
    await show(300, 1.5, paged: true);
    expect(find.text('ま').hitTestable(), findsOneWidget);
    await show(156, 1);
    expect(find.text('山').hitTestable(), findsOneWidget);
    await show(300, 1.5);
    expect(find.text('ま').hitTestable(), findsOneWidget);
    await show(288, 1);
    await tester.tap(find.text('ま'));
    expect(hits.single.start, 122);

    final end = tester.state<ScrollableState>(find.byType(Scrollable));
    end.position.jumpTo(end.position.maxScrollExtent);
    await tester.pumpAndSettle();
    await show(120, 1.5);
    expect(find.text('終').hitTestable(), findsOneWidget);
    await show(260, 1);
    await tester.tap(find.text('終'));
    expect(hits.last.start, 423);
  });

  testWidgets('columns run right to left and long ruby stays with its base', (
    tester,
  ) async {
    final c = chapter(
      text: '一二三四五情じょう。山',
      body:
          '<p>一二三四五<ruby>情<!--<img src="old.png"/>-->'
          '<rt>じょう</rt></ruby>。</p><p>山</p>',
    );
    final layout = VerticalTextPreview.parse(c)!;
    final hits = <reading.TextRange>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox(
            width: 300,
            height: 156,
            child: layout.buildColumns(hits.add),
          ),
        ),
      ),
    );
    Offset pos(String t) => tester.getCenter(
      find
          .ancestor(of: find.text(t), matching: find.byType(GestureDetector))
          .first,
    );
    expect(pos('一').dx, greaterThan(pos('情').dx));
    expect(pos('情').dx, greaterThan(pos('山').dx));
    expect(pos('じ').dx, greaterThan(pos('情').dx));
    expect(pos('じ').dy, lessThan(pos('う').dy));
    expect(pos('。').dx, pos('情').dx);
    for (final t in ['情', 'ょ', '山']) {
      await tester.tap(find.text(t));
    }
    expect(hits.map((r) => r.start), [5, 7, 10]);
    expect(hits.map(FlowTextIndex(c).textFor), ['情', 'ょ', '山']);
    final target = reading.TextOffsetLocator(
      chapterIndex: 0,
      offset: 0,
      textRange: hits.first,
    );
    expect(layout.canNavigate(c, target), isTrue);
    expect(layout.canNavigate(chapter(text: '一二三四五別じょう。山'), target), isFalse);
  });
}
