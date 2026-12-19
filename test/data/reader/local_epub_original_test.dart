import 'dart:io';

import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/data/reader/epub_source_snapshots.dart';
import 'package:fbooks/data/reader/local_epub_original.dart';
import 'package:fbooks/data/reader/local_flow_reading_session.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/epub_conversion_fixture.dart';

void main() {
  late Directory root;
  late File book;
  late Publication publication;
  late FlowReadingSession reading;
  late EpubSourceSnapshots snapshots;
  setUp(() async {
    root = await Directory.systemTemp.createTemp('fbooks-original-');
    book = await File('${root.path}/book.epub')
        .writeAsBytes(epubConversionFixture());
    publication = Publication(
      id: 'book',
      title: 'Original fixture',
      format: PublicationFormat.epub,
      source: const LibrarySource(
        id: 'local',
        kind: LibrarySourceKind.local,
        name: 'Local',
      ),
      assets: [
        PublicationAsset(
          id: 'file',
          publicationId: 'book',
          kind: PublicationAssetKind.localFile,
          location: book.uri,
        ),
      ],
    );
    reading = await LocalFlowReadingSessionFactory(
      sourceSnapshots: EpubSourceSnapshots(
        Directory('${root.path}/flow-inputs'),
      ),
    ).open(publication);
    snapshots = EpubSourceSnapshots(Directory('${root.path}/original'));
  });
  tearDown(() async {
    await reading.close();
    await root.delete(recursive: true);
  });

  Future<void> expectReleased() async {
    expect(
      await snapshots.root
          .list(recursive: true)
          .where((f) => f.path.endsWith('.epub'))
          .toList(),
      isEmpty,
    );
  }

  test('按阅读会话顺序打开 NCX 逆序的章节，隔离两个同时打开的视图', () async {
    final first = await LocalEpubOriginal.open(
      snapshots,
      publication,
      reading,
      0,
      () => false,
    );
    addTearDown(first.close);
    final other = await LocalEpubOriginal.open(
      snapshots,
      publication,
      reading,
      1,
      () => false,
    );
    addTearDown(other.close);
    expect(first.location.path, endsWith('a.xhtml'));
    expect(other.location.path, endsWith('b.xhtml'));
    expect((await first.read(first.location))?.mimeType, 'text/html');
    expect(await first.read(other.location), isNull);
    expect(await first.read(first.location.resolve('b.xhtml')), isNull);
    final pending = first.read(first.location);
    await Future.wait([first.close(), first.close()]);
    expect(await pending, isNull);
    expect(await first.read(first.location), isNull);
    expect((await other.read(other.location))?.mimeType, 'text/html');
    await other.close();
    await expectReleased();
  });
  test('原件发生变化或取消打开时不留下快照', () async {
    await book.writeAsBytes(epubConversionFixture(first: '<p>changed</p>'));
    await expectLater(
      LocalEpubOriginal.open(snapshots, publication, reading, 0, () => false),
      throwsFormatException,
    );
    await expectLater(
      LocalEpubOriginal.open(snapshots, publication, reading, 0, () => true),
      throwsStateError,
    );
    await expectReleased();
  });
}
