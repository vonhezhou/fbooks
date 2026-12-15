import 'dart:io' as io;
import 'dart:math';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:fbooks/application/reader/comic_page_index.dart';
import 'package:fbooks/application/remote_files/remote_file_source.dart';
import 'package:fbooks/data/reader/archive_text_decoder.dart';
import 'package:fbooks/domain/reading/comic_archive_file_name_encoding.dart';
import 'package:fbooks/domain/reading/comic_document.dart';

typedef ReadSlice = Future<Uint8List> Function(int offset, int length);

int _u16(ByteData data, int offset) => data.getUint16(offset, Endian.little);
int _u32(ByteData data, int offset) => data.getUint32(offset, Endian.little);

class RemoteCbz {
  RemoteCbz._(this.digest, this._ends, this._entries, this._pages);
  final List<ComicPageDescriptor> _pages;
  final String digest;
  final Map<int, int> _ends;
  final Map<String, ZipFileHeader> _entries;

  static Future<String> localDigest(io.File file) async {
    final input = await file.open();
    try {
      return (await open(await input.length(), (offset, length) async {
        await input.setPosition(offset);
        return input.read(length);
      })).digest;
    } finally {
      await input.close();
    }
  }

  // 只接受单卷普通 ZIP。ZIP64、加密及不支持的压缩方式交给完整下载。
  static Future<RemoteCbz> open(
    int size,
    ReadSlice read, {
    ComicArchiveFileNameEncoding? encoding,
  }) async {
    if (size < 22) throw RemoteFileFailure.invalidFile;
    final start = max(0, size - 65557);
    final tail = await read(start, size - start);
    final data = ByteData.sublistView(tail);
    for (var i = tail.length - 22; i >= 0; i--) {
      if (_u32(data, i) != 0x06054b50 ||
          i + 22 + _u16(data, i + 20) != tail.length) {
        continue;
      }
      final count = _u16(data, i + 10);
      final length = _u32(data, i + 12);
      final offset = _u32(data, i + 16);
      if (_u32(data, i + 4) != 0 ||
          _u16(data, i + 8) != count ||
          count == 0 ||
          count == 65535 ||
          length < count * 46 ||
          length > 8 << 20 ||
          offset + length != start + i) {
        throw RemoteFileFailure.invalidFile;
      }
      final bytes = offset >= start
          ? Uint8List.sublistView(tail, offset - start, i)
          : await read(offset, length);
      final stream = InputMemoryStream(bytes);
      final headers = <ZipFileHeader>[];
      for (var j = 0; j < count; j++) {
        if (stream.length < 46 ||
            stream.readUint32() != ZipFileHeader.signature) {
          throw RemoteFileFailure.invalidFile;
        }
        final at = stream.position;
        final central = ByteData.sublistView(bytes, at);
        final end =
            at + 42 + _u16(central, 24) + _u16(central, 26) + _u16(central, 28);
        if (end > bytes.length) throw RemoteFileFailure.invalidFile;
        final header = ZipFileHeader();
        try {
          header.read(stream);
        } on FormatException {
          throw RemoteFileFailure.invalidFile;
        }
        if (stream.position != end ||
            header.diskNumberStart != 0 ||
            header.localHeaderOffset < 0 ||
            header.compressedSize < 0 ||
            header.localHeaderOffset > offset - 30 - header.compressedSize ||
            header.generalPurposeBitFlag & 1 != 0) {
          throw RemoteFileFailure.invalidFile;
        }
        headers.add(header);
      }
      if (stream.length != 0) throw RemoteFileFailure.invalidFile;
      final selected =
          encoding == null || encoding == ComicArchiveFileNameEncoding.auto
          ? ArchiveTextDecoder.detectEntryNameEncoding(
              headers.map((h) => h.filename),
            )
          : encoding;
      final entries = <String, ZipFileHeader>{};
      for (final header in headers) {
        final name = selected == null
            ? header.filename
            : ArchiveTextDecoder.decodeEntryName(header.filename, selected);
        if (name.endsWith('/')) continue;
        if (entries.containsKey(name)) throw RemoteFileFailure.invalidFile;
        entries[name] = header;
      }
      final pages = ComicPageIndex.fromEntryNames(entries.keys);
      if (pages.isEmpty) throw RemoteFileFailure.invalidFile;
      for (final page in pages) {
        final h = entries[page.name]!;
        if (!const {0, 8}.contains(h.compressionMethod) ||
            h.compressedSize <= 0 ||
            h.compressedSize > 64 << 20 ||
            h.uncompressedSize <= 0 ||
            h.uncompressedSize > 64 << 20) {
          throw RemoteFileFailure.invalidFile;
        }
      }
      // 中央目录顺序、阅读顺序与物理顺序可以不同。非图片条目也参与划定边界。
      final offsets = headers.map((h) => h.localHeaderOffset).toList()..sort();
      final ends = <int, int>{};
      var end = offset;
      for (final start in offsets.reversed) {
        if (end - start < 30) throw RemoteFileFailure.invalidFile;
        ends[start] = end;
        end = start;
      }
      return RemoteCbz._(
        sha256.convert(bytes).toString(),
        ends,
        entries,
        pages,
      );
    }
    throw RemoteFileFailure.invalidFile;
  }

  ComicDocument document(String id) =>
      ComicPageIndex.archiveDocument(id, _pages, (name) {
        final h = _entries[name]!;
        return (crc: h.crc32, size: h.uncompressedSize);
      });

  bool valid(String name, Uint8List bytes) {
    final h = _entries[name]!;
    return bytes.length == h.uncompressedSize && getCrc32(bytes) == h.crc32;
  }

  Future<Uint8List> page(String name, ReadSlice read) async {
    final h = _entries[name]!;
    final offset = h.localHeaderOffset;
    final span = _ends[offset]! - offset;
    if (span < 30 + h.compressedSize) throw RemoteFileFailure.invalidFile;
    // 常规条目一次取回；长额外字段或较大填充仍先读头，避免额外下载。
    final merge = span <= 64 << 20 && span - h.compressedSize <= 4096;
    final chunk = await read(offset, merge ? span : 30);
    final header = ByteData.sublistView(chunk);
    if (_u32(header, 0) != 0x04034b50 ||
        _u16(header, 6) != h.generalPurposeBitFlag ||
        _u16(header, 8) != h.compressionMethod) {
      throw RemoteFileFailure.invalidFile;
    }
    final start = 30 + _u16(header, 26) + _u16(header, 28);
    if (start > span - h.compressedSize) {
      throw RemoteFileFailure.invalidFile;
    }
    final compressed = merge
        ? Uint8List.sublistView(chunk, start, start + h.compressedSize)
        : await read(offset + start, h.compressedSize);
    var bytes = compressed;
    if (h.compressionMethod == 8) {
      // 分块限制实际解压输出，不能只相信远端目录声明的长度。
      final output = Uint8List(h.uncompressedSize);
      var written = 0;
      final chunks = Stream<List<int>>.fromIterable([
        for (var i = 0; i < compressed.length; i += 8192)
          Uint8List.sublistView(
            compressed,
            i,
            min(i + 8192, compressed.length),
          ),
      ]);
      await for (final block in io.ZLibDecoder(raw: true).bind(chunks)) {
        if (block.length > output.length - written) {
          throw RemoteFileFailure.invalidFile;
        }
        output.setRange(written, written + block.length, block);
        written += block.length;
      }
      if (written != output.length) throw RemoteFileFailure.invalidFile;
      bytes = output;
    }
    if (!valid(name, bytes)) throw RemoteFileFailure.changed;
    return bytes;
  }
}
