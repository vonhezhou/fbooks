import 'dart:async';

import 'package:drift/native.dart';
import 'package:fbooks/application/kavita/kavita_progress_sync.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/sources/catalog_library.dart';
import 'package:fbooks/application/sources/source_catalog.dart';
import 'package:fbooks/data/persistence/drift_kavita_sync_store.dart';
import 'package:fbooks/data/persistence/drift_library_source_repository.dart';
import 'package:fbooks/data/persistence/drift_publication_repository.dart';
import 'package:fbooks/data/persistence/drift_reading_progress_repository.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/reading_progress.dart';

/// 仅替换网络和文件证明边界；比较规则与事务存储使用生产实现。
class SyncNetwork implements KavitaProgressClient {
  KavitaRemoteProgress remote = const KavitaRemoteProgress(0, 'initial');
  int writes = 0, reads = 0;
  bool offline = false, loseReceipt = false;
  Future<void> Function()? beforeRead, afterWrite;
  @override
  Future<KavitaRemoteProgress> readProgress(
    Publication publication,
    KavitaProgressTarget target,
    MansouImportCancellation cancellation,
  ) async {
    cancellation.check();
    reads++;
    await beforeRead?.call();
    if (offline) throw StateError('offline');
    return remote;
  }

  @override
  Future<void> writeProgress(
    Publication publication,
    KavitaProgressTarget target,
    int page,
    MansouImportCancellation cancellation,
  ) async {
    cancellation.check();
    writes++;
    if (offline) throw StateError('offline');
    remote = KavitaRemoteProgress(page, 'write-$writes');
    await afterWrite?.call();
    if (loseReceipt) throw StateError('receipt lost');
  }
}

class SyncFileProof implements KavitaProgressTargetResolver {
  bool pdf = false, localOriginal = true;
  String identity = 'verified-original';
  Future<void> Function()? beforeResolve;
  @override
  Future<KavitaProgressTarget> resolve(
    Publication publication,
    MansouImportCancellation cancellation,
  ) async {
    cancellation.check();
    await beforeResolve?.call();
    return KavitaProgressTarget(
      library: 1,
      series: 2,
      volume: 3,
      chapter: 4,
      pages: 3,
      identity: identity,
      pdf: pdf,
      localOriginal: localOriginal,
      locators: [
        for (var i = 0; i < 3; i++)
          if (pdf)
            PdfPageLocator(i + 1)
          else
            ComicPageLocator(
              i,
              documentRevision: 'revision',
              pageFingerprint: 'page-$i',
            ),
      ],
    );
  }

  @override
  Future<void> verifyPage(
    KavitaProgressTarget target,
    int page,
    MansouImportCancellation cancellation,
  ) async {
    cancellation.check();
  }
}

class SyncFixture {
  final db = LocalDatabase.forTesting(NativeDatabase.memory());
  final network = SyncNetwork();
  final proof = SyncFileProof();
  late final store = DriftKavitaSyncStore(db, hasReaders: (_) => activeReader);
  late final sync = KavitaProgressSync(
    store,
    proof,
    network,
    now: () => DateTime.utc(2026, 12, 11, 12),
  );
  late Publication publication;
  bool activeReader = false;
  Future<void> open({bool pdf = false}) async {
    proof.pdf = pdf;
    final source = LibrarySource(
      id: 'source',
      kind: LibrarySourceKind.kavita,
      name: 'Server',
      endpoint: Uri.parse('https://example.com/'),
    );
    await DriftLibrarySourceRepository(db).save(source);
    publication = await CatalogLibrary(DriftPublicationRepository(db)).add(
      CatalogBook(
        source: source,
        key: '2:4:5',
        sourceKey: '1',
        title: 'Book',
        format: pdf ? PublicationFormat.pdf : PublicationFormat.comicArchive,
        onlinePages: !pdf,
      ),
    );
  }

  Future<void> local(int page, {bool fingerprint = false}) =>
      DriftReadingProgressRepository(db).save(
        ReadingProgress(
          publicationId: publication.id,
          locator: proof.pdf
              ? PdfPageLocator(page)
              : ComicPageLocator(
                  page,
                  pageFingerprint: fingerprint ? 'page-$page' : null,
                ),
          updatedAt: DateTime.utc(2026, 12, 11, 10, page),
          progression: page == 2 ? 1 : 0,
        ),
      );
  Future<KavitaSyncPreview> preview() =>
      sync.preview(publication.id, MansouImportCancellation());
  Future<void> confirm(
    KavitaSyncPreview preview,
    KavitaSyncDirection direction,
  ) => sync.confirm(preview, direction, MansouImportCancellation());
  Future<void> baseline() async {
    await local(1);
    network.remote = const KavitaRemoteProgress(1, 'base');
    await confirm(await preview(), KavitaSyncDirection.adopt);
  }

  Future<void> close() => db.close();
}
