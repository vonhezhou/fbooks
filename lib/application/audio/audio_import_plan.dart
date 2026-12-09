import 'package:fbooks/application/library/local_publication_importer.dart';

enum AudioBatchMode { newBook, existingBook, separate }

class AudioImportPlan {
  const AudioImportPlan({
    required this.mode,
    required this.candidates,
    this.title,
    this.targetId,
  });
  final AudioBatchMode mode;
  final List<LocalPublicationCandidate> candidates;
  final String? title;
  final String? targetId;
}

/// 数字片段按数值比较，避免 1、10、2；不凭文件名推断书籍身份。
int compareAudioFileNames(String left, String right) {
  final a = RegExp(r'\d+|\D+').allMatches(left).map((m) => m[0]!).toList();
  final b = RegExp(r'\d+|\D+').allMatches(right).map((m) => m[0]!).toList();
  for (var i = 0; i < a.length && i < b.length; i++) {
    final x = BigInt.tryParse(a[i]);
    final y = BigInt.tryParse(b[i]);
    final order = x != null && y != null
        ? x.compareTo(y)
        : a[i].toLowerCase().compareTo(b[i].toLowerCase());
    if (order != 0) return order;
  }
  final length = a.length.compareTo(b.length);
  return length != 0 ? length : left.compareTo(right);
}
