import 'package:fbooks/domain/publication/publication_metadata.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'overrides validate titles, ratings and lists, and retain explicit clears',
    () {
      for (final rating in [0, 6]) {
        expect(
          () => PublicationMetadataOverrides(rating: rating),
          throwsFormatException,
        );
      }
      expect(
        () => PublicationMetadataOverrides(
          values: {PublicationMetadataField.title: '  '},
        ),
        throwsFormatException,
      );
      expect(
        () => PublicationMetadataOverrides(
          values: {
            PublicationMetadataField.authors: ['Author', 2],
          },
        ),
        throwsFormatException,
      );
      final source = [' One ', 'One', ' ', 'Two'];
      final own = PublicationMetadataOverrides(
        values: {
          PublicationMetadataField.authors: source,
          PublicationMetadataField.description: null,
        },
      );
      source.clear();
      expect(own.values[PublicationMetadataField.authors], ['One', 'Two']);
      expect(() => own.values.clear(), throwsUnsupportedError);
      expect(
        own.resolve<String?>(PublicationMetadataField.description, 'Source'),
        isNull,
      );
      expect(
        own.resolve<String?>(PublicationMetadataField.publisher, 'Source'),
        'Source',
      );
    },
  );
}
