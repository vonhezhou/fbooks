import 'package:crypto/crypto.dart';
import 'package:fbooks/data/reader/epub_flow_converter.dart';
import 'package:fbooks/data/reader/flow_document_codec.dart';
import 'package:fbooks/domain/reading/flow_conversion_artifact.dart';

import 'epub_conversion_fixture.dart';

Future<FlowConversionArtifact> convertedFlowFixture({
  String? first,
  int profileVersion = 1,
}) async {
  final bytes = epubConversionFixture(
    first: first ?? '<body><p id="first">First passage <a epub:type="noteref" href="b.xhtml#target">Note</a></p><p><a href="b.xhtml#duplicate">Ambiguous</a></p></body>',
  );
  final conversion = await EpubFlowConverter().convert(bytes);
  return FlowConversionArtifact(
    key: FlowConversionKey(
      publicationId: 'book',
      assetId: 'asset',
      sourceDigest: sha256.convert(bytes).toString(),
      converterVersion: 'test-1',
      profileVersion: profileVersion,
      documentVersion: FlowDocumentCodec.version,
    ),
    book: await conversion.book.snapshot('book'),
    notices: {
      'text/a.xhtml': ['authorStylesReduced'],
    },
    unavailableResources: {'missing.png'},
  );
}
