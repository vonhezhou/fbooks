import 'dart:typed_data';
import 'dart:async';

import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';

enum MansouDownloadKind { comic, novel }

class MansouDownload {
  const MansouDownload({
    required this.id,
    required this.title,
    required this.kind,
    this.authors = const [],
  });

  final String id;
  final String title;
  final MansouDownloadKind kind;
  final List<String> authors;

  List<PublicationFormat> get formats => kind == MansouDownloadKind.comic
      ? const [PublicationFormat.comicArchive]
      : const [PublicationFormat.epub, PublicationFormat.text];

  Uri identity(LibrarySource source) => Uri(
    scheme: 'mansou',
    host: 'downloads',
    pathSegments: [source.id, kind.name, id],
  );

  Uri exportUri(LibrarySource source, PublicationFormat format) {
    if (!formats.contains(format)) throw ArgumentError.value(format, 'format');
    final extension = switch (format) {
      PublicationFormat.comicArchive => 'cbz',
      PublicationFormat.epub => 'epub',
      PublicationFormat.text => 'txt',
      _ => throw ArgumentError.value(format, 'format'),
    };
    final category = kind == MansouDownloadKind.comic
        ? 'downloads'
        : 'novels/downloads';
    return source.endpoint!.resolve(
      'api/v1/$category/${Uri.encodeComponent(id)}/$extension',
    );
  }
}

class MansouImportCancellation {
  final _cancelled = Completer<void>();

  bool get isCancelled => _cancelled.isCompleted;
  Future<void> get whenCancelled => _cancelled.future;

  set isCancelled(bool value) {
    if (value && !isCancelled) _cancelled.complete();
  }

  void check() {
    if (isCancelled) throw const MansouImportCancelled();
  }
}

class MansouImportCancelled implements Exception {
  const MansouImportCancelled();
}

class MansouExport {
  const MansouExport({required this.bytes, this.contentLength});

  final Stream<Uint8List> bytes;
  final int? contentLength;
}

class MansouRequestException implements Exception {
  const MansouRequestException(this.statusCode, {this.code});

  final int statusCode;
  final String? code;

  @override
  String toString() => 'Mansou request failed (HTTP $statusCode)';
}

abstract interface class MansouClient {
  Future<List<MansouDownload>> listDownloads(
    LibrarySource source, {
    String? token,
  });

  Future<MansouExport> export(
    LibrarySource source,
    MansouDownload download,
    PublicationFormat format, {
    String? token,
    MansouImportCancellation? cancellation,
  });
}

Uri normalizeMansouEndpoint(String value) {
  final uri = Uri.tryParse(value.trim());
  if (uri == null ||
      !['http', 'https'].contains(uri.scheme) ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty ||
      uri.hasQuery ||
      uri.hasFragment) {
    throw const FormatException('Invalid Mansou server URL');
  }
  var path = uri.path.replaceFirst(RegExp(r'/+$'), '');
  if (path.endsWith('/api/v1')) path = path.substring(0, path.length - 7);
  return uri.replace(path: '$path/');
}
