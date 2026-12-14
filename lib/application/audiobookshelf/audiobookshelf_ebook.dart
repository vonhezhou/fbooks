import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/remote_files/remote_file_importer.dart';
import 'package:fbooks/application/remote_files/remote_file_source.dart';
import 'package:fbooks/application/sources/catalog_library.dart';
import 'package:fbooks/application/sources/source_catalog.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:uuid/uuid.dart';

enum EbookFailure { absent, unsupported }

abstract interface class AudiobookshelfEbookClient {
  Future<PreparedDownload> prepareEbook(
    CatalogBook book,
    MansouImportCancellation cancel,
    void Function(int, int) progress,
  );
}

const _scheme = 'fbooks-abs-ebook';

Uri? ebookOrigin(Publication audio) {
  if (audio.source.kind != LibrarySourceKind.audiobookshelf ||
      audio.format != PublicationFormat.audio ||
      audio.source.endpoint == null) {
    return null;
  }
  final identity = audio.assets
      .where(
        (a) =>
            a.kind == PublicationAssetKind.importedSource &&
            a.location.scheme == 'fbooks-source',
      )
      .firstOrNull
      ?.location;
  if (identity == null || identity.pathSegments.length != 4) return null;
  final book = catalogBookFromPublication(audio);
  if (book == null || book.identity != identity) return null;
  final id = const Uuid().v5(
    Namespace.url.value,
    '${audio.source.endpoint}\n$identity',
  );
  return Uri(scheme: _scheme, host: 'item', pathSegments: [id]);
}

Set<Uri> ebookLinks(Publication book) => {
  for (final a in book.assets)
    if (a.kind == PublicationAssetKind.importedSource &&
        a.location.scheme == _scheme)
      a.location,
};

class AudiobookshelfEbooks {
  AudiobookshelfEbooks(this.files, this.client);
  final ManagedFileImport files;
  final AudiobookshelfEbookClient client;

  Future<Publication> acquire(
    Publication audio,
    MansouImportCancellation cancel, {
    required void Function(int, int) progress,
    required void Function() committing,
  }) async {
    final origin = ebookOrigin(audio);
    if (origin == null) throw RemoteFileFailure.changed;
    Future<void> checkSource() async {
      final current = await files.books.findById(audio.id);
      if (current == null || ebookOrigin(current) != origin) {
        throw RemoteFileFailure.changed;
      }
      cancel.check();
    }

    await checkSource();
    return files.acquire(
      origin,
      cancel,
      committing: committing,
      prepare: () async {
        final entry = await client.prepareEbook(
          catalogBookFromPublication(audio)!,
          cancel,
          progress,
        );
        return (
          name: entry.name,
          size: entry.size,
          download: entry.download,
          verify: () async {
            await entry.verify();
            await checkSource();
          },
        );
      },
    );
  }
}
