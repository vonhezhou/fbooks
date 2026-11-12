import 'package:fbooks/domain/publication/publication_id.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';

class ReadingProgress {
  const ReadingProgress({
    required this.publicationId,
    required this.locator,
    required this.updatedAt,
    this.progression,
  });

  final PublicationId publicationId;
  final ReadingLocator locator;
  final DateTime updatedAt;
  // 全书已读比例为 0 到 1，旧的位置记录可能尚无此值。
  final double? progression;
}
