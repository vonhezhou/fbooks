import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:fbooks/application/reader/converted_flow_reading_session.dart';
import 'package:fbooks/application/reader/flow_reading_migration.dart';
import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/application/speech/speech_passage.dart';
import 'package:fbooks/data/reader/epub_flow_compatibility.dart';
import 'package:fbooks/data/reader/epub_flow_converter.dart';
import 'package:fbooks/data/reader/local_flow_reading_session.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/converted_flow_book.dart';
import 'package:fbooks/domain/reading/flow_link.dart';
import 'package:fbooks/domain/reading/flow_layout_feature.dart';
import 'package:fbooks/domain/reading/reading_annotation.dart';
import 'package:fbooks/domain/reading/reading_bookmark.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/reading_progress.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/epub_conversion_fixture.dart';
import '../../support/media_overlay_fixture.dart';

Future<(FlowReadingSession, FlowDocument)> openLegacy(Uint8List bytes) async {
  final directory = await Directory.systemTemp.createTemp(
    'fbooks-legacy-compatibility-',
  );
  addTearDown(() => directory.delete(recursive: true));
  final file = File('${directory.path}/source.epub');
  await file.writeAsBytes(bytes);
  final session = await LocalFlowReadingSessionFactory().open(
    Publication(
      id: 'book',
      title: 'Book',
      source: const LibrarySource(
        id: 'local',
        kind: LibrarySourceKind.local,
        name: 'Local',
      ),
      format: PublicationFormat.epub,
      assets: [
        PublicationAsset(
          id: 'asset',
          publicationId: 'book',
          kind: PublicationAssetKind.localFile,
          location: file.uri,
        ),
      ],
    ),
  );
  addTearDown(session.close);
  final search = session as FlowSearchReadingSession;
  return (
    session,
    FlowDocument(
      publicationId: 'book',
      chapters: [
        for (var i = 0; i < session.document.chapters.length; i++)
          await search.loadSearchChapter(i),
      ],
      tableOfContents: session.document.tableOfContents,
      pageDirection: session.document.pageDirection,
    ),
  );
}

