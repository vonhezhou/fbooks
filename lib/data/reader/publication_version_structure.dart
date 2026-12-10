import 'dart:convert';

import 'package:fbooks/domain/reading/flow_chapter_window.dart';
import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:pdfrx/pdfrx.dart';

class PublicationVersionStructure {
  const PublicationVersionStructure(this.flow);
  final FlowReadingSessionFactory flow;

  Future<String> read(Publication publication, Uri original) async {
    if (publication.format == PublicationFormat.pdf) {
      await pdfrxFlutterInitialize();
      final document = await PdfDocument.openFile(original.toFilePath());
      try {
        return jsonEncode({
          'version': 1,
          'locatorProtocol': 'pdf-text-range-v1',
          'proofProtocol': 1,
          'pages': [for (final page in document.pages) page.pageNumber],
        });
      } finally {
        await document.dispose();
      }
    }
    final input = Publication(
      id: publication.id,
      source: publication.source,
      title: publication.title,
      format: publication.format,
      assets: [
        PublicationAsset(
          id: 'version-preflight',
          publicationId: publication.id,
          kind: PublicationAssetKind.localFile,
          location: original,
        ),
      ],
    );
    final session = await flow.open(input);
    try {
      final identity = session is FlowAnnotationEvidenceReadingSession
          ? (session as FlowAnnotationEvidenceReadingSession)
                .annotationSourceIdentity
          : null;
      if (identity == null || identity.scope != 'original-file') {
        throw StateError('A fixed original is required for a version manifest');
      }
      return jsonEncode({
        'version': 1,
        'sourceSha256': identity.sha256,
        'locatorProtocol': 'text-range-v1',
        'proofProtocol': 1,
        'chapters': [
          for (final chapter in session.document.chapters)
            {
              'index': chapter.index,
              'sourceKey': chapter.sourceKey,
              'title': chapter.title,
              if (session is FlowChapterWindowReader)
                'revision': (session as FlowChapterWindowReader)
                    .chapterWindows(chapter.index)
                    ?.revision,
            },
        ],
      });
    } finally {
      await session.close();
    }
  }
}
