import 'package:epub_pro/epub_pro.dart';
import 'package:fbooks/data/reader/epub_layout_features.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xml/xml.dart';

import '../../support/layout_fixture.dart';

void main() {
  test(
    'spreads require explicit direction and complementary physical sides',
    () {
      ({String path, XmlDocument document}) package(
        String direction,
        String first,
        String second, {
        String spread = 'landscape',
      }) => (
        path: 'OPS/book.opf',
        document: XmlDocument.parse('''
        <package><metadata><meta property="rendition:spread">$spread</meta></metadata>
        <manifest><item id="a" href="a.xhtml"/><item id="b" href="b.xhtml"/></manifest>
        <spine page-progression-direction="$direction"><itemref idref="a" properties="$first"/>
        <itemref idref="b" properties="$second"/></spine></package>'''),
      );
      const chapters = ['a.xhtml', 'b.xhtml'];
      const l = 'page-spread-left';
      const r = 'page-spread-right';
      for (final rtl in [true, false]) {
        final book = package(rtl ? 'rtl' : 'ltr', rtl ? r : l, rtl ? l : r);
        expect(epubFixedSpreadPartner(book, chapters, 0), (
          index: 1,
          onLeft: rtl,
        ));
        expect(epubFixedSpreadPartner(book, chapters, 1), (
          index: 0,
          onLeft: !rtl,
        ));
        expect(
          epubFixedSpreadPartner(book, chapters.reversed.toList(), 0),
          isNull,
        );
        expect(epubFixedSpreadPartner(book, [chapters.first], 0), isNull);
      }
      for (final book in [
        package('default', l, r),
        package('ltr', r, l),
        package('rtl', l, r),
        package('ltr', l, l),
        package('ltr', l, '$r $l'),
        package('ltr', l, '$r rendition:layout-reflowable'),
        package('ltr', l, '$r rendition:spread-none'),
        package('ltr', l, r, spread: 'none'),
      ]) {
        expect(epubFixedSpreadPartner(book, chapters, 0), isNull);
        expect(epubFixedSpreadPartner(book, chapters, 1), isNull);
      }
    },
  );
  for (final (global, properties, refined, legacy, expected) in [
    ('pre-paginated', '', null, false, true),
    ('reflowable', 'rendition:layout-pre-paginated', null, false, true),
    ('pre-paginated', 'rendition:layout-reflowable', null, false, false),
    ('pre-paginated', '', 'reflowable', false, false),
    ('reflowable', '', 'pre-paginated', false, true),
    (null, '', null, true, true),
    ('reflowable', '', null, true, false),
    (null, '', null, false, false),
  ]) {
    test(
      'fixed layout resolves global=$global item=$properties refined=$refined legacy=$legacy',
      () async {
        final book = await EpubReader.openBook(
          epubLayoutFixture(
            globalLayout: global,
            spineProperties: properties,
            refinedLayout: refined,
            legacyFixedLayout: legacy,
          ),
        );
        addTearDown(book.epubArchive.clear);
        expect(epubUsesFixedLayout(book, 'OPS/body.xhtml'), expected);
      },
    );
  }
}
