import '../../support/drop_publication_version_tables.dart';

import 'package:fbooks/data/persistence/drift_reading_annotation_repository.dart';
import 'package:fbooks/domain/reading/reading_annotation.dart';
import 'package:fbooks/data/persistence/drift_publication_repository.dart';
import 'package:fbooks/data/persistence/drift_publication_metadata_repository.dart';
import 'package:fbooks/domain/publication/publication_metadata.dart';
import 'package:fbooks/data/audio/shared_preferences_media_overlay_progress.dart';
import 'package:fbooks/domain/audio/media_overlay.dart';
import 'package:fbooks/data/audio/drift_audio_track_repository.dart';
import 'package:fbooks/domain/audio/audio_playback.dart';
import 'package:fbooks/data/preferences/shared_preferences_page_reading_override_repository.dart';
import 'package:fbooks/domain/reading/comic_reading_preferences.dart';
import 'package:fbooks/domain/reading/pdf_reading_preferences.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:crypto/crypto.dart';
import 'package:drift/native.dart';
import 'package:fbooks/data/backup/local_library_backup.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/minimal_font_fixture.dart';
import '../../support/mobi_fixture.dart';

import 'package:fbooks/data/reader/mobi_flow_book.dart';
import 'package:fbooks/data/reader/fb2_flow_book.dart';
import 'package:fbooks/data/reader/local_document_bundle.dart';
import 'package:fbooks/data/import/web_article.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/persistence/reading_locator_codec.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:image/image.dart' as image;

import '../../support/fb2_fixture.dart';
import '../../support/peer_database.dart';

class FailingPreferences implements SharedPreferences {
  FailingPreferences(this.delegate);
  final SharedPreferences delegate;
  bool fail = true;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
  @override
  Future<void> reload() => delegate.reload();
  @override
  bool containsKey(String key) => delegate.containsKey(key);
  @override
  Set<String> getKeys() => delegate.getKeys();
  @override
  Object? get(String key) => delegate.get(key);
  @override
  Future<bool> setString(String key, String value) async =>
      fail ? false : delegate.setString(key, value);
}

