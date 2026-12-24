// ignore_for_file: implementation_imports

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:unseal/src/features/mobi/header/mobi_layout.dart';
import 'package:unseal/src/features/mobi/header/pdb_header.dart';
import 'package:unseal/src/features/mobi/reader/mobi_text.dart';

/// 保持已有 KF8 骨架、分片长度与资源编号，仅改写首章片段和空资源记录。
Uint8List kf8MediaFixture({
  required String markup,
  required Uint8List audio,
  required Uint8List video,
  Uint8List? image,
}) {
  final bytes = File('test/fixtures/mobi/kf8-navigation.azw3')
      .readAsBytesSync();
  final pdb = PdbHeader.parse(bytes);
  final layout = parseMobiLayout(pdb, '');
  final text = extractMobiText(
    recordAt: pdb.record,
    recordCount: pdb.count,
    textOffset: layout.textOffset,
    header: layout.header,
  );
  final prefix = latin1.decode(text.sublist(0, 1024));
  final start = prefix.indexOf('<div class="titlepage" aid="1">');
  final end = prefix.indexOf('<?xml', start);
  final fragment = utf8.encode('<div aid="1">$markup</div>');
  if (start < 0 || fragment.length > end - start) {
    throw ArgumentError('Invalid KF8 fixture fragment');
  }
  text.fillRange(start, end, 32);
  text.setRange(start, start + fragment.length, fragment);
  final records = List.generate(pdb.count, pdb.record);
  final header = ByteData.sublistView(records.first);
  header.setUint16(0, 1);
  header.setUint16(0xf2, 0);
  for (var i = 0; i < layout.header.textRecordCount; i++) {
    records[i + 1] = Uint8List.sublistView(
      text,
      i * 4096,
      ((i + 1) * 4096).clamp(0, text.length),
    );
  }

  Uint8List resource(String magic, int offset, Uint8List payload) {
    final record = Uint8List(16 + payload.length);
    record.setRange(0, 4, ascii.encode(magic));
    ByteData.sublistView(record).setUint32(4, offset);
    record.setRange(16, record.length, payload);
    return record;
  }

  final base = layout.resourceOffsets.first.$1;
  if (image != null) records[base + 8] = image;
  records[base + 9] = resource('AUDI', 16, audio);
  records[base + 10] = resource('VIDE', 16, video);
  records[base + 11] = resource('AUDI', 0xffffffff, audio);
  final output = BytesBuilder(copy: false);
  final table = Uint8List.sublistView(bytes, 0, pdb.offsets.first);
  output.add(table);
  for (final (i, record) in records.indexed) {
    ByteData.sublistView(table).setUint32(78 + 8 * i, output.length);
    output.add(record);
  }
  return output.takeBytes();
}
