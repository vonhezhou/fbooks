import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:epub_pro/epub_pro.dart';
import 'package:fbooks/data/reader/epub_resource_path.dart';
import 'package:path/path.dart' as path;

/// 没有可用目录且无法确定正文顺序时，重试同一原件无效。
class EpubNavigationException extends FormatException {
  const EpubNavigationException(super.message);
}

Future<EpubBookRef> openEpubBook(Uint8List bytes) async {
  final archive = ZipDecoder().decodeBytes(bytes);
  try {
    return await openEpubArchive(archive);
  } catch (_) {
    await archive.clear();
    rethrow;
  }
}

/// 目录可选，但不能猜测阅读顺序或把未列入 spine 的资源当成正文。
Future<EpubBookRef> openEpubArchive(Archive archive) async {
  final book = await EpubReader.openArchive(archive, allowSpineFallback: true);
  if (book.schema!.navigation == null &&
      !book.getChapters().any((chapter) => hasEpubChapter(book, chapter.contentFileName))) {
    throw const EpubNavigationException('No readable EPUB spine');
  }
  return book;
}

bool hasEpubChapter(EpubBookRef book, String? href) {
  final name = resolveEpubPath('book.opf', href);
  if (name == null || !book.content!.html.containsKey(href)) return false;
  final file = book.epubArchive.findFile(
    path.posix.join(book.schema!.contentDirectoryPath ?? '', name),
  );
  return file != null && file.isFile && file.size > 0;
}
