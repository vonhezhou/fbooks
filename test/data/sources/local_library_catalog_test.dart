import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/sources/source_catalog.dart';
import 'package:fbooks/application/sources/source_catalog_registry.dart';
import 'package:fbooks/data/sources/local_library_catalog.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/mansou_fakes.dart';

void main() {
  test('本地查询只返回指定书库，检索作者并保留缺失资产元数据', () async {
    final repository = MemoryMansouPublications();
    addTearDown(repository.close);
    const local = LibrarySource(
      id: 'local',
      kind: LibrarySourceKind.local,
      name: 'Library',
    );
    const other = LibrarySource(
      id: 'other',
      kind: LibrarySourceKind.local,
      name: 'Other library',
    );
    const remote = LibrarySource(
      id: 'remote',
      kind: LibrarySourceKind.opds,
      name: 'Remote',
    );
    for (final source in [local, other, remote]) {
      for (final format in [
        PublicationFormat.text,
        PublicationFormat.comicArchive,
        PublicationFormat.audio,
        PublicationFormat.comicDirectory,
      ]) {
        await repository.save(
          Publication(
            id: '${source.id}-${format.name}',
            source: source,
            title: 'Title',
            authors: ['Writer'],
            format: format,
          ),
        );
      }
    }
    final catalog = SourceCatalogRegistry({
      LibrarySourceKind.local: LocalLibraryCatalog(repository),
    });
    Future<List<CatalogBook>> search({
      bool comic = false,
      bool novel = false,
    }) async =>
        (await catalog
                .search(
                  CatalogSearchRequest(
                    keyword: ' writer ',
                    source: local,
                    comics: comic,
                    novels: novel,
                  ),
                  MansouImportCancellation(),
                )
                .toList())
            .single
            .books;
    expect((await search()).map((b) => b.format), [
      PublicationFormat.text,
      PublicationFormat.comicArchive,
      PublicationFormat.audio,
    ]);
    expect(
      (await search(comic: true)).single.format,
      PublicationFormat.comicArchive,
    );
    expect((await search(novel: true)).single.format, PublicationFormat.text);
    final original = (await search(novel: true)).single;
    await repository.save(
      Publication(
        id: original.key,
        source: local,
        title: 'Latest',
        format: PublicationFormat.text,
      ),
    );
    expect(
      (await catalog.details(original, MansouImportCancellation())).title,
      'Latest',
    );
    await repository.delete(original.key);
    await expectLater(
      catalog.details(original, MansouImportCancellation()),
      throwsStateError,
    );
  });
}
