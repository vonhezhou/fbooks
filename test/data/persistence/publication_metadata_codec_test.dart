import 'package:fbooks/data/persistence/publication_metadata_codec.dart';
import 'package:fbooks/domain/publication/publication_metadata.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('codec retains explicit clears and rejects malformed fields', () {
    final own = PublicationMetadataOverrides(
      values: {
        PublicationMetadataField.authors: ['One'],
        PublicationMetadataField.description: null,
      },
    );
    expect(
      PublicationMetadataCodec.encode(
        PublicationMetadataCodec.decode(PublicationMetadataCodec.encode(own)),
      ),
      PublicationMetadataCodec.encode(own),
    );
    for (final invalid in [
      '{"rating":6}',
      '{"unknown":"value"}',
      '{"title":null}',
      '{"authors":[1]}',
    ]) {
      expect(() => PublicationMetadataCodec.decode(invalid), throwsA(anything));
    }
    expect(
      () => PublicationMetadataCodec.decode('{"publishedAt":"2024-02-31"}'),
      throwsFormatException,
    );
  });
}
