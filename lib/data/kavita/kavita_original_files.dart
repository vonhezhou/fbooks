import 'dart:async';
import 'dart:isolate';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/reader/comic_page_index.dart';
import 'package:fbooks/application/sources/source_catalog.dart';
import 'package:fbooks/data/reader/epub_flow_converter.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:path/path.dart' as path;
import 'package:pdfrx/pdfrx.dart';

/// 传输 ZIP 只按目录清单选择唯一原件，不使用条目路径写入文件系统。
Future<File> extractKavitaOriginal(
  File transport,
  CatalogOriginalFile original,
  Directory root,
  MansouImportCancellation cancellation,
) async {
  final result = await _fileWorker(
    'extract',
    transport.path,
    original,
    root.path,
    null,
    cancellation,
  );
  return File(result!);
}

Future<String> _extract(
  String transportPath,
  CatalogOriginalFile original,
  String rootPath,
) async {
  final input = InputFileStream(transportPath);
  Archive? archive;
  try {
    final names = <String>{};
    var total = 0;
    var count = 0;
    for (final header in ZipDirectory().headers(
      input.subset(position: 0),
      files: true,
    )) {
      count++;
      total += header.uncompressedSize;
      final name = header.filename;
      if (count > 4096 ||
          total > original.transportBytes ||
          header.uncompressedSize < 0 ||
          name.contains('\\') ||
          name.contains(':') ||
          name.startsWith('/') ||
          name.contains('\u0000') ||
          path.posix.split(name).contains('..') ||
          !names.add(path.posix.normalize(name)) ||
          (header.externalFileAttributes >> 16) & 0xf000 == 0xa000 ||
          header.generalPurposeBitFlag & 1 != 0) {
        throw const FormatException('Invalid Kavita transport archive');
      }
    }
    input.position = 0;
    archive = ZipDecoder().decodeStream(input, verify: true);
    final matches = archive.files
        .where(
          (e) => e.isFile && path.posix.basename(e.name) == original.fileName,
        )
        .toList();
    if (matches.length != 1 ||
        matches.single.size != original.byteLength ||
        matches.single.isSymbolicLink) {
      throw const FormatException(
        'Kavita archive original is ambiguous or incomplete',
      );
    }
    final result = File(
      path.join(rootPath, 'original${path.extension(original.fileName)}'),
    );
    final output = OutputFileStream(result.path);
    try {
      matches.single.writeContent(output);
    } finally {
      await output.close();
    }
    if (await result.length() != original.byteLength) {
      throw const FormatException('Incomplete Kavita original');
    }
    return result.path;
  } finally {
    await archive?.clear();
    await input.close();
  }
}

Future<void> validateKavitaOriginal(
  CatalogBook book,
  File file,
  MansouImportCancellation cancellation,
) => validateDownloadedOriginal(book.format, file, cancellation);

Future<void> validateDownloadedOriginal(
  PublicationFormat format,
  File file,
  MansouImportCancellation cancellation,
) async {
  cancellation.check();
  if (format != PublicationFormat.pdf) {
    await _fileWorker('validate', file.path, null, null, format, cancellation);
    return;
  }
  await _validate(format, file);
  cancellation.check();
}

Future<void> _validate(PublicationFormat format, File file) async {
  if (format == PublicationFormat.epub) {
    await EpubFlowConverter().useFile(file, (conversion) async {});
    return;
  }
  if (format == PublicationFormat.pdf) {
    await pdfrxFlutterInitialize();
    final document = await PdfDocument.openFile(file.path);
    try {
      if (document.pages.isEmpty) throw const FormatException('Empty PDF');
    } finally {
      await document.dispose();
    }
    return;
  }
  if (format == PublicationFormat.comicArchive) {
    final input = InputFileStream(file.path);
    Archive? archive;
    try {
      archive = ZipDecoder().decodeStream(input, verify: true);
      if (ComicPageIndex.fromEntryNames(
        archive.files.where((e) => e.isFile).map((e) => e.name),
      ).isEmpty) {
        throw const FormatException('Comic archive has no readable pages');
      }
    } finally {
      await archive?.clear();
      await input.close();
    }
    return;
  }
  throw const FormatException('Unsupported Kavita original');
}

// 归档解压与预检在独立 worker 中执行，取消后等 worker 真正退出再清理临时文件。
Future<String?> _fileWorker(
  String operation,
  String input,
  CatalogOriginalFile? original,
  String? root,
  PublicationFormat? format,
  MansouImportCancellation cancellation,
) async {
  cancellation.check();
  final port = ReceivePort();
  final result = Completer<String?>();
  final exited = Completer<void>();
  final subscription = port.listen((message) {
    if (message == null) {
      if (!exited.isCompleted) exited.complete();
      if (!result.isCompleted) {
        result.completeError(
          StateError('Kavita original worker exited before completion'),
        );
      }
    } else if (!result.isCompleted) {
      if (message is List && message.isNotEmpty && message[0] == 'ok') {
        result.complete(message[1] as String?);
      } else if (message is List && message.isNotEmpty && message[0] == 'io') {
        result.completeError(
          const FileSystemException('Kavita original file operation failed'),
        );
      } else {
        result.completeError(
          const FormatException('Invalid Kavita original or transport archive'),
        );
      }
    }
  });
  Isolate? worker;
  try {
    worker = await Isolate.spawn(
      _workerMain,
      (port.sendPort, operation, input, original, root, format),
      onError: port.sendPort,
      onExit: port.sendPort,
    );
    return await Future.any([
      result.future,
      cancellation.whenCancelled.then<String?>(
        (_) => throw const MansouImportCancelled(),
      ),
    ]);
  } finally {
    worker?.kill(priority: Isolate.immediate);
    if (worker != null) await exited.future;
    await subscription.cancel();
    port.close();
  }
}

void _workerMain(
  (SendPort, String, String, CatalogOriginalFile?, String?, PublicationFormat?)
  args,
) async {
  final (port, operation, input, original, root, format) = args;
  try {
    String? value;
    if (operation == 'extract') {
      value = await _extract(input, original!, root!);
    } else {
      await _validate(format!, File(input));
    }
    port.send(['ok', value]);
  } on FileSystemException {
    port.send(['io']);
  } catch (_) {
    port.send(['format']);
  }
}
