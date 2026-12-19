// macOS 离线对照：dart tool/probe_epub_webkit.dart 书籍.epub [从零开始的 spine 序号]
import 'dart:convert';
import 'dart:io';

import 'package:fbooks/data/reader/epub_flow_converter.dart';
import 'package:fbooks/data/reader/epub_source_snapshots.dart';

Future<void> main(List<String> args) async {
  if (args.isEmpty || args.length > 2 || !Platform.isMacOS) {
    stderr.writeln(
      'macOS: dart tool/probe_epub_webkit.dart book.epub [spineIndex]',
    );
    exitCode = 64;
    return;
  }
  final index = args.length == 2 ? int.parse(args.last) : 0;
  final snapshot = await EpubSourceSnapshots.temporary().open(File(args.first));
  try {
    final converter = EpubFlowConverter();
    try {
      await converter.useWebChapter(snapshot.file, index, (chapter) async {
        final script = Platform.script.resolve(
          'probe_epub_vertical_webkit.swift',
        );
        final process = await Process.start('swift', [
          '-swift-version',
          '6',
          script.toFilePath(),
          chapter.isFixedLayout ? '--fixed' : '--archive',
          chapter.location.toString(),
        ]);
        final errors = stderr.addStream(process.stderr);
        var requests = 0;
        var bytes = 0;
        try {
          await for (final line
              in process.stdout
                  .transform(utf8.decoder)
                  .transform(const LineSplitter())) {
            if (!line.startsWith('GET ')) {
              stdout.writeln(line);
              continue;
            }
            // 仅供探针使用。WebKit 只发资源地址，永远拿不到书籍或快照路径。
            if (++requests > EpubFlowConverter.maxEntries) {
              throw const FormatException('Resource request budget exceeded');
            }
            final result = chapter.read(Uri.parse(line.substring(4)));
            if (result == null) {
              process.stdin.writeln('-');
            } else {
              bytes += result.bytes.length;
              if (bytes > EpubFlowConverter.maxExpandedBytes) {
                throw const FormatException('Resource byte budget exceeded');
              }
              process.stdin.writeln(
                '${result.mimeType} ${base64Encode(result.bytes)}',
              );
            }
            await process.stdin.flush();
          }
          if (await process.exitCode != 0) {
            throw const FormatException('WebKit failed');
          }
          stdout.writeln('resources=$requests bytes=$bytes');
        } finally {
          process.kill();
          await process.stdin.close();
          await errors;
        }
      });
    } on Exception catch (error) {
      stderr.writeln('WebKit: ${error.runtimeType}');
      await converter.useFile(snapshot.file, (conversion) async {
        if (index < 0 ||
            index >= conversion.book.document('probe').chapters.length) {
          throw const FormatException('No matching Flutter chapter');
        }
        final chapter = await conversion.book.chapter(index);
        stdout.writeln(
          'fallback=Flutter chapter=${chapter.index} textLength=${chapter.text.length}',
        );
      });
      exitCode = 1;
    }
  } finally {
    await snapshot.close();
  }
}
