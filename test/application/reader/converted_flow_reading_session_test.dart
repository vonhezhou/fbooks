import 'package:fbooks/application/reader/converted_flow_reading_session.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/domain/reading/flow_link.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/converted_flow_book.dart';

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import '../../support/converted_flow_fixture.dart';

void main() {
  test(
    'font loads once across chapters and failures preserve readable content',
    () async {
      final font = FlowEmbeddedFont(
        family: 'shared',
        faces: [
          Uint8List.fromList([1, 2]),
        ],
      );
      final book = ConvertedFlowBook(
        document: FlowDocument(
          publicationId: 'book',
          chapters: [
            for (var i = 0; i < 2; i++)
              FlowChapter(
                index: i,
                title: '',
                text: 'Text',
                embeddedFonts: [font],
              ),
          ],
        ),
        anchors: const [{}, {}],
        footnotes: const [{}, {}],
      );
      for (final fail in [false, true]) {
        var calls = 0;
        final session = ConvertedFlowReadingSession(
          book,
          registerFont: (_) async {
            calls++;
            if (fail) throw StateError('Font unavailable');
          },
        );
        await session.loadSearchChapter(0);
        expect(calls, 0);
        final chapters = await Future.wait([
          session.loadChapter(0),
          session.loadChapter(1),
        ]);
        expect(calls, 1);
        expect(chapters.map((chapter) => chapter.text), ['Text', 'Text']);
        await session.close();
      }
    },
  );
  test('snapshot session retains canonical search links notes and duplicate rejection', () async {
    final artifact = await convertedFlowFixture();
    final session = ConvertedFlowReadingSession(artifact.book);
    final chapter = await session.loadChapter(0);
    final search = await session.loadSearchChapter(0);
    expect(FlowTextIndex(search).revision, FlowTextIndex(chapter).revision);
    expect(search.blocks, isEmpty);
    final note = (await session.loadLinkContent(
      const FlowLinkTarget(chapterIndex: 1, anchor: 'target', isFootnote: true),
    ))!;
    expect(note.footnote!.text, 'Second target');
    expect(note.locator.textRange!.start, 0);
    for (final anchor in ['missing', 'duplicate']) {
      expect(
        await session.loadLinkContent(
          FlowLinkTarget(chapterIndex: 1, anchor: anchor),
        ),
        isNull,
      );
    }
    await session.close();
    await expectLater(session.loadChapter(0), throwsStateError);
    await expectLater(session.loadSearchChapter(0), throwsStateError);
    await expectLater(
      session.loadLinkContent(const FlowLinkTarget(chapterIndex: 0)),
      throwsStateError,
    );
  });
}
