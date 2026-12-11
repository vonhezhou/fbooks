import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/opds/opds_catalog.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';

class CatalogBook {
  const CatalogBook({
    required this.source,
    required this.key,
    required this.title,
    required this.format,
    this.authors = const [],
    this.description,
    this.cover,
    this.sourceKey,
    this.acquisitions = const [],
    this.chapters = const [],
    this.publishedAt,
    this.tags = const [],
    this.audioTracks = const [],
    this.series,
    this.seriesNumber,
    this.originalFile,
    this.onlinePages = false,
    this.pageStream,
  });

  final LibrarySource source;
  final String key;
  final String title;
  final PublicationFormat format;
  final List<String> authors;
  final String? description;
  final Uri? cover;
  final String? sourceKey;
  final List<OpdsAcquisition> acquisitions;
  final List<CatalogChapter> chapters;
  final DateTime? publishedAt;
  final List<String> tags;
  final List<CatalogAudioTrack> audioTracks;
  final String? series;
  final String? seriesNumber;
  final CatalogOriginalFile? originalFile;
  final bool onlinePages;
  final CatalogPageStream? pageStream;

  bool get isComic => format == PublicationFormat.comicArchive;
  bool get canReadOnline =>
      source.kind == LibrarySourceKind.mansou ||
      (source.kind == LibrarySourceKind.kavita && onlinePages);
  Uri get identity => Uri(
    scheme: 'fbooks-source',
    host: source.kind.name,
    pathSegments: [
      source.id,
      sourceKey ?? '',
      source.kind == LibrarySourceKind.mansou
          ? (isComic ? 'comic' : 'novel')
          : format.name,
      key,
    ],
  );

  OpdsPublication get opdsPublication => OpdsPublication(
    title: title,
    authors: authors,
    acquisitions: acquisitions,
    description: description,
    coverUri: cover,
    publishedAt: publishedAt,
    tags: tags,
  );
}

class CatalogPageStream {
  const CatalogPageStream({
    required this.pageCount,
    this.lastRead,
    this.progressIcon,
  });
  final int pageCount;
  final int? lastRead;
  final String? progressIcon;
}

class CatalogAudioTrack {
  const CatalogAudioTrack({
    required this.key,
    required this.fileName,
    required this.acquisition,
  });
  final String key;
  final String fileName;
  final OpdsAcquisition acquisition;
}

/// 目录项中可单独保存、拥有独立阅读记录的原件。
class CatalogOriginalFile {
  const CatalogOriginalFile({
    required this.fileName,
    required this.byteLength,
    required this.transportBytes,
    required this.packaged,
    this.pageCount,
    this.volumeId,
    this.singleFile = false,
  });
  final String fileName;
  final int byteLength;
  final int transportBytes;
  final bool packaged;
  final int? pageCount, volumeId;
  final bool singleFile;
}

class CatalogChapter {
  const CatalogChapter({
    required this.key,
    required this.title,
    this.books = const [],
  });
  final String key;
  final String title;
  final List<CatalogBook> books;
}

class CatalogSearchGroup {
  const CatalogSearchGroup({
    required this.id,
    required this.source,
    required this.label,
    this.books = const [],
    this.navigation = const [],
    this.next,
    this.error,
    this.browseOnly = false,
  });
  final String id;
  final LibrarySource source;
  final String label;
  final List<CatalogBook> books;
  final List<OpdsNavigationLink> navigation;
  final String? next;
  final Object? error;
  final bool browseOnly;
}

class CatalogSearchRequest {
  const CatalogSearchRequest({
    required this.keyword,
    required this.source,
    this.sourceKey,
    this.selectedSources,
    this.comics = false,
    this.novels = false,
    this.next,
  });
  final String keyword;
  final LibrarySource source;
  final String? sourceKey;
  final Set<String>? selectedSources;
  final bool comics;
  final bool novels;
  final String? next;
}

class CatalogRemoteSource {
  const CatalogRemoteSource({
    required this.key,
    required this.name,
    required this.comic,
  });
  final String key;
  final String name;
  final bool comic;
}

class CatalogDownloadStatus {
  const CatalogDownloadStatus({required this.status, this.fraction});
  final String status;
  final double? fraction;
}

abstract interface class SourceCatalog {
  Stream<CatalogSearchGroup> search(
    CatalogSearchRequest request,
    MansouImportCancellation cancellation,
  );
  Future<List<CatalogRemoteSource>> sources(LibrarySource source);
  Future<CatalogBook> details(
    CatalogBook book,
    MansouImportCancellation cancellation,
  );
  Future<List<String>> pages(
    CatalogBook book,
    String chapter,
    MansouImportCancellation cancellation,
  );
  Future<String> text(
    CatalogBook book,
    String chapter,
    MansouImportCancellation cancellation,
  );
  Future<MansouDownload> download(CatalogBook book);
  Future<List<MansouDownload>> existingDownloads(CatalogBook book);
  Future<CatalogDownloadStatus> downloadStatus(
    CatalogBook book,
    MansouDownload download,
  );
  Future<void> controlDownload(
    CatalogBook book,
    MansouDownload download,
    String action,
  );
}
