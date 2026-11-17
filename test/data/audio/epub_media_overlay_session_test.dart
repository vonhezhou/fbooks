import 'dart:io';

import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/local_flow_reading_session.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/layout_fixture.dart';
import '../../support/media_overlay_fixture.dart';

void main() {
  late Directory directory;
  late FlowReadingSession session;
  setUp(() async {
    directory = await Directory.systemTemp.createTemp('fbooks-media-overlays-');
  });
  tearDown(() async {
    await session.close();
    await directory.delete(recursive: true);
  });
  Future<FlowMediaOverlayReadingSession> open(List<int> bytes) async {
    final file = await File('${directory.path}/book.epub').writeAsBytes(bytes);
    session = await LocalFlowReadingSessionFactory(registerFont: (_) async {})
        .open(
          Publication(
            id: 'book',
            source: const LibrarySource(
              id: 'local',
              name: 'Local',
              kind: LibrarySourceKind.local,
            ),
            title: 'Book',
            format: PublicationFormat.epub,
            assets: [
              PublicationAsset(
                id: 'file',
                publicationId: 'book',
                kind: PublicationAssetKind.localFile,
                location: file.uri,
              ),
            ],
          ),
        );
    return session as FlowMediaOverlayReadingSession;
  }

  test('packaged SMIL resolves full canonical text ranges and repairs discardable cache', () async {
    final overlay = await open(mediaOverlayFixture());
    expect(overlay.hasMediaOverlay, true);
    expect(await overlay.isMediaOverlayCurrent(), true);
    final plan = (await overlay.loadMediaOverlay())!;
    expect(plan.cues, hasLength(2));
    final index = FlowTextIndex(await session.loadChapter(0));
    expect(
      index.validate(plan.cues.first.locator.textRange!),
      TextRangeStatus.resolved,
    );
    expect(
      index.textFor(plan.cues.first.locator.textRange!),
      'First narrated passage 😀.',
    );
    expect(
      index.textFor(plan.cues.last.locator.textRange!),
      'Second narrated passage.',
    );
    final cache = Directory('${directory.path}/cache').uri;
    final first = await overlay.prepareOverlayAudio(
      plan.cues.first.audioResource,
      cache,
    );
    expect(await File.fromUri(first).readAsBytes(), [1, 2, 3, 4]);
    await File.fromUri(first).writeAsBytes([9, 9, 9, 9]);
    expect(
      await overlay.prepareOverlayAudio(plan.cues.last.audioResource, cache),
      first,
    );
    expect(await File.fromUri(first).readAsBytes(), [1, 2, 3, 4]);
    await expectLater(
      overlay.prepareOverlayAudio('../unreferenced.mp3', cache),
      throwsFormatException,
    );
    final original = File('${directory.path}/book.epub');
    await original.writeAsBytes([...await original.readAsBytes(), 0]);
    expect(await overlay.isMediaOverlayCurrent(), false);
  });
  test(
    'percent-encoded audio manifest paths resolve to decoded package resources',
    () async {
      final overlay = await open(
        mediaOverlayFixture(
          audioName: 'book one.m4a',
          smil: '<smil><body><par><text src="../body.xhtml#one"/><audio src="../audio/book%20one.m4a" clipEnd="4s"/></par></body></smil>',
        ),
      );
      final cue = (await overlay.loadMediaOverlay())!.cues.single;
      expect(cue.audioResource, 'audio/book one.m4a');
      final file = await overlay.prepareOverlayAudio(
        cue.audioResource,
        Directory('${directory.path}/cache').uri,
      );
      expect(await File.fromUri(file).readAsBytes(), [1, 2, 3, 4]);
    },
  );
  test('ordinary EPUB does not expose narration capability', () async {
    final overlay = await open(epubLayoutFixture());
    expect(overlay.hasMediaOverlay, false);
    expect(await overlay.loadMediaOverlay(), isNull);
  });
  test('missing or duplicate anchors reject the timeline while ordinary reading remains available', () async {
    final overlay = await open(
      mediaOverlayFixture(
        body: '<h1>Title</h1><p id="one">One</p><p id="one">Duplicate</p><p id="two">Two</p>',
      ),
    );
    await expectLater(overlay.loadMediaOverlay(), throwsFormatException);
    expect((await session.loadChapter(0)).text, contains('Duplicate'));
  });
  test(
    'narrated title retains a chapter cursor without inventing body text',
    () async {
      final overlay = await open(
        mediaOverlayFixture(
          smil: '<smil><body><par><text src="../body.xhtml#heading"/><audio src="../audio/book.m4a" clipEnd="1s"/></par></body></smil>',
        ),
      );
      final cue = (await overlay.loadMediaOverlay())!.cues.single;
      expect(cue.locator.textRange!.start, 0);
      expect(cue.locator.textRange!.end, 0);
    },
  );
}
