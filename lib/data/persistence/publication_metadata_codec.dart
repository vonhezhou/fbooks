import 'dart:convert';

import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_metadata.dart';

class PublicationMetadataCodec {
  static const extraFields = [
    'publisher',
    'language',
    'identifier',
    'series',
    'seriesNumber',
  ];

  static String encode(PublicationMetadataOverrides metadata) => jsonEncode({
    for (final field in PublicationMetadataField.values)
      if (metadata.values.containsKey(field))
        field.name: metadata.values[field] is DateTime
            ? (metadata.values[field] as DateTime).toIso8601String()
            : metadata.values[field],
    if (metadata.rating != null) 'rating': metadata.rating,
  });

  static PublicationMetadataOverrides decode(String encoded) {
    final raw = jsonDecode(encoded);
    if (raw is! Map<String, dynamic>) {
      throw const FormatException('Invalid metadata object');
    }
    final values = <PublicationMetadataField, Object?>{};
    for (final key in raw.keys.where((key) => key != 'rating')) {
      final field = PublicationMetadataField.values
          .where((field) => field.name == key)
          .firstOrNull;
      if (field == null) throw const FormatException('Unknown metadata field');
      final value = raw[key];
      values[field] = switch (field) {
        PublicationMetadataField.publishedAt =>
          value == null ? null : _date(value as String),
        PublicationMetadataField.authors ||
        PublicationMetadataField.tags => (value as List).cast<String>(),
        _ => value,
      };
    }
    return PublicationMetadataOverrides(
      values: values,
      rating: raw['rating'] as int?,
    );
  }

  static DateTime _date(String value) {
    final date = DateTime.parse(value);
    if (date.toIso8601String() != value) {
      throw const FormatException('Invalid metadata date');
    }
    return date;
  }

  static String encodeSource(Publication source) => jsonEncode({
    'publisher': source.publisher,
    'language': source.language,
    'identifier': source.identifier,
    'series': source.series,
    'seriesNumber': source.seriesNumber,
  });

  static Map<String, String?> decodeSource(String encoded) {
    final raw = jsonDecode(encoded);
    if (raw is! Map<String, dynamic> ||
        raw.keys.any((key) => !extraFields.contains(key)) ||
        raw.values.any((value) => value != null && value is! String)) {
      throw const FormatException('Invalid source metadata');
    }
    return raw.cast<String, String?>();
  }
}
