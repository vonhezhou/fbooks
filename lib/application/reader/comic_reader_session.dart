import 'dart:typed_data';

import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/reading/comic_document.dart';

abstract interface class ComicReaderSession {
  ComicDocument get document;

  Future<Uint8List> readPage(int pageIndex);

  Future<void> close();
}

abstract interface class PrefetchingComicSession implements ComicReaderSession {
  Future<void> prefetch(int pageIndex);
}

abstract interface class ComicReaderSessionFactory {
  Future<ComicReaderSession> open(Publication publication);
}

abstract interface class CancellableComicReaderSessionFactory
    implements ComicReaderSessionFactory {
  @override
  Future<ComicReaderSession> open(
    Publication publication, {
    MansouImportCancellation? cancellation,
  });
}
