import 'dart:async';

import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/domain/audio/media_overlay.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/library/library_source.dart';

import '../application/speech/speech_controller_test.dart' as speech;

final overlayRevision = List.filled(64, 'a').join();
MediaOverlayPlan overlayPlan({String? revision}) => MediaOverlayPlan(
  revision: revision ?? overlayRevision,
  cues: [
    MediaOverlayCue(
      audioResource: 'book.m4a',
      begin: const Duration(seconds: 2),
      end: const Duration(seconds: 6),
      locator: const TextOffsetLocator(chapterIndex: 0, offset: 0),
      text: 'First passage',
    ),
    MediaOverlayCue(
      audioResource: 'book.m4a',
      begin: const Duration(seconds: 8),
      end: const Duration(seconds: 12),
      locator: const TextOffsetLocator(chapterIndex: 0, offset: 20),
      text: 'Second passage',
    ),
  ],
);

class MemoryOverlayProgress implements MediaOverlayProgressRepository {
  MediaOverlayCheckpoint? value;
  final history = <String, MediaOverlayCheckpoint>{};
  bool failSave = false;
  @override
  Future<MediaOverlayCheckpoint?> load([String? publicationId]) async =>
      publicationId == null || publicationId == value?.publicationId
      ? value
      : history[publicationId];
  @override
  Future<void> save(MediaOverlayCheckpoint? checkpoint) async {
    if (failSave) throw StateError('Disk full');
    if (checkpoint != null) history[checkpoint.publicationId] = checkpoint;
    value = checkpoint;
  }
}

class TestOverlaySession
    implements FlowReadingSession, FlowMediaOverlayReadingSession {
  TestOverlaySession(this.plan);
  MediaOverlayPlan? plan;
  bool closed = false;
  bool current = true;
  Completer<void>? gate;
  @override
  Future<bool> isMediaOverlayCurrent() async => current;
  @override
  bool get hasMediaOverlay => plan != null;
  @override
  FlowDocument get document => const FlowDocument(
    publicationId: 'overlay-book',
    chapters: [
      FlowChapter(
        index: 0,
        title: 'Chapter',
        text: 'First passage. Second passage.',
      ),
    ],
  );
  @override
  Future<FlowChapter> loadChapter(int index) async => document.chapters[index];
  @override
  Future<MediaOverlayPlan?> loadMediaOverlay() async {
    await gate?.future;
    return plan;
  }

  @override
  Future<Uri> prepareOverlayAudio(String resource, Uri cacheRoot) async =>
      Uri.file('/tmp/book.m4a');
  @override
  Future<void> close() async {
    closed = true;
  }
}

class TestOverlaySessions implements FlowReadingSessionFactory {
  MediaOverlayPlan? plan = overlayPlan();
  TestOverlaySession? opened;
  Completer<void>? gate;
  @override
  Future<FlowReadingSession> open(Publication publication) async {
    if (!publication.id.startsWith('overlay')) {
      return speech.SpeechTestSessions().open(publication);
    }
    return opened = TestOverlaySession(plan)..gate = gate;
  }
}

class TestOverlayPublications extends speech.SpeechTestPublications {
  @override
  Future<Publication?> findById(String id) async => id.startsWith('overlay')
      ? Publication(
          id: id,
          source: LibrarySource(
            id: 'local',
            name: 'Local',
            kind: LibrarySourceKind.local,
          ),
          title: 'Narration',
          format: PublicationFormat.epub,
        )
      : super.findById(id);
}
