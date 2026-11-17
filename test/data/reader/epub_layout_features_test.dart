import 'package:epub_pro/epub_pro.dart';
import 'package:fbooks/data/reader/epub_layout_features.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/layout_fixture.dart';

void main() {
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
