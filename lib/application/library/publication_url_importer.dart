import 'dart:async';

import 'package:fbooks/application/library/local_publication_importer.dart';

Uri parsePublicationUrl(String value) {
  final uri = Uri.tryParse(value.trim());
  if (uri == null ||
      (uri.scheme != 'http' && uri.scheme != 'https') ||
      uri.host.isEmpty) {
    throw const FormatException('Enter an HTTP or HTTPS URL');
  }
  return uri.normalizePath().removeFragment();
}

class UrlImportCancellation {
  final _cancelled = Completer<void>();
  bool get isCancelled => _cancelled.isCompleted;
  Future<void> get whenCancelled => _cancelled.future;
  void cancel() {
    if (!isCancelled) _cancelled.complete();
  }
}

class UrlImportCancelled implements Exception {
  const UrlImportCancelled();
}

class WebDocumentImportRequired implements Exception {
  const WebDocumentImportRequired();
}

class UrlImportProgress {
  const UrlImportProgress({
    this.receivedBytes = 0,
    this.totalBytes,
    this.importing = false,
  });
  final int receivedBytes;
  final int? totalBytes;
  final bool importing;
  double? get fraction => totalBytes == null || totalBytes! <= 0
      ? null
      : (receivedBytes / totalBytes!).clamp(0, 1);
}

abstract interface class PublicationUrlImporter {
  Future<LocalPublicationImportResult> import(
    Uri uri, {
    UrlImportCancellation? cancellation,
    void Function(UrlImportProgress)? onProgress,
  });
}
