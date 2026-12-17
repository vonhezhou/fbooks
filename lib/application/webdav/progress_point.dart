import 'package:fbooks/domain/publication/publication.dart';

enum SyncFormat {
  epub,
  txt,
  pdf,
  cbz;

  static SyncFormat? forBook(Publication book) => switch (book.format) {
    PublicationFormat.epub => epub,
    PublicationFormat.text => txt,
    PublicationFormat.pdf => pdf,
    PublicationFormat.comicArchive => cbz,
    _ => null,
  };
}

sealed class ProgressPoint {
  const ProgressPoint(this.digest, this.format);
  final String digest;
  final SyncFormat format;

  Object get _position;

  @override
  bool operator ==(Object other) =>
      other is ProgressPoint &&
      digest == other.digest &&
      format == other.format &&
      _position == other._position;

  @override
  int get hashCode => Object.hash(digest, format, _position);
}

class TextProgressPoint extends ProgressPoint {
  const TextProgressPoint({
    required String digest,
    SyncFormat format = SyncFormat.epub,
    required this.chapter,
    required this.revision,
    required this.start,
  }) : super(digest, format);
  final int chapter;
  final String revision;
  final int start;

  @override
  Object get _position => (chapter, revision, start);
}

class PageProgressPoint extends ProgressPoint {
  const PageProgressPoint({
    required String digest,
    required SyncFormat format,
    required this.page,
    required this.count,
    this.order,
    this.fingerprint,
  }) : super(digest, format);

  // 协议与界面均从第 1 页开始。仅在转换漫画定位时减一。
  final int page;
  final int count;
  final String? order;
  final String? fingerprint;

  @override
  Object get _position => (page, count, order, fingerprint);
}

enum ProgressFailure implements Exception {
  directory,
  credentials,
  baseline,
  corruptBaseline,
  secureConnection,
  network,
  changed,
  unsupported,
  unavailable,
  missing,
  invalid,
  busy,
}
