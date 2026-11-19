import 'dart:async';

import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/sources/source_catalog.dart';
import 'package:fbooks/application/sources/source_catalog_registry.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:flutter_test/flutter_test.dart';

class _Adapter extends SourceCatalogAdapter {
  _Adapter(this.capabilities);
  @override
  final Set<SourceCatalogCapability> capabilities;
  int calls = 0;
  Object? failure;
  LibrarySource? resultSource;
  List<PublicationFormat> formats = [PublicationFormat.epub];
  Completer<void>? gate;
  MansouImportCancellation? receivedCancellation;
  @override
  Stream<CatalogSearchGroup> search(
    CatalogSearchRequest request,
    MansouImportCancellation cancellation,
  ) async* {
    calls++;
    receivedCancellation = cancellation;
    if (gate != null) await gate!.future;
    if (failure != null) throw failure!;
    final source = resultSource ?? request.source;
    yield CatalogSearchGroup(
      id: 'group',
      source: request.source,
      label: 'Results',
      books: [
        for (final format in formats)
          CatalogBook(
            source: source,
            key: format.name,
            title: format.name,
            format: format,
          ),
      ],
      next: 'cursor',
      browseOnly: true,
    );
  }

  @override
  Future<CatalogBook> details(
    CatalogBook book,
    MansouImportCancellation cancellation,
  ) async {
    calls++;
    if (gate != null) await gate!.future;
    return CatalogBook(
      source: resultSource ?? book.source,
      key: book.key,
      title: 'Updated',
      format: formats.single,
    );
  }
}

LibrarySource source(LibrarySourceKind kind, [String id = 'source']) =>
    LibrarySource(id: id, kind: kind, name: id);
CatalogBook book(LibrarySource origin) => CatalogBook(
  source: origin,
  key: 'book',
  title: 'Book',
  format: PublicationFormat.epub,
);
void main() {
  test('按类型分发且注册快照不受调用方后续修改影响', () async {
    final first = _Adapter({SourceCatalogCapability.search});
    final second = _Adapter({SourceCatalogCapability.search});
    final registrations = {
      LibrarySourceKind.local: first,
      LibrarySourceKind.opds: second,
    };
    final registry = SourceCatalogRegistry(registrations);
    registrations.clear();
    for (final kind in [LibrarySourceKind.local, LibrarySourceKind.opds]) {
      final groups = await registry
          .search(
            CatalogSearchRequest(keyword: 'query', source: source(kind)),
            MansouImportCancellation(),
          )
          .toList();
      expect(groups.single.source.kind, kind);
      expect(groups.single.next, 'cursor');
      expect(groups.single.browseOnly, isTrue);
    }
    expect(first.calls, 1);
    expect(second.calls, 1);
  });
  test('未注册及不支持操作显式失败，不调用其他适配器', () async {
    final adapter = _Adapter({SourceCatalogCapability.search});
    final registry = SourceCatalogRegistry({LibrarySourceKind.opds: adapter});
    final input = book(source(LibrarySourceKind.opds));
    await expectLater(
      registry
          .search(
            CatalogSearchRequest(
              keyword: '',
              source: source(LibrarySourceKind.local),
            ),
            MansouImportCancellation(),
          )
          .toList(),
      throwsUnsupportedError,
    );
    await expectLater(
      registry.details(input, MansouImportCancellation()),
      throwsUnsupportedError,
    );
    await expectLater(registry.sources(input.source), throwsUnsupportedError);
    await expectLater(
      registry.pages(input, 'chapter', MansouImportCancellation()),
      throwsUnsupportedError,
    );
    await expectLater(
      registry.text(input, 'chapter', MansouImportCancellation()),
      throwsUnsupportedError,
    );
    await expectLater(registry.download(input), throwsUnsupportedError);
    await expectLater(
      registry.existingDownloads(input),
      throwsUnsupportedError,
    );
    const task = MansouDownload(
      id: 'task',
      title: 'Book',
      kind: MansouDownloadKind.novel,
    );
    await expectLater(
      registry.downloadStatus(input, task),
      throwsUnsupportedError,
    );
    await expectLater(
      registry.controlDownload(input, task, 'cancel'),
      throwsUnsupportedError,
    );
    expect(adapter.calls, 0);
  });
  test('取消在 I/O 前生效并拒绝适配器晚到的详情', () async {
    final adapter = _Adapter({
      SourceCatalogCapability.search,
      SourceCatalogCapability.details,
    });
    final registry = SourceCatalogRegistry({LibrarySourceKind.opds: adapter});
    final input = book(source(LibrarySourceKind.opds));
    final cancelled = MansouImportCancellation()..isCancelled = true;
    await expectLater(
      registry
          .search(
            CatalogSearchRequest(keyword: '', source: input.source),
            cancelled,
          )
          .toList(),
      throwsA(isA<MansouImportCancelled>()),
    );
    expect(adapter.calls, 0);
    adapter.gate = Completer<void>();
    final token = MansouImportCancellation();
    final pending = registry.details(input, token);
    token.isCancelled = true;
    adapter.gate!.complete();
    await expectLater(pending, throwsA(isA<MansouImportCancelled>()));
  });
  test('查询取消传递原 token，适配器晚到结果不进入界面', () async {
    final adapter = _Adapter({SourceCatalogCapability.search})
      ..gate = Completer<void>();
    final registry = SourceCatalogRegistry({LibrarySourceKind.opds: adapter});
    final token = MansouImportCancellation();
    final pending = registry
        .search(
          CatalogSearchRequest(
            keyword: '',
            source: source(LibrarySourceKind.opds),
          ),
          token,
        )
        .toList();
    await Future<void>.delayed(Duration.zero);
    expect(identical(adapter.receivedCancellation, token), isTrue);
    token.isCancelled = true;
    adapter.gate!.complete();
    await expectLater(pending, throwsA(isA<MansouImportCancelled>()));
  });
  test('来源身份不匹配被拒绝，无阅读器格式不出现在结果', () async {
    final adapter = _Adapter({
      SourceCatalogCapability.search,
      SourceCatalogCapability.details,
    });
    final registry = SourceCatalogRegistry({LibrarySourceKind.opds: adapter});
    final request = CatalogSearchRequest(
      keyword: '',
      source: source(LibrarySourceKind.opds),
    );
    adapter.resultSource = source(LibrarySourceKind.opds, 'other-server');
    await expectLater(
      registry.search(request, MansouImportCancellation()).toList(),
      throwsStateError,
    );
    await expectLater(
      registry.details(book(request.source), MansouImportCancellation()),
      throwsStateError,
    );
    adapter.resultSource = null;
    adapter.formats = [
      PublicationFormat.epub,
      PublicationFormat.comicDirectory,
    ];
    final group =
        (await registry.search(request, MansouImportCancellation()).toList())
            .single;
    expect(group.books.map((b) => b.format), [PublicationFormat.epub]);
  });
  test('一次失败不改变注册状态，下一次查询可正常重试', () async {
    final failure = StateError('Temporary source failure');
    final adapter = _Adapter({SourceCatalogCapability.search})
      ..failure = failure;
    final registry = SourceCatalogRegistry({LibrarySourceKind.opds: adapter});
    final request = CatalogSearchRequest(
      keyword: '',
      source: source(LibrarySourceKind.opds),
    );
    await expectLater(
      registry.search(request, MansouImportCancellation()).toList(),
      throwsA(same(failure)),
    );
    adapter.failure = null;
    expect(
      (await registry.search(request, MansouImportCancellation()).toList())
          .single
          .books,
      hasLength(1),
    );
  });
}
