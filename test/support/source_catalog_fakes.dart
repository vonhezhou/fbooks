import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/sources/search_scope_repository.dart';
import 'package:fbooks/application/sources/search_history_repository.dart';
import 'package:fbooks/application/sources/source_catalog.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication_id.dart';
import 'package:fbooks/domain/reading/reading_progress.dart';
import 'package:fbooks/domain/reading/reading_progress_repository.dart';

class FakeSourceCatalog implements SourceCatalog {
  Stream<CatalogSearchGroup> Function(
    CatalogSearchRequest,
    MansouImportCancellation,
  )?
  onSearch;
  Future<CatalogBook> Function(CatalogBook)? onDetails;
  List<CatalogRemoteSource> remoteSources = [];
  final requests = <CatalogSearchRequest>[];
  List<String> pageKeys = ['one', 'two'];
  int chapterLoads = 0;
  int downloads = 0;
  List<MansouDownload> priorDownloads = [];
  String taskStatus = 'completed';

  @override
  Stream<CatalogSearchGroup> search(
    CatalogSearchRequest request,
    MansouImportCancellation cancellation,
  ) {
    requests.add(request);
    return onSearch?.call(request, cancellation) ?? const Stream.empty();
  }

  @override
  Future<List<CatalogRemoteSource>> sources(LibrarySource source) async =>
      remoteSources;
  @override
  Future<CatalogBook> details(
    CatalogBook book,
    MansouImportCancellation cancellation,
  ) async => onDetails == null ? book : onDetails!(book);
  @override
  Future<List<String>> pages(
    CatalogBook book,
    String chapter,
    MansouImportCancellation cancellation,
  ) async => pageKeys;
  @override
  Future<String> text(
    CatalogBook book,
    String chapter,
    MansouImportCancellation cancellation,
  ) async {
    chapterLoads++;
    return '第一段正文。\n\n第二段正文。';
  }

  @override
  Future<MansouDownload> download(CatalogBook book) async {
    downloads++;
    return MansouDownload(
      id: 'task',
      title: book.title,
      kind: book.isComic ? MansouDownloadKind.comic : MansouDownloadKind.novel,
    );
  }
  @override
  Future<List<MansouDownload>> existingDownloads(CatalogBook book) async => priorDownloads;

  @override
  Future<CatalogDownloadStatus> downloadStatus(
    CatalogBook book,
    MansouDownload download,
  ) async => CatalogDownloadStatus(status: taskStatus);
  @override
  Future<void> controlDownload(
    CatalogBook book,
    MansouDownload download,
    String action,
  ) async {
    taskStatus = action == 'pause'
        ? 'paused'
        : action == 'cancel'
        ? 'cancelled'
        : 'running';
  }
}

class MemorySearchScope implements SearchScopeRepository {
  Set<String>? scope;
  @override
  Future<Set<String>?> load() async => scope;
  @override
  Future<void> save(Set<String> sourceIds) async {
    scope = sourceIds;
  }
}

class MemorySearchHistory implements SearchHistoryRepository {
  List<String> queries = [];
  bool failLoad = false;
  bool failWrite = false;

  @override
  Future<List<String>> load() async {
    if (failLoad) throw StateError('history unavailable');
    return List.of(queries);
  }

  @override
  Future<void> record(String query) async {
    if (failWrite) throw StateError('history unavailable');
    queries = {query, ...queries}.take(20).toList();
  }

  @override
  Future<void> clear() async {
    if (failWrite) throw StateError('history unavailable');
    queries = [];
  }
}

class MemorySourceProgress implements ReadingProgressRepository {
  final values = <PublicationId, ReadingProgress>{};
  @override
  Future<ReadingProgress?> load(PublicationId publicationId) async =>
      values[publicationId];
  @override
  Future<void> save(ReadingProgress progress) async {
    values[progress.publicationId] = progress;
  }
}
