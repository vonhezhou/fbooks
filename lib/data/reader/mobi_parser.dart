// unseal 1.3.0 的公开整书接口在生成目录前已删除 KF8 aid。
// 此文件集中使用固定版本的 MOBI 内部解析组件，先收集全部目标再生成标记。
// ignore_for_file: implementation_imports

import 'dart:typed_data';

import 'package:unseal/mobi.dart';
import 'package:unseal/src/features/mobi/header/mobi_layout.dart';
import 'package:unseal/src/features/mobi/header/pdb_header.dart';
import 'package:unseal/src/features/mobi/reader/mobi8_markup.dart';
import 'package:unseal/src/features/mobi/reader/mobi8_resources.dart';
import 'package:unseal/src/features/mobi/reader/mobi8_structure.dart';
import 'package:unseal/src/features/mobi/reader/mobi_text.dart';

MobiBook parseMobiForFlow(Uint8List bytes) {
  final pdb = PdbHeader.parse(bytes);
  final layout = parseMobiLayout(pdb, '');
  final header = layout.header;
  // EXTH 122 为 Kindle 固定版式声明，当前流式适配器无法保留其页内布局。
  if (header.exth?.string(122)?.trim().toLowerCase() == 'true') {
    throw const FormatException('Fixed-layout MOBI is unsupported');
  }
  if (layout.textOffset + header.textRecordCount > pdb.count) {
    throw const FormatException('MOBI text records are truncated');
  }
  if (!layout.isKf8) return parseMobiBook(bytes);
  if (header.encryptionType != 0) {
    throw const FormatException('Encrypted KF8 is unsupported');
  }
  final rawText = extractMobiText(
    recordAt: pdb.record,
    recordCount: pdb.count,
    textOffset: layout.textOffset,
    header: header,
    huffOffsetOverride: layout.huffOffsetOverride,
  );
  final structure = Mobi8Structure.read(
    pdb: pdb,
    header: header,
    textOffset: layout.textOffset,
    rawText: rawText,
  );
  // 目录和后续章节中的回链都可能指向先前章节，必须先收集完整目标集合。
  structure.buildToc();
  for (final part in structure.partBytes) {
    structure.updateInternalLinks(part);
  }
  final assembly = Mobi8MarkupAssembler(
    header: header,
    structure: structure,
    resources: Mobi8Resources.extract(
      pdb: pdb,
      resourceOffsets: layout.resourceOffsets,
    ),
  ).assemble();
  final namedCover = assembly.images
      .where((image) => image.name == assembly.coverName)
      .firstOrNull;
  final cover =
      namedCover ??
      readMobiCoverRecord(
        pdb,
        header.firstImageIndex,
        header.exth?.coverOffset,
      ) ??
      BinaryFile.empty();
  return MobiBook(
    navigation: assembly.navigation,
    files: Files(
      images: assembly.images,
      css: assembly.css,
      html: assembly.html,
      fonts: assembly.fonts,
      others: _kf8Media(pdb, layout.resourceOffsets),
    ),
    cover: cover,
    header: header,
    format: BookFormat.azw3,
  );
}

// unseal 会跳过 AUDI/VIDE。编号与图片、字体共用，混合版两个资源区连续计数。
List<BinaryFile> _kf8Media(PdbHeader pdb, List<(int, int)> ranges) {
  final media = <BinaryFile>[];
  var index = 0;
  for (final (start, end) in ranges) {
    for (var i = start; i < end && i < pdb.count; i++) {
      index++;
      final record = pdb.record(i);
      if (record.length < 12) continue;
      final kind = switch (ByteData.sublistView(record).getUint32(0)) {
        0x41554449 => 'audio', // AUDI
        0x56494445 => 'video', // VIDE
        _ => null,
      };
      if (kind == null) continue;
      final offset = ByteData.sublistView(record).getUint32(4);
      if (offset < 12 || offset >= record.length) continue;
      final name = index.toRadixString(32);
      media.add(
        BinaryFile(
          name: name,
          path: name,
          type: kind,
          content: Uint8List.sublistView(record, offset),
        ),
      );
    }
  }
  return media;
}
