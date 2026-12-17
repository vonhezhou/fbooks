import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:drift/native.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/application/remote_files/remote_file_source.dart';
import 'package:fbooks/application/webdav/epub_progress_sync.dart';
import 'package:fbooks/application/webdav/page_progress.dart';
import 'package:fbooks/data/persistence/drift_publication_repository.dart';
import 'package:fbooks/data/persistence/drift_reading_progress_repository.dart';
import 'package:fbooks/data/persistence/epub_progress_store.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/data/preferences/shared_preferences_comic_archive_file_name_encoding_repository.dart';
import 'package:fbooks/data/reader/archive_comic_reader_session.dart';
import 'package:fbooks/data/reader/local_flow_reading_session.dart';
import 'package:fbooks/data/webdav/local_progress_pages.dart';
import 'package:fbooks/data/webdav/webdav_progress.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/reading/annotation_anchor_proof.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/reading_progress.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final target = ProgressTarget(
    'https://example.invalid/sync/',
    RemoteFileLogin('reader', 'test'),
  );
  final source = AnnotationSourceIdentity(
    scope: 'original-file',
    sha256: 'a' * 64,
  );
  test('PDF refuses selections, wrong page counts and different originals', () {
    final pages = ProgressPages.pdf(source, 4);
    expect(
      () => pages.local(
        PdfPageLocator(
          1,
          textRanges: [
            PdfTextRange(pageNumber: 1, revision: 'r', start: 1, end: 3),
          ],
        ),
      ),
      throwsA(ProgressFailure.unsupported),
    );
    for (final other in [
      ProgressPages.pdf(source, 5),
      ProgressPages.pdf(
        AnnotationSourceIdentity(scope: 'original-file', sha256: 'b' * 64),
        4,
      ),
    ]) {
      expect(
        () => pages.resolve(other.point(2)),
        throwsA(ProgressFailure.invalid),
      );
    }
    final json = jsonDecode(encodeProgressPoint(pages.point(2))) as Map;
    expect(
      () => decodeProgressPoint(jsonEncode({...json, 'textRanges': []})),
      throwsA(ProgressFailure.invalid),
    );
  });

  for (final (format, ext) in [
    (PublicationFormat.text, 'txt'),
    (PublicationFormat.comicArchive, 'cbz'),
    (PublicationFormat.pdf, 'pdf'),
  ]) {
    test(
      '$ext round trip uses its own file, locator and verified original',
      () async {
        SharedPreferences.setMockInitialValues({});
        final tmp = await Directory.systemTemp.createTemp('progress-');
        addTearDown(() => tmp.delete(recursive: true));
        final file = File('${tmp.path}/private.$ext');
        if (ext == 'cbz') {
          final archive = Archive();
          for (final i in [10, 2, 1]) {
            archive.addFile(ArchiveFile('page$i.png', 2, [i, 0]));
          }
          await file.writeAsBytes(ZipEncoder().encode(archive));
        } else if (ext == 'txt') {
          await file.writeAsString('Test local text position.');
        }
        final db = LocalDatabase.forTesting(NativeDatabase.memory());
        addTearDown(db.close);
        final progress = DriftReadingProgressRepository(db);
        Publication book(String id) => Publication(
          id: id,
          title: 'Private',
          format: format,
          source: const LibrarySource(
            id: 'local',
            kind: LibrarySourceKind.local,
            name: 'Local',
          ),
          assets: [
            PublicationAsset(
              id: 'asset-$id',
              publicationId: id,
              kind: PublicationAssetKind.localFile,
              location: file.uri,
            ),
          ],
        );
        final a = book('a');
        expect(
          canSyncProgress(
            a.withAssets([
              PublicationAsset(
                id: 'direct',
                publicationId: 'a',
                kind: PublicationAssetKind.remoteContent,
                location: Uri.parse('https://example.invalid/direct'),
              ),
            ]),
          ),
          isFalse,
        );
        for (final b in [a, book('b')]) {
          await DriftPublicationRepository(db).save(b);
        }
        final cancel = MansouImportCancellation();
        final flow = LocalFlowReadingSessionFactory();
        final pages = LocalProgressPages(
          ArchiveComicReaderSessionFactory(
            SharedPreferencesComicArchiveFileNameEncodingRepository(),
          ),
        );
        Future<ProgressPages> load(
          Publication b,
          MansouImportCancellation c,
        ) async =>
            ext == 'pdf' ? ProgressPages.pdf(source, 3) : pages.load(b, c);
        final ReadingLocator original;
        if (ext == 'txt') {
          final session = await flow.open(a);
          final index = FlowTextIndex(await session.loadChapter(0));
          await session.close();
          original = TextOffsetLocator(
            chapterIndex: 0,
            offset: 0,
            chapterId: index.chapterKey,
            textRange: index.range(5, 5),
          );
        } else {
          final doc = await load(a, cancel);
          original = doc.resolve(doc.point(2));
        }
        await progress.save(
          ReadingProgress(
            publicationId: 'a',
            locator: original,
            updatedAt: DateTime.now(),
          ),
        );
        String? body;
        final remote = WebdavProgress(
          MockClient((r) async {
            expect(r.url.path, startsWith('/sync/fbooks-$ext-v1-'));
            if (r.method == 'PUT') {
              expect(r.headers['If-None-Match'], '*');
              body = r.body;
              expect(jsonDecode(body!)['format'], ext);
              expect(body, isNot(contains('private')));
              return http.Response('', 201);
            }
            return body == null
                ? http.Response('', 404)
                : http.Response(body!, 200, headers: {'etag': '"v1"'});
          }),
        );
        final sync = EpubProgressSync(
          EpubProgressStore(db, (_) => false),
          remote,
          flow,
          loadPages: load,
        );
        Future<void> apply(String id, ProgressAction action) async {
          final v = await sync.inspect(id, target, cancel);
          expect(v.action, action);
          await sync.apply(id, target, cancel, v, action);
        }

        await apply('a', ProgressAction.upload);
        final correct = body!;
        if (ext == 'cbz') {
          for (final field in ['order', 'fingerprint']) {
            body = jsonEncode({
              ...jsonDecode(correct) as Map,
              field: 'different',
            });
            await expectLater(
              sync.inspect('b', target, cancel),
              throwsA(ProgressFailure.invalid),
            );
            expect(await progress.load('b'), isNull);
          }
        }
        body = jsonEncode({...jsonDecode(correct) as Map, 'format': 'epub'});
        await expectLater(
          sync.inspect('b', target, cancel),
          throwsA(ProgressFailure.invalid),
        );
        body = correct;
        await apply('b', ProgressAction.download);
        final result = (await progress.load('b'))!.locator;
        if (original is ComicPageLocator) {
          expect((result as ComicPageLocator).pageIndex, 1);
          expect(result.documentRevision, original.documentRevision);
          expect(result.pageFingerprint, original.pageFingerprint);
        } else if (original is PdfPageLocator) {
          expect((result as PdfPageLocator).pageNumber, 2);
        } else {
          expect((result as TextOffsetLocator).textRange!.start, 5);
        }
        expect(
          (await sync.inspect('b', target, cancel)).action,
          ProgressAction.equal,
        );
      },
    );
  }
}
