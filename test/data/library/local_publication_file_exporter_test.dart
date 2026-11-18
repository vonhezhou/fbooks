import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:fbooks/application/library/publication_file_actions.dart';
import 'package:fbooks/data/library/local_publication_file_exporter.dart';
import 'package:fbooks/data/reader/local_document_bundle.dart';
import 'package:fbooks/domain/audio/audio_playback.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/publication/publication_metadata.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/document_folder_fixture.dart';

void main() {
  late Directory root, cache;
  late LocalPublicationFileExporter exporter;
  late DateTime now;
  const source = LibrarySource(
    id: 'local',
    kind: LibrarySourceKind.local,
    name: 'Local',
  );
  setUp(() async {
    root = await Directory.systemTemp.createTemp('fbooks-share-test-');
    cache = Directory('${root.path}/cache');
    now = DateTime.utc(2026, 11, 18);
    exporter = LocalPublicationFileExporter(
      directory: () async => cache,
      now: () => now,
    );
  });
  tearDown(() => root.delete(recursive: true));
  Publication book(
    List<PublicationAsset> assets, {
    PublicationFormat format = PublicationFormat.text,
  }) => Publication(
    id: 'book',
    source: source,
    title: 'Source / title',
    authors: ['Source author'],
    format: format,
    assets: assets,
    userMetadata: PublicationMetadataOverrides(
      rating: 4,
      values: {
        PublicationMetadataField.title: 'Own / title',
        PublicationMetadataField.publisher: 'Own publisher',
      },
    ),
  );
  PublicationAsset asset(
    Uri file, {
    PublicationAssetKind kind = PublicationAssetKind.managedFile,
  }) => PublicationAsset(
    id: 'asset',
    publicationId: 'book',
    kind: kind,
    location: file,
    mediaType: 'text/plain',
  );

  test('shares a copy of the readable asset and metadata excludes paths and private source fields', () async {
    final original = await File('${root.path}/original.txt')
        .writeAsString('Original content');
    final publication = book([
      asset(original.uri),
      asset(
        Uri.parse('https://user:secret@server.invalid/book'),
        kind: PublicationAssetKind.importedSource,
      ),
    ]);
    final prepared = await exporter.prepare(
      publication,
      [],
      PublicationExportKind.book,
    );
    expect(
      await File.fromUri(prepared.location).readAsString(),
      'Original content',
    );
    expect(prepared.location, isNot(original.uri));
    expect(prepared.fileName, endsWith('.txt'));
    expect(prepared.mimeType, 'text/plain');
    expect(prepared.fileName, isNot(contains('/')));
    await prepared.release();
    await prepared.release();
    expect(await original.readAsString(), 'Original content');
    expect(await cache.list().toList(), isEmpty);
    final metadata = await exporter.prepare(
      publication,
      [],
      PublicationExportKind.metadata,
    );
    final bytes = await File.fromUri(metadata.location).readAsString();
    final value = jsonDecode(bytes) as Map;
    expect(value['title'], 'Own / title');
    expect(value['rating'], 4);
    expect(value['publisher'], 'Own publisher');
    expect(bytes, isNot(contains(root.path)));
    expect(bytes, isNot(contains('server.invalid')));
    expect(bytes, isNot(contains('secret')));
    expect(bytes, isNot(contains('Source / title')));
    await metadata.release();
    expect(
      await exporter.resolveForReveal(publication, []),
      File(await original.resolveSymbolicLinks()).uri,
    );
  });
  test('document bundle exports referenced files in a portable zip without modifying the managed package', () async {
    final folder = Directory('${root.path}/document');
    await writeDocumentFolderFixture(folder);
    final stage = await Directory('${root.path}/bundle').create();
    final managed = await createLocalDocumentBundle(
      rootPath: folder.path,
      entryPath: '${folder.path}/docs/index.md',
      temporaryPath: stage.path,
    );
    final before = await File(managed).readAsBytes();
    final prepared = await exporter.prepare(
      book([asset(File(managed).uri)], format: PublicationFormat.markdown),
      [],
      PublicationExportKind.book,
    );
    final zip = ZipDecoder().decodeBytes(
      await File.fromUri(prepared.location).readAsBytes(),
    );
    final names = zip.files.map((file) => file.name).toList();
    expect(
      names,
      containsAll([
        'docs/index.md',
        'next.html',
        'images/封面.png',
        'styles/theme',
        'styles/nested.css',
        'fonts/body.ttf',
      ]),
    );
    expect(
      names.any(
        (name) =>
            name.startsWith('content/') ||
            name.contains('unused') ||
            name == 'fbooks-document.json',
      ),
      false,
    );
    expect(prepared.mimeType, 'application/zip');
    expect(await File(managed).readAsBytes(), before);
    await prepared.release();
    zip.clear();
  });
  test('multi-track audio exports every track in playback order and reveal selects the first track', () async {
    final first = await File('${root.path}/z.mp3').writeAsString('first');
    final second = await File('${root.path}/a.m4b').writeAsString('second');
    final tracks = [
      for (final file in [first, second])
        AudioTrack(
          id: file.path,
          publicationId: 'book',
          title: 'Track',
          location: file.uri,
          revision: 'v1',
          duration: const Duration(seconds: 10),
        ),
    ];
    final publication = book([], format: PublicationFormat.audio);
    final single = await exporter.prepare(publication, [
      tracks.first,
    ], PublicationExportKind.book);
    expect(single.mimeType, 'audio/mpeg');
    expect(single.fileName, endsWith('.mp3'));
    await single.release();
    final prepared = await exporter.prepare(
      publication,
      tracks,
      PublicationExportKind.book,
    );
    final zip = ZipDecoder().decodeBytes(
      await File.fromUri(prepared.location).readAsBytes(),
    );
    expect(utf8.decode(zip.findFile('001.mp3')!.content), 'first');
    expect(utf8.decode(zip.findFile('002.m4b')!.content), 'second');
    expect(
      await exporter.resolveForReveal(publication, tracks),
      File(await first.resolveSymbolicLinks()).uri,
    );
    await prepared.release();
    expect(await first.exists(), true);
    zip.clear();
    await second.delete();
    await expectLater(
      exporter.prepare(publication, tracks, PublicationExportKind.book),
      throwsA(isA<FileSystemException>()),
    );
    expect(await cache.list().toList(), isEmpty);
  });
  test('missing primary cannot fall back to source or cover, and failed preparation clears staging', () async {
    final cover = await File('${root.path}/cover.png').writeAsString('cover');
    final missing = Uri.file('${root.path}/missing.txt');
    final publication = book([
      asset(missing),
      asset(cover.uri, kind: PublicationAssetKind.importedSource),
      asset(cover.uri, kind: PublicationAssetKind.coverImage),
    ]);
    await expectLater(
      exporter.prepare(publication, [], PublicationExportKind.book),
      throwsA(isA<FileSystemException>()),
    );
    await expectLater(
      exporter.resolveForReveal(publication, []),
      throwsA(isA<FileSystemException>()),
    );
    expect(await cache.list().toList(), isEmpty);
    expect(await cover.exists(), true);
    final malformed = await File('${root.path}/bad.md')
        .writeAsBytes([0x50, 0x4b, 3, 4, 0]);
    await expectLater(
      exporter.prepare(
        book([asset(malformed.uri)], format: PublicationFormat.markdown),
        [],
        PublicationExportKind.book,
      ),
      throwsA(anything),
    );
    expect(await cache.list().toList(), isEmpty);
  });
  test('selected or unknown shares retain their snapshot, later requests prune expired files without touching active or foreign directories', () async {
    final retained = await exporter.prepare(
      book([]),
      [],
      PublicationExportKind.metadata,
    );
    await retained.release(retain: true);
    final active = await exporter.prepare(
      book([]),
      [],
      PublicationExportKind.metadata,
    );
    final foreign = await Directory('${cache.path}/other').create();
    await File('${foreign.path}/created.txt')
        .writeAsString(now.toIso8601String());
    now = now.add(const Duration(days: 8));
    final next = await exporter.prepare(
      book([]),
      [],
      PublicationExportKind.metadata,
    );
    expect(await File.fromUri(retained.location).exists(), false);
    expect(await File.fromUri(active.location).exists(), true);
    expect(await foreign.exists(), true);
    await active.release();
    await next.release();
  });
}
