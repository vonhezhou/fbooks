import 'dart:io';

import 'package:fbooks/application/reader/flow_link_resolver.dart';
import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/local_flow_reading_session.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/reading/flow_link.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/epub_link_fixture.dart';

void main() {
  late FlowReadingSession session;
  setUp(() async {
    final directory = await Directory.systemTemp.createTemp('fbooks-links-');
    addTearDown(() => directory.delete(recursive: true));
    final file = File('${directory.path}/links.epub');
    await writeEpubLinkFixture(file);
    session = await LocalFlowReadingSessionFactory().open(
      Publication(
        id: 'links',
        source: const LibrarySource(
          id: 'local',
          kind: LibrarySourceKind.local,
          name: 'Local',
        ),
        title: 'Links',
        format: PublicationFormat.epub,
        assets: [
          PublicationAsset(
            id: 'asset',
            publicationId: 'links',
            kind: PublicationAssetKind.localFile,
            location: file.uri,
          ),
        ],
      ),
    );
    addTearDown(session.close);
  });

  test(
    'same-file links preserve fragments and resolve canonical text ranges',
    () async {
      final chapter = await session.loadChapter(0);
      expect(
        chapter.transitionalHtml,
        contains('fbooks://chapter/0?anchor=same'),
      );
      final content = (await resolveFlowLink(
        session,
        const FlowLinkTarget(chapterIndex: 0, anchor: 'same'),
      ))!;
      final index = FlowTextIndex(chapter);
      expect(
        content.locator.textRange!.start,
        index.text.indexOf('Samechaptertarget.'),
      );
      expect(content.locator.textRange!.revision, index.revision);
      expect(content.footnote, isNull);
    },
  );

  test(
    'cross-file anchors, heading anchors and legacy named anchors resolve',
    () async {
      final target = (await resolveFlowLink(
        session,
        const FlowLinkTarget(chapterIndex: 1, anchor: 'end'),
      ))!;
      final index = FlowTextIndex(await session.loadChapter(1));
      expect(
        target.locator.textRange!.start,
        index.text.indexOf('Otherchaptertarget.'),
      );
      expect(
        (await resolveFlowLink(
          session,
          const FlowLinkTarget(chapterIndex: 0, anchor: 'heading'),
        ))!.locator.textRange!.start,
        0,
      );
      expect(
        (await resolveFlowLink(
          session,
          const FlowLinkTarget(chapterIndex: 0, anchor: 'legacy'),
        ))!.locator.textRange!.start,
        greaterThan(500),
      );
    },
  );

  test(
    'missing and duplicate anchors fail without guessing a position',
    () async {
      for (final anchor in ['missing', 'duplicate']) {
        expect(
          await resolveFlowLink(
            session,
            FlowLinkTarget(chapterIndex: 0, anchor: anchor),
          ),
          isNull,
        );
      }
      expect(
        await resolveFlowLink(session, const FlowLinkTarget(chapterIndex: -1)),
        isNull,
      );
      expect(
        await resolveFlowLink(session, const FlowLinkTarget(chapterIndex: 5)),
        isNull,
      );
    },
  );

  test('footnotes expose text and internal links, including nested notes and backlinks', () async {
    final content = (await resolveFlowLink(
      session,
      const FlowLinkTarget(chapterIndex: 1, anchor: 'fn1', isFootnote: true),
    ))!;
    expect(content.footnote!.text, contains('First footnote text.'));
    final links = content.footnote!.links;
    expect(links, hasLength(2));
    expect(links.first.target.chapterIndex, 0);
    expect(links.first.target.anchor, 'ref');
    expect(links.last.target.isFootnote, isTrue);
    final nested = (await resolveFlowLink(session, links.last.target))!;
    expect(nested.footnote!.text, contains('Second footnote text.'));
    expect(nested.footnote!.links.single.target.anchor, 'same');
    expect(await resolveFlowLink(session, links.first.target), isNotNull);
  });

  test('encoded anchors round trip and external links stay outside the internal contract', () async {
    final chapter = await session.loadChapter(0);
    expect(chapter.transitionalHtml, contains('anchor=%E7%BB%93'));
    final encoded = encodeFlowLink(
      const FlowLinkTarget(chapterIndex: 0, anchor: '结'),
    );
    final target = decodeFlowLink(encoded)!;
    expect(target.anchor, '结');
    expect(await resolveFlowLink(session, target), isNotNull);
    expect(decodeFlowLink('https://example.com'), isNull);
  });
}
