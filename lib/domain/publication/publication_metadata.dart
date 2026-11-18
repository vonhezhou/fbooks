enum PublicationMetadataField {
  title,
  authors,
  description,
  publishedAt,
  tags,
  publisher,
  language,
  identifier,
  series,
  seriesNumber,
}

/// 缺少字段表示跟随来源；存在但为空表示用户明确清除。
class PublicationMetadataOverrides {
  const PublicationMetadataOverrides.empty() : values = const {}, rating = null;

  factory PublicationMetadataOverrides({
    Map<PublicationMetadataField, Object?> values = const {},
    int? rating,
  }) {
    if (rating != null && (rating < 1 || rating > 5)) {
      throw const FormatException('Rating must be between 1 and 5');
    }
    final normalized = <PublicationMetadataField, Object?>{};
    for (final entry in values.entries) {
      final value = entry.value;
      switch (entry.key) {
        case PublicationMetadataField.authors:
        case PublicationMetadataField.tags:
          if (value is! List<String>) {
            throw const FormatException('Metadata list must contain strings');
          }
          normalized[entry.key] = List<String>.unmodifiable(
            value
                .map((item) => item.trim())
                .where((item) => item.isNotEmpty)
                .toSet(),
          );
        case PublicationMetadataField.publishedAt:
          if (value != null && value is! DateTime) {
            throw const FormatException('Invalid publication date');
          }
          normalized[entry.key] = value;
        default:
          if (value != null && value is! String) {
            throw const FormatException('Metadata value must be text');
          }
          final text = (value as String?)?.trim();
          if (entry.key == PublicationMetadataField.title &&
              (text == null || text.isEmpty)) {
            throw const FormatException('Title must not be empty');
          }
          normalized[entry.key] = text == null || text.isEmpty ? null : text;
      }
    }
    return PublicationMetadataOverrides._(Map.unmodifiable(normalized), rating);
  }

  const PublicationMetadataOverrides._(this.values, this.rating);
  final Map<PublicationMetadataField, Object?> values;
  final int? rating;

  T resolve<T>(PublicationMetadataField field, T source) =>
      values.containsKey(field) ? values[field] as T : source;
}

class PublicationMetadataConflict implements Exception {
  const PublicationMetadataConflict();
}
