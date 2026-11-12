import 'dart:typed_data';

import 'package:fbooks/application/library/publication_cover_store.dart';
import 'package:fbooks/application/library/library_publication_remover.dart';
import 'package:fbooks/application/library/publication_format_inspector.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/mansou/mansou_download_importer.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/mansou_fakes.dart';

void main() {
  final source = LibrarySource(
    id: 'server',
    kind: LibrarySourceKind.mansou,
    name: 'Mansou',
    endpoint: Uri.parse('https://server.example/'),
  );
  const comic = MansouDownload(
    id: 'comic',
    title: 'Comic',
    kind: MansouDownloadKind.comic,
  );
  const novel = MansouDownload(
    id: 'novel',
    title: 'Novel',
    kind: MansouDownloadKind.novel,
    authors: ['Author'],
  );
  late MemoryMansouPublications publications;
  late MemoryMansouTokens tokens;
  late MemoryMansouAssets assets;
  late FakeMansouInspector inspector;
  late FakeMansouClient client;
  late MansouDownloadImporter importer;

  setUp(() {
    publications = MemoryMansouPublications();
    tokens = MemoryMansouTokens()..values[source.id] = 'private-token';
    assets = MemoryMansouAssets();
    inspector = FakeMansouInspector();
    client = FakeMansouClient();
    importer = MansouDownloadImporter(
      publications,
      client,
      tokens,
      assets,
      inspector: inspector,
      covers: PublicationCoverStore(assets),
    );
  });
  tearDown(() => publications.close());

  Future<Publication> acquire(
    MansouDownload task,
    PublicationFormat format, {
    MansouImportCancellation? cancellation,
    void Function(double?)? onProgress,
  }) => importer.acquire(
    source: source,
    download: task,
    format: format,
    cancellation: cancellation ?? MansouImportCancellation(),
    onProgress: onProgress,
  );

  for (final task in [comic, novel]) {
    for (final format in task.formats) {
      test(
        'imports ${task.kind} $format with durable provenance and readable local asset',
        () async {
          final imported = await acquire(task, format);
          expect(imported.source.kind, LibrarySourceKind.mansou);
          expect(imported.format, format);
          expect(imported.authors, task.authors);
          expect(client.lastToken, 'private-token');
          expect(
            imported.assets.map((asset) => asset.location),
            contains(task.identity(source)),
          );
          expect(
            imported.assets.where((asset) => asset.kind.isReadableLocalFile),
            hasLength(1),
          );
          expect(publications.items.single, same(imported));
          expect(assets.files, hasLength(1));
        },
      );
    }
  }

  test(
    'deduplicates repeat and concurrent imports including another novel format',
    () async {
      final results = await Future.wait([
        acquire(novel, PublicationFormat.epub),
        acquire(novel, PublicationFormat.text),
      ]);
      expect(results.first.id, results.last.id);
      await acquire(novel, PublicationFormat.text);
      expect(client.exportCount, 1);
      expect(assets.files, hasLength(1));
      expect(publications.items, hasLength(1));
    },
  );

  test(
    'database failure cleans file and extracted cover then retry succeeds',
    () async {
      inspector.inspection = PublicationInspection(
        metadata: const PublicationMetadataPatch(title: 'Embedded title'),
        cover: CoverPayload(
          fileName: 'cover.png',
          bytes: Uint8List.fromList([1]),
        ),
      );
      publications.failSave = true;
      await expectLater(
        acquire(comic, PublicationFormat.comicArchive),
        throwsStateError,
      );
      expect(assets.files, isEmpty);
      expect(assets.deleted, hasLength(2));
      publications.failSave = false;
      final imported = await acquire(comic, PublicationFormat.comicArchive);
      expect(imported.title, 'Embedded title');
      expect(assets.files, hasLength(2));
    },
  );

  test('partial transfer is rejected before recording a publication', () async {
    client.contentLength = 10;
    await expectLater(
      acquire(novel, PublicationFormat.text),
      throwsFormatException,
    );
    expect(publications.items, isEmpty);
    expect(assets.files, isEmpty);
    client.contentLength = 3;
    await acquire(novel, PublicationFormat.text);
    expect(publications.items, hasLength(1));
  });

  test('cancellation retains no publication and can be retried', () async {
    final cancellation = MansouImportCancellation();
    await expectLater(
      acquire(
        comic,
        PublicationFormat.comicArchive,
        cancellation: cancellation,
        onProgress: (_) => cancellation.isCancelled = true,
      ),
      throwsA(isA<MansouImportCancelled>()),
    );
    expect(assets.files, isEmpty);
    expect(publications.items, isEmpty);
    await acquire(comic, PublicationFormat.comicArchive);
    expect(publications.items, hasLength(1));
  });

  test('authentication failure retains no local asset', () async {
    client.error = const MansouRequestException(401);
    await expectLater(
      acquire(comic, PublicationFormat.comicArchive),
      throwsA(isA<MansouRequestException>()),
    );
    expect(assets.files, isEmpty);
    expect(publications.items, isEmpty);
  });
  test('Mansou managed downloads honor the removal choice', () async {
    final imported = await acquire(comic, PublicationFormat.comicArchive);
    expect(managedDownloadFiles(imported), hasLength(1));
    expect(managedFilesToDelete(imported, deleteManagedFiles: false), isEmpty);
    expect(
      managedFilesToDelete(imported, deleteManagedFiles: true),
      managedDownloadFiles(imported),
    );
  });
}
