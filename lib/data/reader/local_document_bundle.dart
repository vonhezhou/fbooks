import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive_io.dart';
import 'package:fbooks/data/reader/epub_style_resolver.dart';
import 'package:fbooks/data/reader/html_flow_book.dart';
import 'package:fbooks/data/reader/markdown_flow_book.dart';
import 'package:fbooks/data/reader/markup_document.dart';
import 'package:fbooks/data/reader/local_svg_image.dart';
import 'package:path/path.dart' as path;

const _manifestName = 'fbooks-document.json';

String documentResourceMime(String name) =>
    switch (path.posix.extension(name).toLowerCase()) {
      '.png' => 'image/png',
      '.jpg' || '.jpeg' => 'image/jpeg',
      '.gif' => 'image/gif',
      '.webp' => 'image/webp',
      '.bmp' => 'image/bmp',
      '.svg' => 'image/svg+xml',
      '.ttf' => 'font/ttf',
      '.otf' => 'font/otf',
      '.css' => 'text/css',
      _ => 'application/octet-stream',
    };

/// 每个被引用文件先快照，再从快照生成单一托管包。
Future<String> createLocalDocumentBundle({
  required String rootPath,
  required String entryPath,
  required String temporaryPath,
  Future<Uint8List?> Function(String relative)? readResource,
}) async {
  final root = await Directory(rootPath).resolveSymbolicLinks();
  final entry = await File(entryPath).resolveSymbolicLinks();
  if (!path.isWithin(root, entry) || !isMarkupPath(entry)) {
    throw const FormatException(
      'Entry must be a document within the selected directory',
    );
  }
  final entryName = path
      .relative(entry, from: root)
      .split(path.separator)
      .join('/');
  final snapshot = Directory(path.join(temporaryPath, 'content'));
  await snapshot.create(recursive: true);
  final copied = <String>{};

  Future<Uint8List?> read(String relative) async {
    final target = File(
      path.join(snapshot.path, path.fromUri(Uri(path: relative))),
    );
    if (copied.contains(relative)) return target.readAsBytes();
    try {
      // 授权目录提供方与本地文件共用引用解析，不枚举或复制无关资源。
      if (readResource != null) {
        if (path.posix.isAbsolute(relative) ||
            path.posix.normalize(relative) != relative ||
            relative.startsWith('../') ||
            relative.contains('\\')) {
          return null;
        }
        final bytes = await readResource(relative);
        if (bytes == null) return null;
        await target.parent.create(recursive: true);
        await target.writeAsBytes(bytes);
        copied.add(relative);
        return bytes;
      }
      final source = await File(
        path.join(root, path.fromUri(Uri(path: relative))),
      ).resolveSymbolicLinks();
      if (!path.isWithin(root, source)) return null;
      if (await FileSystemEntity.type(source) != FileSystemEntityType.file) {
        return null;
      }
      final bytes = await File(source).readAsBytes();
      await target.parent.create(recursive: true);
      await target.writeAsBytes(bytes);
      copied.add(relative);
      return bytes;
    } on FileSystemException catch (error) {
      if (error.osError?.errorCode == 2) return null;
      rethrow;
    }
  }

  final documents = <String>[entryName];
  final styles = <String>{};
  final visited = <String>{entryName};
  for (var index = 0; index < documents.length; index++) {
    final name = documents[index];
    final bytes = await read(name);
    if (bytes == null) {
      if (index == 0) {
        throw const FormatException('Entry document is unavailable');
      }
      continue;
    }
    final content = MarkupDocument(
      decodeMarkupText(bytes, declarations: !isMarkdownPath(name)),
      isMarkdown: isMarkdownPath(name),
    );
    for (final image in content.document.body!.querySelectorAll(
      'img[src], image',
    )) {
      final reference =
          image.attributes['src'] ??
          image.attributes.entries
              .where(
                (entry) =>
                    entry.key.toString() == 'xlink:href' || entry.key == 'href',
              )
              .firstOrNull
              ?.value;
      final resource = resolveDocumentPath(name, reference);
      if (resource != null && resource != name) {
        final bytes = await read(resource);
        if (bytes != null &&
            (documentResourceMime(resource) == 'image/svg+xml' ||
                looksLikeSvg(bytes))) {
          try {
            for (final reference in LocalSvgImage(
              bytes,
            ).rasterReferences.toSet()) {
              final nested = resolveDocumentPath(resource, reference);
              if (nested != null) await read(nested);
            }
          } on FormatException {
            // 原始资源仍随包保留，阅读时显示明确的图片失败状态。
          }
        }
      }
    }
    for (final link in content.document.body!.querySelectorAll('a[href]')) {
      final target = resolveDocumentPath(name, link.attributes['href']);
      if (target != null && isMarkupPath(target) && visited.add(target)) {
        documents.add(target);
      }
    }
    await EpubStyleResolver(
      resolvePath: resolveDocumentPath,
      readCss: (target) async {
        final bytes = await read(target);
        if (bytes != null) styles.add(target);
        return bytes == null ? null : decodeMarkupText(bytes);
      },
      readResource: (target) async {
        final bytes = await read(target);
        return bytes == null
            ? null
            : (bytes: bytes, mimeType: documentResourceMime(target));
      },
    ).resolve(content.document, name);
  }
  documents.removeWhere((document) => !copied.contains(document));
  final manifest = File(path.join(temporaryPath, _manifestName));
  await manifest.writeAsString(
    jsonEncode({
      'version': 1,
      'entry': entryName,
      'format': isMarkdownPath(entryName) ? 'markdown' : 'html',
      'documents': documents,
      'styles': styles.toList(),
    }),
  );
  final output = path.join(temporaryPath, 'document.fbooksdoc');
  final encoder = ZipFileEncoder()..create(output);
  try {
    await encoder.addFile(manifest, _manifestName);
    for (final relative in copied) {
      await encoder.addFile(
        File(path.join(snapshot.path, path.fromUri(Uri(path: relative)))),
        'content/$relative',
      );
    }
  } finally {
    await encoder.close();
  }
  return output;
}