void main() {
  test('explicit source traces reject ambiguous literal hashes and excessive identities', () {
    FlowDocument old(String key) => FlowDocument(
      publicationId: 'book',
      chapters: [
        FlowChapter(index: 0, title: '', sourceKey: key, text: 'Same'),
      ],
    );
    final target = ConvertedFlowBook(
      document: const FlowDocument(
        publicationId: 'book',
        chapters: [
          FlowChapter(
            index: 0,
            title: '',
            sourceKey: 'epub:OPS/one#',
            text: 'Same',
          ),
          FlowChapter(
            index: 1,
            title: '',
            sourceKey: 'epub:OPS/two#',
            text: 'Same',
          ),
        ],
      ),
      anchors: const [{}, {}],
      footnotes: const [{}, {}],
      chapterKeyPrefixes: const {
        'epub:chapter#': 'epub:OPS/one#',
        'epub:chapter#part#': 'epub:OPS/two#',
      },
    );
    expect(
      epubFlowChapterAliases(old('epub:chapter#part#id'), target),
      isEmpty,
    );
    expect(epubFlowChapterAliases(old('epub:Chapter#id'), target), isEmpty);
    expect(
      epubFlowChapterAliases(
        old('epub:chapter#${List.filled(70, '#').join()}'),
        target,
      ),
      isEmpty,
    );
    expect(epubFlowChapterAliases(old('epub:chapter#start'), target), {
      'epub:chapter#start': 'epub:OPS/one#',
    });
  });
  for (final heading in [false, true]) {
    test(
      'real legacy and converted ZIP retain positions search bookmarks annotations anchors and notes heading=$heading',
      () async {
        final archive = ZipDecoder().decodeBytes(
          epubConversionFixture(
            first:
                '''<html><head><style>p:first-child{font-style:italic}</style></head><body>
        ${heading ? '<h1 id="title"><a id="title-id" name="title-name">Source title</a></h1>' : ''}
        <p id="first">First 中文 <strong>bold</strong></p><p><a href="b.xhtml#target">Note link</a></p>
        </body></html>''',
          ),
        );
        String text(String name) =>
            utf8.decode(archive.findFile(name)!.content);
        if (heading) {
          archive.addFile(
            ArchiveFile.string(
              'OPS/toc.ncx',
              text('OPS/toc.ncx')
                  .replaceFirst('text/a.xhtml#first', 'text/a.xhtml'),
            ),
          );
        }
        archive.addFile(
          ArchiveFile.string(
            'OPS/text/b.xhtml',
            text('OPS/text/b.xhtml').replaceFirst(
              '<p id="target">',
              '<p id="target" role="doc-footnote">',
            ),
          ),
        );
        final bytes = Uint8List.fromList(ZipEncoder().encode(archive));
        final (legacy, before) = await openLegacy(bytes);
        final converted = await EpubFlowConverter().convert(bytes);
        final snapshot = await converted.book.snapshot('book');
        final plan = FlowReadingMigrationPlan(
          legacy: before,
          target: snapshot.document,
          chapterAliases: epubFlowChapterAliases(before, snapshot),
        );
        expect(
          plan.issues.map((issue) => '${issue.kind.name}:${issue.chapterKey}'),
          isEmpty,
          reason:
              '${before.chapters.map((chapter) => chapter.sourceKey).toList()} -> ${snapshot.document.chapters.map((chapter) => chapter.sourceKey).toList()}',
        );
        final view = plan.legacyIdentityView(snapshot);
        final native = ConvertedFlowReadingSession(view);
        expect(
          view.document.chapters.map((chapter) => chapter.sourceKey),
          before.chapters.map((chapter) => chapter.sourceKey),
        );
        if (heading) expect(view.document.chapters.first.title, 'Source title');
        final range = FlowTextIndex(before.chapters.first)
            .range(0, 'First中文bold'.length);
        final oldLocator = TextOffsetLocator(
          chapterIndex: 0,
          offset: 80,
          chapterId: range.chapterKey,
          textRange: range,
        );
        final date = DateTime.utc(2020);
        final annotation = ReadingAnnotation(
          id: 'a',
          publicationId: 'book',
          locator: oldLocator,
          quote: 'First 中文 bold',
          color: AnnotationColor.yellow,
          note: 'Saved note',
          createdAt: date,
          updatedAt: date,
        );
        final saved =
            FlowReadingMigrationPlan(
              legacy: before,
              target: view.document,
            ).mapData(
              progress: ReadingProgress(
                publicationId: 'book',
                locator: oldLocator,
                updatedAt: date,
              ),
              bookmarks: [
                ReadingBookmark(
                  id: 'b',
                  publicationId: 'book',
                  name: 'Saved bookmark',
                  locator: oldLocator,
                  createdAt: date,
                ),
              ],
              annotations: [annotation],
            );
        expect(saved.canApply, isTrue);
        expect(
          FlowTextIndex(await native.loadSearchChapter(0)).validate(range),
          TextRangeStatus.resolved,
        );
        expect(
          FlowTextIndex(await native.loadChapter(0)).textFor(range),
          annotation.quote,
        );
        for (final chapter in before.chapters) {
          final current = FlowTextIndex(
            await native.loadChapter(chapter.index),
          );
          for (final passage in speechPassages(chapter)) {
            expect(
              current.validate(passage.locator.textRange!),
              TextRangeStatus.resolved,
            );
            expect(
              FlowTextIndex.normalize(
                current.textFor(passage.locator.textRange!)!,
              ),
              FlowTextIndex.normalize(passage.text),
            );
          }
        }
        final oldAnchors = legacy as FlowAnchorReadingSession;
        expect(
          plan.compareAnchors(
            legacyAnchors: [
              for (var i = 0; i < before.chapters.length; i++)
                await oldAnchors.loadUniqueAnchors(i),
            ],
            targetAnchors: [
              for (var i = 0; i < before.chapters.length; i++)
                await native.loadUniqueAnchors(i),
            ],
          ),
          isEmpty,
        );
        final oldNote = (await (legacy as FlowLinkReadingSession)
            .loadLinkContent(
              const FlowLinkTarget(chapterIndex: 1, anchor: 'target'),
            ))!;
        final newNote = (await native.loadLinkContent(
          const FlowLinkTarget(chapterIndex: 1, anchor: 'target'),
        ))!;
        expect(newNote.footnote!.text, oldNote.footnote!.text);
        expect(
          newNote.locator.textRange!.start,
          oldNote.locator.textRange!.start,
        );
        expect(
          await native.loadLinkContent(
            const FlowLinkTarget(chapterIndex: 1, anchor: 'duplicate'),
          ),
          isNull,
        );
        if (heading) {
          for (final anchor in ['title', 'title-id', 'title-name']) {
            expect(
              (await native.loadLinkContent(
                FlowLinkTarget(chapterIndex: 0, anchor: anchor),
              ))!.locator.textRange!.start,
              0,
            );
          }
        }
      },
    );
  }

  test('cleaning removed active content cannot silently shift existing stable ranges', () async {
    final bytes = epubConversionFixture();
    final (_, before) = await openLegacy(bytes);
    final converted = await EpubFlowConverter().convert(bytes);
    final snapshot = await converted.book.snapshot('book');
    final after = snapshot.document;
    final plan = FlowReadingMigrationPlan(
      legacy: before,
      target: after,
      chapterAliases: epubFlowChapterAliases(before, snapshot),
    );
    expect(plan.documentsMatch, isFalse);
    expect(
      plan.issues.any(
        (issue) => issue.kind == FlowMigrationIssueKind.changedCanonicalText,
      ),
      isTrue,
    );
  });

  test('packaged media overlay cue ranges retain their canonical identity in the compatibility view', () async {
    final bytes = Uint8List.fromList(mediaOverlayFixture());
    final (legacy, before) = await openLegacy(bytes);
    final converted = await EpubFlowConverter().convert(bytes);
    final snapshot = await converted.book.snapshot('book');
    final plan = FlowReadingMigrationPlan(
      legacy: before,
      target: snapshot.document,
      chapterAliases: epubFlowChapterAliases(before, snapshot),
    );
    expect(plan.issues, isEmpty);
    final view = plan.legacyIdentityView(snapshot);
    final overlays = (await (legacy as FlowMediaOverlayReadingSession)
        .loadMediaOverlay())!;
    expect(overlays.cues, isNotEmpty);
    for (final cue in overlays.cues) {
      final index = FlowTextIndex(
        view.document.chapters[cue.locator.chapterIndex],
      );
      expect(index.validate(cue.locator.textRange!), TextRangeStatus.resolved);
      expect(
        FlowTextIndex.normalize(index.textFor(cue.locator.textRange!)!),
        FlowTextIndex.normalize(cue.text),
      );
    }
  });

  test(
    'fixed layout and vertical declarations keep their existing reflow notices',
    () async {
      final archive = ZipDecoder().decodeBytes(
        epubConversionFixture(
          first: '<body style="writing-mode:vertical-rl"><p id="first">Text</p></body>',
        ),
      );
      final opf = utf8
          .decode(archive.findFile('OPS/book.opf')!.content)
          .replaceFirst(
            '</metadata>',
            '<meta property="rendition:layout">pre-paginated</meta></metadata>',
          );
      archive.addFile(ArchiveFile.string('OPS/book.opf', opf));
      final converted = await EpubFlowConverter().convert(
        Uint8List.fromList(ZipEncoder().encode(archive)),
      );
      expect(
        (await converted.book.chapter(0)).layoutFeatures,
        containsAll([
          FlowLayoutFeature.fixedLayout,
          FlowLayoutFeature.verticalWriting,
        ]),
      );
    },
  );
}