Future<void> seed(LocalDatabase db, File book, {String id = 'book'}) async {
  await db.customStatement(
    "INSERT OR IGNORE INTO stored_library_sources (id,kind,name,endpoint,created_at) VALUES ('local','local','Local',NULL,0)",
  );
  await db.customStatement(
    'INSERT INTO stored_publications (id,source_id,title,format,created_at,updated_at) VALUES (?, ?, ?, ?, 0, 0)',
    [id, 'local', 'Book $id', 'text'],
  );
  await db.customStatement(
    'INSERT INTO stored_publication_assets VALUES (?, ?, ?, ?, NULL, 0)',
    ['$id-file', id, 'managedFile', book.uri.toString()],
  );
  await db.customStatement(
    'INSERT INTO stored_reading_progresses VALUES (?, ?, ?, ?, 0)',
    [id, 'text-offset', '0:24', .5],
  );
  await db.customStatement(
    'INSERT INTO stored_reading_bookmarks VALUES (?, ?, ?, ?, ?, 0)',
    ['$id-bookmark', id, 'A bookmark', 'text-offset', '0:24'],
  );
  await db.customStatement(
    'INSERT INTO stored_reading_annotations (id,publication_id,locator_type,locator_value,quote,color,note,created_at,updated_at) VALUES (?, ?, ?, ?, ?, ?, ?, 0, 0)',
    ['$id-note', id, 'text-offset', '0:24', '原文', 'pink', '笔记'],
  );
  await db.customStatement(
    "INSERT OR IGNORE INTO stored_book_collections (id,name,kind,created_at,updated_at) VALUES ('collection','Collection','custom',0,0)",
  );
  await db.customStatement(
    "INSERT INTO stored_collection_publications VALUES ('collection',?,0)",
    [id],
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  group('backup', _repositoryTests);
  test(
    'schema 9 upgrade retains user data and adds durable restore journal',
    () async {
      final directory = await Directory.systemTemp.createTemp('fbooks-v9-');
      addTearDown(() => directory.delete(recursive: true));
      final book = await File('${directory.path}/original.txt')
          .writeAsString('正文\nStable passage');
      final file = File('${directory.path}/v9.sqlite');
      final old = LocalDatabase.forTesting(NativeDatabase(file));
      await seed(old, book);
      await old.customStatement('DROP TABLE stored_reading_sessions');
      await old.customStatement('DROP TABLE stored_reading_statistics_states');
      await old.customStatement('DROP TABLE stored_backup_restores');
      await old.customStatement('DROP TABLE IF EXISTS stored_audio_tracks');
      await old.customStatement(
        'ALTER TABLE stored_publications DROP COLUMN metadata_json',
      );
      await old.customStatement(
        'ALTER TABLE stored_publications DROP COLUMN user_metadata_json',
      );
      await dropPublicationVersionTables(old);
      await old.customStatement(
        'ALTER TABLE stored_library_sources DROP COLUMN plugin_manifest',
      );
      await old.customStatement('PRAGMA user_version = 9');
      await old.customStatement(
        'ALTER TABLE stored_reading_annotations DROP COLUMN anchor_proof',
      );
      await old.close();
      final migrated = LocalDatabase.forTesting(NativeDatabase(file));
      try {
        expect(
          await migrated.select(migrated.storedPublications).get(),
          hasLength(1),
        );
        expect(
          await migrated.select(migrated.storedReadingAnnotations).get(),
          hasLength(1),
        );
        expect(
          await migrated.select(migrated.storedBackupRestores).get(),
          isEmpty,
        );
        expect(
          (await migrated.customSelect('PRAGMA user_version').getSingle())
              .data['user_version'],
          18,
        );
      } finally {
        await migrated.close();
      }
    },
  );
}

void _repositoryTests() {
  late Directory directory;
  late LocalDatabase source;
  late LocalDatabase target;
  late File book;
  late LocalLibraryBackup exporter;
  late LocalLibraryBackup importer;
  late SharedPreferences preferences;
  late Directory restored;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('fbooks-backup-test-');
    source = LocalDatabase.forTesting(NativeDatabase.memory());
    target = PeerDatabase.memory();
    book = await File('${directory.path}/original.txt')
        .writeAsString('正文\nStable passage');
    await seed(source, book);
    SharedPreferences.setMockInitialValues({
      'app.theme-mode': 'dark',
      'search.history': <String>['原文'],
      'secret-token': 'never export',
    });
    preferences = await SharedPreferences.getInstance();
    restored = Directory('${directory.path}/restored');
    exporter = LocalLibraryBackup(
      source,
      root: () async => Directory('${directory.path}/source'),
      temporary: () async => directory,
      preferences: () async => preferences,
    );
    importer = LocalLibraryBackup(
      target,
      root: () async => restored,
      temporary: () async => directory,
      preferences: () async => preferences,
    );
  });
  tearDown(() async {
    await source.close();
    await target.close();
    await directory.delete(recursive: true);
  });

  for (final legacy in [false, true]) {
    test(
      'annotation proof backup preserves opaque bytes and never invents legacy evidence legacy=$legacy',
      () async {
        const raw = ' {"version":99,"opaque":"原始证明"} ';
        await source.customStatement(
          'UPDATE stored_reading_annotations SET anchor_proof = ?',
          [raw],
        );
        var archiveUri = await exporter.create(includeBooks: true);
        if (legacy) {
          final archive = ZipDecoder().decodeBytes(
            await File.fromUri(archiveUri).readAsBytes(),
          );
          final header = archive.findFile('manifest.json')!;
          final manifest =
              jsonDecode(utf8.decode(header.content)) as Map<String, dynamic>;
          manifest['schema'] = 14;
          for (final row
              in manifest['tables']['stored_reading_annotations'] as List) {
            (row as Map).remove('anchorProof');
          }
          archive.removeFile(header);
          final bytes = utf8.encode(jsonEncode(manifest));
          archive.addFile(ArchiveFile('manifest.json', bytes.length, bytes));
          archiveUri = (await File(
            '${directory.path}/annotations-v14.zip',
          ).writeAsBytes(ZipEncoder().encode(archive))).uri;
        }
        final plan = await importer.inspect(archiveUri);
        await importer.restore(plan.id);
        final row = await target
            .select(target.storedReadingAnnotations)
            .getSingle();
        expect(row.anchorProof, legacy ? null : raw);
        expect(row.quote, '原文');
        expect(row.note, '笔记');
        expect(row.locatorType, 'text-offset');
        expect(row.locatorValue, '0:24');
      },
    );
  }

  test('backup restores one cross-chapter annotation with both source identities and one editable note', () async {
    await source.customStatement('DELETE FROM stored_reading_annotations');
    final time = DateTime.utc(2026, 11, 25);
    final annotation = ReadingAnnotation(
      id: 'one-multi',
      publicationId: 'book',
      locator: TextMultiChapterLocator([
        TextOffsetLocator(
          chapterIndex: 0,
          offset: 0,
          textRange: TextRange(
            chapterKey: 'a',
            revision: 'ra',
            start: 4,
            end: 8,
          ),
        ),
        TextOffsetLocator(
          chapterIndex: 1,
          offset: 0,
          textRange: TextRange(
            chapterKey: 'b',
            revision: 'rb',
            start: 0,
            end: 6,
          ),
        ),
      ]),
      quote: 'Next\nSecond',
      note: 'One note',
      color: AnnotationColor.blue,
      createdAt: time,
      updatedAt: time,
    );
    await DriftReadingAnnotationRepository(source).save(annotation);
    final archive = await exporter.create(includeBooks: true);
    final plan = await importer.inspect(archive);
    await importer.restore(plan.id);
    final restored = (await DriftReadingAnnotationRepository(
      target,
    ).list('book')).single;
    expect(restored.id, annotation.id);
    expect(restored.note, annotation.note);
    expect(restored.quote, annotation.quote);
    expect(restored.color, annotation.color);
    final locator = restored.locator as TextMultiChapterLocator;
    expect(
      locator.ranges.map(
        (r) => (
          r.chapterIndex,
          r.textRange!.chapterKey,
          r.textRange!.revision,
          r.textRange!.start,
          r.textRange!.end,
        ),
      ),
      [(0, 'a', 'ra', 4, 8), (1, 'b', 'rb', 0, 6)],
    );
  });

  test('metadata overrides round trip separately from source and can restore source after recovery', () async {
    final edits = PublicationMetadataOverrides(
      rating: 4,
      values: {
        PublicationMetadataField.title: 'My title',
        PublicationMetadataField.description: null,
        PublicationMetadataField.publisher: 'My publisher',
        PublicationMetadataField.publishedAt: DateTime(2024, 2, 29),
      },
    );
    await DriftPublicationMetadataRepository(source).save(
      publicationId: 'book',
      expected: const PublicationMetadataOverrides.empty(),
      updated: edits,
    );
    final zip = await exporter.create(includeBooks: true);
    final plan = await importer.inspect(zip);
    await importer.restore(plan.id);
    var restored = (await DriftPublicationRepository(target).findById('book'))!;
    expect(restored.title, 'My title');
    expect(restored.rating, 4);
    expect(restored.publisher, 'My publisher');
    expect(restored.publishedAt, DateTime(2024, 2, 29));
    expect(restored.withoutMetadataOverrides().title, 'Book book');
    await DriftPublicationMetadataRepository(target).save(
      publicationId: 'book',
      expected: restored.userMetadata,
      updated: const PublicationMetadataOverrides.empty(),
    );
    restored = (await DriftPublicationRepository(target).findById('book'))!;
    expect(restored.title, 'Book book');
    expect(restored.rating, isNull);
  });

  test('v13 backup without metadata columns restores source and invalid ratings are rejected before merge', () async {
    final archive = ZipDecoder().decodeBytes(
      await File.fromUri(await exporter.create(includeBooks: true))
          .readAsBytes(),
    );
    final header = archive.findFile('manifest.json')!;
    final manifest =
        jsonDecode(utf8.decode(header.content)) as Map<String, dynamic>;
    manifest['schema'] = 13;
    for (final row in manifest['tables']['stored_publications'] as List) {
      (row as Map).remove('metadataJson');
      row.remove('userMetadataJson');
    }
    archive.removeFile(header);
    var bytes = utf8.encode(jsonEncode(manifest));
    archive.addFile(ArchiveFile('manifest.json', bytes.length, bytes));
    final legacy = await File('${directory.path}/metadata-v13.zip')
        .writeAsBytes(ZipEncoder().encode(archive));
    final plan = await importer.inspect(legacy.uri);
    await importer.restore(plan.id);
    final result = (await DriftPublicationRepository(target).findById('book'))!;
    expect(result.title, 'Book book');
    expect(result.rating, isNull);
    expect(result.userMetadata.values, isEmpty);
    final oldHeader = archive.findFile('manifest.json')!;
    archive.removeFile(oldHeader);
    manifest['schema'] = 14;
    for (final row in manifest['tables']['stored_publications'] as List) {
      row['metadataJson'] = '{}';
      row['userMetadataJson'] = '{"rating":6}';
    }
    bytes = utf8.encode(jsonEncode(manifest));
    archive.addFile(ArchiveFile('manifest.json', bytes.length, bytes));
    final invalid = await File('${directory.path}/metadata-invalid.zip')
        .writeAsBytes(ZipEncoder().encode(archive));
    await expectLater(importer.inspect(invalid.uri), throwsFormatException);
    expect(
      (await DriftPublicationRepository(target).listPublications()),
      hasLength(1),
    );
    archive.clear();
  });

  Future<AudioTrack> seedAudio(LocalDatabase db, String name) async {
    final file = await File('${directory.path}/$name.mp3')
        .writeAsString('audio-$name');
    final track = AudioTrack(
      id: name,
      publicationId: 'book',
      title: name,
      location: file.uri,
      sourceLocation: file.uri,
      revision: sha256.convert(await file.readAsBytes()).toString(),
      duration: const Duration(seconds: 60),
    );
    final repository = DriftAudioTrackRepository(db);
    await repository.add([track]);
    await repository.saveProgress(
      name,
      revision: track.revision,
      position: const Duration(seconds: 14),
      duration: track.duration,
      rate: 1.5,
    );
    return track;
  }

  test('Media Overlay checkpoint survives ZIP settings restore', () async {
    final progress = SharedPreferencesMediaOverlayProgress();
    await progress.save(
      MediaOverlayCheckpoint(
        publicationId: 'book',
        revision: List.filled(64, 'a').join(),
        cueIndex: 2,
        position: const Duration(seconds: 14),
        rate: 1.25,
        follow: false,
      ),
    );
    final archive = await exporter.create(includeBooks: true);
    await preferences.remove(SharedPreferencesMediaOverlayProgress.key);
    final plan = await importer.inspect(archive);
    await importer.restore(plan.id);
    final restored = (await progress.load())!;
    expect(restored.position, const Duration(seconds: 14));
    expect(restored.cueIndex, 2);
    expect(restored.rate, 1.25);
    expect(restored.follow, false);
  });

  test(
    'paired audio bytes and independent clock survive backup restore',
    () async {
      final original = await seedAudio(source, 'audio-first');
      final plan = await importer.inspect(
        await exporter.create(includeBooks: true),
      );
      await importer.restore(plan.id);
      final track = (await DriftAudioTrackRepository(target).list('book'))
          .single;
      expect(track.position, const Duration(seconds: 14));
      expect(track.rate, 1.5);
      expect(track.revision, original.revision);
      expect(track.location, isNot(original.location));
      expect(
        await File.fromUri(track.location!).readAsString(),
        'audio-audio-first',
      );
      expect(
        (await target.select(target.storedReadingProgresses).getSingle())
            .locatorValue,
        '0:24',
      );
    },
  );

  test(
    'metadata audio restore retains clock and source hint for repair',
    () async {
      final original = await seedAudio(source, 'audio-metadata');
      final plan = await importer.inspect(
        await exporter.create(includeBooks: false),
      );
      await importer.restore(plan.id);
      final track = (await DriftAudioTrackRepository(target).list('book'))
          .single;
      expect(track.position, const Duration(seconds: 14));
      expect(track.sourceLocation, original.sourceLocation);
      expect(await File.fromUri(track.location!).exists(), false);
    },
  );

  test(
    'restore keeps locally paired audio when the publication already exists',
    () async {
      await seedAudio(source, 'audio-exported');
      await seed(target, book);
      await seedAudio(target, 'audio-local');
      final plan = await importer.inspect(
        await exporter.create(includeBooks: true),
      );
      await importer.restore(plan.id);
      expect(
        (await DriftAudioTrackRepository(target).list('book'))
            .map((track) => track.id),
        ['audio-local'],
      );
    },
  );

  test(
    'schema 12 paired audio backup restores with explicit asset identities',
    () async {
      final original = await seedAudio(source, 'legacy-audio');
      final archive = ZipDecoder().decodeBytes(
        await File.fromUri(await exporter.create(includeBooks: true))
            .readAsBytes(),
      );
      final header = archive.findFile('manifest.json')!;
      final manifest =
          jsonDecode(utf8.decode(header.content)) as Map<String, dynamic>;
      manifest['schema'] = 12;
      for (final row in (manifest['tables']['stored_audio_tracks'] as List)) {
        (row as Map).remove('assetId');
      }
      archive.removeFile(header);
      final bytes = utf8.encode(jsonEncode(manifest));
      archive.addFile(ArchiveFile('manifest.json', bytes.length, bytes));
      final legacy = await File('${directory.path}/legacy-v12.zip')
          .writeAsBytes(ZipEncoder().encode(archive));
      final plan = await importer.inspect(legacy.uri);
      await importer.restore(plan.id);
      final track = (await DriftAudioTrackRepository(target).list('book'))
          .single;
      expect(track.assetId, original.id);
      expect(track.position, const Duration(seconds: 14));
      expect(track.rate, 1.5);
    },
  );

  test(
    'standalone primary audio asset and clock survive ZIP round trip',
    () async {
      await source.customStatement(
        "UPDATE stored_publications SET format='audio' WHERE id='book'",
      );
      final tracks = DriftAudioTrackRepository(source);
      final revision = sha256.convert(await book.readAsBytes()).toString();
      final primary = await tracks.attachPrimary(
        AudioTrack(
          id: 'primary-audio',
          assetId: 'book-file',
          publicationId: 'book',
          title: 'Audio book',
          location: book.uri,
          revision: revision,
          duration: const Duration(seconds: 60),
          isPrimary: true,
        ),
      );
      await tracks.saveProgress(
        primary.id,
        revision: revision,
        position: const Duration(seconds: 17),
        duration: primary.duration,
        rate: 1.5,
      );
      final plan = await importer.inspect(
        await exporter.create(includeBooks: true),
      );
      await importer.restore(plan.id);
      final restored = (await DriftAudioTrackRepository(target)
          .find(primary.id))!;
      expect(restored.assetId, 'book-file');
      expect(restored.isPrimary, true);
      expect(restored.position, const Duration(seconds: 17));
      expect(
        await File.fromUri(restored.location!).readAsBytes(),
        await book.readAsBytes(),
      );
      expect(
        (await target.select(target.storedPublications).getSingle()).format,
        'audio',
      );
    },
  );

  test('schema 11 backup restores with an empty audio track table', () async {
    final archive = ZipDecoder().decodeBytes(
      await File.fromUri(await exporter.create(includeBooks: true))
          .readAsBytes(),
    );
    final header = archive.findFile('manifest.json')!;
    final manifest =
        jsonDecode(utf8.decode(header.content)) as Map<String, dynamic>;
    manifest['schema'] = 11;
    (manifest['tables'] as Map).remove('stored_audio_tracks');
    archive.removeFile(header);
    final bytes = utf8.encode(jsonEncode(manifest));
    archive.addFile(ArchiveFile('manifest.json', bytes.length, bytes));
    final legacy = await File('${directory.path}/legacy-v11.zip')
        .writeAsBytes(ZipEncoder().encode(archive));
    final plan = await importer.inspect(legacy.uri);
    await importer.restore(plan.id);
    expect(await target.select(target.storedPublications).get(), hasLength(1));
    expect(await target.select(target.storedAudioTracks).get(), isEmpty);
  });

  Future<void> clearPreferences() async => preferences.clear();
  Future<File> restoredFile(String id) async {
    final asset = await (target.select(
      target.storedPublicationAssets,
    )..where((row) => row.id.equals('$id-file'))).getSingle();
    return File.fromUri(Uri.parse(asset.location));
  }

  test(
    'MOBI files and format survive backup restore and remain readable',
    () async {
      final bytes = mobiFixture();
      await book.writeAsBytes(bytes);
      await source.customStatement(
        "UPDATE stored_publications SET format = 'mobi'",
      );
      final archive = await exporter.create(includeBooks: true);
      final plan = await importer.inspect(archive);
      await importer.restore(plan.id);
      final publication = await target
          .select(target.storedPublications)
          .getSingle();
      expect(publication.format, 'mobi');
      final file = await restoredFile('book');
      expect(await file.readAsBytes(), bytes);
      final restoredBook = await MobiFlowBook.open(file.path);
      expect(
        (await restoredBook.chapter(0)).text,
        contains('第二段 😀 stable text.'),
      );
    },
  );

  test('FB2 format and embedded resources survive backup restore', () async {
    final bytes = fb2Fixture();
    await book.writeAsBytes(bytes);
    await source.customStatement(
      "UPDATE stored_publications SET format = 'fb2'",
    );
    final plan = await importer.inspect(
      await exporter.create(includeBooks: true),
    );
    await importer.restore(plan.id);
    expect(
      (await target.select(target.storedPublications).getSingle()).format,
      'fb2',
    );
    final restored = await restoredFile('book');
    expect(await restored.readAsBytes(), bytes);
    final content = await (await openFb2FlowBook(restored.path)).chapter(1);
    expect(
      content.blocks.any((block) => block.imageBytes?.isNotEmpty == true),
      true,
    );
    expect(content.text, contains('中文 😀 Привет'));
  });

  test('multi-page PDF annotation ranges survive backup restore', () async {
    final stored = ReadingLocatorCodec.encode(
      PdfPageLocator(
        2,
        textRanges: [
          PdfTextRange(pageNumber: 2, revision: 'pdf-page2', start: 3, end: 12),
          PdfTextRange(pageNumber: 3, revision: 'pdf-page3', start: 0, end: 8),
        ],
      ),
    );
    await source.customStatement(
      'UPDATE stored_reading_annotations SET locator_type = ?, locator_value = ?',
      [stored.type, stored.value],
    );
    final plan = await importer.inspect(
      await exporter.create(includeBooks: true),
    );
    await importer.restore(plan.id);
    final row =
        (await target.select(target.storedReadingAnnotations).get()).single;
    final locator = ReadingLocatorCodec.decode(
      type: row.locatorType,
      value: row.locatorValue,
    ) as PdfPageLocator;
    expect(locator.textRanges.map((r) => r.pageNumber), [2, 3]);
    expect(locator.textRanges.first.revision, 'pdf-page2');
    expect(locator.textRanges.last.end, 8);
  });

  test('clipped HTML, image resources and stable annotation ranges survive backup restore', () async {
    final text = List.filled(8, 'Article passage. 中文剪藏备份恢复。').join();
    final url = Uri.parse('https://example.org/article');
    final folder = await Directory('${directory.path}/article').create();
    final article = extractWebArticle(
      utf8.encode(
        '<title>网页文章</title><article><p>$text</p><img src="photo.png"></article>',
      ),
      url,
    );
    article.images.values.single.single.attributes['src'] = 'image.png';
    await File('${folder.path}/image.png')
        .writeAsBytes(image.encodePng(image.Image(width: 8, height: 6)));
    final entry = await File('${folder.path}/article.html')
        .writeAsString(article.document.outerHtml);
    final bundle = await createLocalDocumentBundle(
      rootPath: folder.path,
      entryPath: entry.path,
      temporaryPath: '${directory.path}/staging',
    );
    await book.writeAsBytes(await File(bundle).readAsBytes());
    final original = await openLocalDocumentBundle(
      book.path,
      isMarkdown: false,
    );
    final index = FlowTextIndex(await original.chapter(0));
    final locator = TextOffsetLocator(
      chapterIndex: 0,
      offset: 0,
      textRange: index.range(5, 20),
    );
    final stored = ReadingLocatorCodec.encode(locator);
    await source.customStatement(
      "UPDATE stored_publications SET format = 'html'",
    );
    await source.customStatement(
      'UPDATE stored_reading_annotations SET locator_type = ?, locator_value = ?, quote = ?',
      [stored.type, stored.value, index.textFor(locator.textRange!)],
    );
    await source.customStatement(
      'INSERT INTO stored_publication_assets VALUES (?, ?, ?, ?, NULL, 0)',
      ['web-source', 'book', 'remoteAcquisition', url.toString()],
    );
    final plan = await importer.inspect(
      await exporter.create(includeBooks: true),
    );
    await folder.delete(recursive: true);
    await book.delete();
    await importer.restore(plan.id);
    final restoredBook = await openLocalDocumentBundle(
      (await restoredFile('book')).path,
      isMarkdown: false,
    );
    final chapter = await restoredBook.chapter(0);
    expect(chapter.text, contains(text));
    expect(
      chapter.blocks.any((block) => block.imageBytes?.isNotEmpty == true),
      true,
    );
    final note = await target
        .select(target.storedReadingAnnotations)
        .getSingle();
    final restoredLocator = ReadingLocatorCodec.decode(
      type: note.locatorType,
      value: note.locatorValue,
    ) as TextOffsetLocator;
    expect(
      FlowTextIndex(chapter).validate(restoredLocator.textRange!),
      TextRangeStatus.resolved,
    );
    expect(
      FlowTextIndex(chapter).textFor(restoredLocator.textRange!),
      note.quote,
    );
    expect(
      (await target.select(target.storedPublicationAssets).get()).any(
        (asset) => asset.location == url.toString(),
      ),
      true,
    );
  });

  test(
    'round trip retains library tables, files, fonts and book preferences',
    () async {
      await preferences.setString(
        'comic-book-preferences.book',
        encodeComicBookPreferences(
          const ComicReadingPreferences(doublePage: true),
        ),
      );
      await preferences.setString(
        'pdf-book-preferences.book',
        encodePdfBookPreferences(
          const PdfReadingPreferences(invertColors: true),
        ),
      );
      final bytes = containerFont();
      final digest = sha256.convert(bytes).toString();
      final fontRoot = Directory('${directory.path}/source/fonts/$digest');
      await fontRoot.create(recursive: true);
      await File('${fontRoot.path}/font.bin').writeAsBytes(bytes);
      await File('${fontRoot.path}/name.json')
          .writeAsString(jsonEncode('Test font'));
      final archive = await exporter.create(includeBooks: true);
      await clearPreferences();
      final plan = await importer.inspect(archive);
      expect(plan.summary.publications, 1);
      expect(plan.summary.bookmarks, 1);
      expect(plan.summary.annotations, 1);
      expect(plan.summary.files, 2);
      final result = await importer.restore(plan.id);
      expect(result.addedBooks, 1);
      expect(result.settingsPending, false);
      expect(
        decodeComicBookPreferences(
          preferences.getString('comic-book-preferences.book')!,
        ).doublePage,
        true,
      );
      expect(
        decodePdfBookPreferences(
          preferences.getString('pdf-book-preferences.book')!,
        ).invertColors,
        true,
      );
      expect(
        (await target.select(target.storedPublications).get()).single.title,
        'Book book',
      );
      expect(
        (await target.select(target.storedReadingProgresses).get())
            .single
            .progression,
        .5,
      );
      expect(
        (await target.select(target.storedReadingBookmarks).get()).single.name,
        'A bookmark',
      );
      expect(
        (await target.select(target.storedReadingAnnotations).get())
            .single
            .note,
        '笔记',
      );
      expect(
        await target.select(target.storedCollectionPublications).get(),
        hasLength(1),
      );
      final file = await restoredFile('book');
      expect(file.uri, isNot(book.uri));
      expect(await file.readAsBytes(), await book.readAsBytes());
      expect(
        await File('${restored.path}/fonts/$digest/font.bin').readAsBytes(),
        bytes,
      );
      expect(preferences.getString('app.theme-mode'), 'dark');
      expect(preferences.getStringList('search.history'), ['原文']);
      expect(preferences.containsKey('secret-token'), false);
      expect(await target.select(target.storedBackupRestores).get(), isEmpty);
      await importer.recover();
      expect(await file.exists(), true);
      await exporter.discardExport(archive);
      expect(await File.fromUri(archive).exists(), false);
    },
  );

  test('statistics restore uses the target clear generation', () async {
    await source.customStatement(
      "INSERT INTO stored_reading_sessions VALUES ('stats','book',0,0,5,5000,1,0,10)",
    );
    await target.customStatement(
      'INSERT INTO stored_reading_statistics_states VALUES (0,3)',
    );
    final plan = await importer.inspect(
      await exporter.create(includeBooks: true),
    );
    await importer.restore(plan.id);
    final record =
        (await target.select(target.storedReadingSessions).get()).single;
    expect(record.generation, 3);
    expect(record.durationMs, 5000);
    expect(record.pagesRead, 1);
  });
  test('schema 10 ZIP remains restorable after adding statistics', () async {
    final uri = await exporter.create(includeBooks: true);
    final archive = ZipDecoder().decodeBytes(
      await File.fromUri(uri).readAsBytes(),
    );
    final header = archive.findFile('manifest.json')!;
    final manifest =
        jsonDecode(utf8.decode(header.content)) as Map<String, dynamic>;
    manifest['schema'] = 10;
    (manifest['tables'] as Map).remove('stored_reading_sessions');
    (manifest['tables'] as Map).remove('stored_audio_tracks');
    archive.removeFile(header);
    final bytes = utf8.encode(jsonEncode(manifest));
    archive.addFile(ArchiveFile('manifest.json', bytes.length, bytes));
    final legacy = await File('${directory.path}/legacy-v10.zip')
        .writeAsBytes(ZipEncoder().encode(archive));
    final plan = await importer.inspect(legacy.uri);
    await importer.restore(plan.id);
    expect(await target.select(target.storedPublications).get(), hasLength(1));
    expect(await target.select(target.storedReadingSessions).get(), isEmpty);
  });

  test(
    'metadata-only restore keeps repair hint and never reuses original file',
    () async {
      final plan = await importer.inspect(
        await exporter.create(includeBooks: false),
      );
      expect(plan.summary.missingFiles, 1);
      await importer.restore(plan.id);
      expect(await (await restoredFile('book')).exists(), false);
      final hints = await (target.select(
        target.storedPublicationAssets,
      )..where((row) => row.kind.equals('importedSource'))).get();
      expect(hints.single.location, book.uri.toString());
      expect(await book.exists(), true);
    },
  );

  test(
    'deduplicated ZIP restores independent files for each publication',
    () async {
      await seed(source, book, id: 'second');
      final plan = await importer.inspect(
        await exporter.create(includeBooks: true),
      );
      expect(plan.summary.files, 1);
      await importer.restore(plan.id);
      final first = await restoredFile('book');
      final second = await restoredFile('second');
      expect(first.path, isNot(second.path));
      await first.delete();
      expect(await second.readAsString(), await book.readAsString());
    },
  );

  test(
    'conflicts retain local records and remap source identity idempotently',
    () async {
      await seed(target, book);
      await target.customStatement(
        "UPDATE stored_publications SET title = 'Local title'",
      );
      await target.customStatement(
        "UPDATE stored_library_sources SET kind = 'opds', endpoint = 'https://local.invalid'",
      );
      await seed(source, book, id: 'second');
      final archive = await exporter.create(includeBooks: true);
      for (var i = 0; i < 2; i++) {
        final plan = await importer.inspect(archive);
        final result = await importer.restore(plan.id);
        expect(result.keptBooks, i == 0 ? 1 : 2);
      }
      final books = await target.select(target.storedPublications).get();
      expect(books.singleWhere((row) => row.id == 'book').title, 'Local title');
      expect(
        books.singleWhere((row) => row.id == 'second').sourceId,
        startsWith('restored-'),
      );
      expect(
        await target.select(target.storedLibrarySources).get(),
        hasLength(2),
      );
      expect(
        await target.select(target.storedPublicationAssets).get(),
        hasLength(3),
      );
    },
  );

  test(
    'database failure rolls back all records and the plan remains retryable',
    () async {
      final plan = await importer.inspect(
        await exporter.create(includeBooks: true),
      );
      await target.customStatement(
        "CREATE TRIGGER fail_notes BEFORE INSERT ON stored_reading_annotations BEGIN SELECT RAISE(ABORT,'disk failure'); END",
      );
      await expectLater(importer.restore(plan.id), throwsA(anything));
      expect(await target.select(target.storedLibrarySources).get(), isEmpty);
      expect(await target.select(target.storedPublications).get(), isEmpty);
      expect(await target.select(target.storedBackupRestores).get(), isEmpty);
      await target.customStatement('DROP TRIGGER fail_notes');
      expect((await importer.restore(plan.id)).addedBooks, 1);
    },
  );

  test(
    'settings failure leaves durable work and fresh service recovers it',
    () async {
      final archive = await exporter.create(includeBooks: true);
      await clearPreferences();
      final failing = FailingPreferences(preferences);
      final service = LocalLibraryBackup(
        target,
        root: () async => restored,
        preferences: () async => failing,
      );
      final plan = await service.inspect(archive);
      final result = await service.restore(plan.id);
      expect(result.settingsPending, true);
      expect(
        await target.select(target.storedPublications).get(),
        hasLength(1),
      );
      expect(
        await target.select(target.storedBackupRestores).get(),
        hasLength(1),
      );
      await importer.recover();
      expect(preferences.getString('app.theme-mode'), 'dark');
      expect(await target.select(target.storedBackupRestores).get(), isEmpty);
    },
  );

  test(
    'prepared copy tampering is rejected before any database write',
    () async {
      final plan = await importer.inspect(
        await exporter.create(includeBooks: true),
      );
      final files = await restored
          .list(recursive: true)
          .where(
            (entity) =>
                entity is File && entity.uri.pathSegments.contains('library'),
          )
          .toList();
      await (files.single as File).writeAsString('tampered');
      await expectLater(importer.restore(plan.id), throwsFormatException);
      expect(await target.select(target.storedPublications).get(), isEmpty);
      await importer.discardPlan(plan.id);
      expect(
        await Directory('${restored.path}/backup-restores/${plan.id}').exists(),
        false,
      );
    },
  );

  test(
    'cancel and process recovery remove orphan files but retain preview plans',
    () async {
      final plan = await importer.inspect(
        await exporter.create(includeBooks: true),
      );
      await importer.recover();
      final root = Directory('${restored.path}/backup-restores/${plan.id}');
      expect(await root.exists(), true);
      final newService = LocalLibraryBackup(
        target,
        root: () async => restored,
        preferences: () async => preferences,
      );
      await newService.recover();
      expect(await root.exists(), false);
    },
  );

  test(
    'concurrent operations are rejected during an active operation',
    () async {
      final gate = Completer<Directory>();
      final service = LocalLibraryBackup(target, root: () => gate.future);
      final running = service.recover();
      await expectLater(service.discardPlan('anything'), throwsStateError);
      gate.complete(restored);
      await running;
    },
  );

  test('duplicate ZIP directory entries are rejected', () async {
    final stream = OutputMemoryStream();
    final encoder = ZipEncoder()..startEncode(stream);
    encoder.add(ArchiveFile('manifest.json', 2, utf8.encode('{}')));
    encoder.add(ArchiveFile('manifest.json', 2, utf8.encode('{}')));
    encoder.endEncode();
    final file = await File('${directory.path}/duplicate.zip')
        .writeAsBytes(stream.getBytes());
    await expectLater(importer.inspect(file.uri), throwsFormatException);
    expect(await target.select(target.storedPublications).get(), isEmpty);
  });

  for (final corruption in [
    'version',
    'checksum',
    'reference',
    'preference',
    'path',
    'link',
  ]) {
    test(
      'invalid $corruption archive fails without changing the library',
      () async {
        final uri = await exporter.create(includeBooks: true);
        final archive = ZipDecoder().decodeBytes(
          await File.fromUri(uri).readAsBytes(),
        );
        final manifest = jsonDecode(
          utf8.decode(archive.findFile('manifest.json')!.content),
        ) as Map<String, dynamic>;
        switch (corruption) {
          case 'version':
            manifest['version'] = 999;
          case 'checksum':
            final file = archive.files.firstWhere(
              (file) => file.name.startsWith('files/'),
            );
            archive.removeFile(file);
            archive.addFile(
              ArchiveFile(file.name, file.size, List<int>.filled(file.size, 0)),
            );
          case 'reference':
            (manifest['tables']['stored_publications'] as List)
                    .first['sourceId'] =
                'absent';
          case 'preference':
            manifest['settings']['secret-token'] = 'bad';
          case 'path':
            archive.addFile(ArchiveFile('../escape.txt', 1, [1]));
          case 'link':
            final link = ArchiveFile('evil', 1, [1])
              ..symbolicLink = '/tmp/escape';
            archive.addFile(link);
        }
        archive.removeFile(archive.findFile('manifest.json')!);
        final content = utf8.encode(jsonEncode(manifest));
        archive.addFile(ArchiveFile('manifest.json', content.length, content));
        final bad = await File('${directory.path}/bad.zip')
            .writeAsBytes(ZipEncoder().encode(archive));
        await expectLater(importer.inspect(bad.uri), throwsA(anything));
        expect(await target.select(target.storedPublications).get(), isEmpty);
      },
    );
  }
}