Future<HtmlFlowBook> openLocalDocumentBundle(
  String filePath, {
  required bool isMarkdown,
  Uint8List? sourceBytes,
}) async {
  final bytes = sourceBytes ?? await File(filePath).readAsBytes();
  final zipped =
      bytes.length >= 4 &&
      bytes[0] == 0x50 &&
      bytes[1] == 0x4b &&
      (bytes[2] == 3 && bytes[3] == 4 || bytes[2] == 5 && bytes[3] == 6);
  if (!zipped) {
    final source = decodeMarkupText(bytes, declarations: !isMarkdown);
    if (isMarkdown) return parseMarkdownForFlow(source);
    return _book(
      {'index.html': bytes},
      ['index.html'],
      const [],
      isMarkdown: false,
    );
  }
  final bundle = decodeLocalDocumentBundle(bytes, isMarkdown: isMarkdown);
  return _book(
    bundle.files,
    bundle.documents,
    bundle.styles,
    isMarkdown: isMarkdown,
  );
}

({Map<String, Uint8List> files, List<String> documents, List<String> styles})
decodeLocalDocumentBundle(Uint8List bytes, {required bool isMarkdown}) {
  final archive = ZipDecoder().decodeBytes(bytes, verify: true);
  try {
    final seen = <String>{};
    final files = <String, Uint8List>{};
    Uint8List? manifestBytes;
    for (final entry in archive.files) {
      if (entry.isSymbolicLink) {
        throw const FormatException('Linked bundle entry');
      }
      if (!entry.isFile) continue;
      final name = entry.name;
      if (entry.isSymbolicLink ||
          !seen.add(name) ||
          name.contains('\\') ||
          path.posix.normalize(name) != name ||
          path.posix.isAbsolute(name) ||
          name.startsWith('../')) {
        throw const FormatException('Invalid document bundle entry');
      }
      if (name == _manifestName) {
        manifestBytes = Uint8List.fromList(entry.content);
      } else if (name.startsWith('content/')) {
        files[name.substring('content/'.length)] = Uint8List.fromList(
          entry.content,
        );
      } else {
        throw const FormatException('Unknown document bundle entry');
      }
    }
    if (manifestBytes == null) {
      throw const FormatException('Missing document bundle manifest');
    }
    final manifest = jsonDecode(utf8.decode(manifestBytes));
    if (manifest is! Map<String, dynamic>) {
      throw const FormatException('Invalid bundle manifest');
    }
    final documents = _stringList(manifest['documents']);
    final styles = _stringList(manifest['styles']);
    if (manifest['version'] != 1 ||
        manifest['format'] != (isMarkdown ? 'markdown' : 'html') ||
        documents.isEmpty ||
        documents.first != manifest['entry'] ||
        documents.toSet().length != documents.length ||
        styles.any((style) => !files.containsKey(style)) ||
        documents.any(
          (document) => !isMarkupPath(document) || !files.containsKey(document),
        )) {
      throw const FormatException('Invalid document bundle manifest');
    }
    return (files: files, documents: documents, styles: styles);
  } finally {
    archive.clear();
  }
}

List<String> _stringList(Object? value) {
  if (value is! List || value.any((entry) => entry is! String)) {
    throw const FormatException('Invalid document manifest list');
  }
  return value.cast<String>();
}

HtmlFlowBook _book(
  Map<String, Uint8List> files,
  List<String> documents,
  List<String> styles, {
  required bool isMarkdown,
}) {
  final sources = <MapEntry<String, String>>[];
  final navigation = <({String title, String reference})>[];
  MarkupDocument? entry;
  for (final name in documents) {
    final content = MarkupDocument(
      decodeMarkupText(files[name]!, declarations: !isMarkdownPath(name)),
      isMarkdown: isMarkdownPath(name),
    );
    entry ??= content;
    sources.add(MapEntry(name, content.document.outerHtml));
    for (final heading in content.headings) {
      navigation.add((
        title: heading.title,
        reference: Uri(
          path: path.posix.relative(
            name,
            from: path.posix.dirname(documents.first),
          ),
          fragment: heading.anchor,
        ).toString(),
      ));
    }
  }
  return HtmlFlowBook(
    formatKey: isMarkdown ? 'markdown' : 'html',
    files: sources,
    inspection: entry!.inspection,
    navigation: navigation,
    resolvePath: resolveDocumentPath,
    styles: {for (final name in styles) name: decodeMarkupText(files[name]!)},
    resources: {
      for (final file in files.entries.where(
        (file) => !documents.contains(file.key),
      ))
        file.key: (bytes: file.value, mimeType: documentResourceMime(file.key)),
    },
  );
}
