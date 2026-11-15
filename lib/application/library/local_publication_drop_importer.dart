import 'dart:typed_data';

import 'package:fbooks/application/library/local_publication_importer.dart';

class LocalPublicationDrop {
  const LocalPublicationDrop({
    required this.location,
    this.appleBookmark,
    this.fromShare = false,
    this.sourceLocation,
  });

  final Uri location;
  final Uint8List? appleBookmark;
  final bool fromShare;
  final Uri? sourceLocation;
}

abstract interface class LocalPublicationDropImporter {
  Future<LocalPublicationImportResult?> import(
    List<LocalPublicationDrop> drops,
  );
}
