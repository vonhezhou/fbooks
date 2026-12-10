import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:fbooks/data/reader/epub_source_snapshots.dart';
import 'package:fbooks/domain/reading/annotation_anchor_proof.dart';
import 'package:logging/logging.dart';
import 'package:pdfrx/pdfrx.dart';

typedef PdfReadingSourceFactory = Future<PdfReadingSource> Function(
  File source,
);

/// 摘要与 PDFium 始终消费同一份固定磁盘输入；按需读取，不把整份 PDF 保留在 Dart 内存。
class PdfReadingSource {
  PdfReadingSource._(this._snapshot, this._input, this.length);
  final EpubSourceSnapshot _snapshot;
  final RandomAccessFile _input;
  final int length;
  Future<void> _reads = Future.value();
  Future<void>? _closing;
  bool _adopted = false;

  static Future<PdfReadingSource> open(
    File source, {
    EpubSourceSnapshots? snapshots,
  }) async {
    final snapshot =
        await (snapshots ??
                EpubSourceSnapshots(
                  Directory(
                    '${Directory.systemTemp.path}/fbooks-pdf-inputs-v1',
                  ),
                ))
            .open(source, maxArchiveBytes: null, snapshotName: 'source.pdf');
    RandomAccessFile? input;
    try {
      input = await snapshot.file.open();
      return PdfReadingSource._(snapshot, input, await input.length());
    } catch (_) {
      try {
        await input?.close();
      } finally {
        await snapshot.close();
      }
      rethrow;
    }
  }

  AnnotationSourceIdentity? get identity => _closing == null
      ? AnnotationSourceIdentity(
          scope: 'original-file',
          sha256: _snapshot.digest,
        )
      : null;

  late final PdfDocumentRef documentRef = PdfDocumentRefByLoader((_) async {
    _adopted = true;
    try {
      await pdfrxFlutterInitialize();
      return await PdfDocument.openCustom(
        fileSize: length,
        read: read,
        sourceName: _snapshot.file.uri.toString(),
        useProgressiveLoading: true,
        onDispose: () => unawaited(
          close().catchError((Object error, StackTrace stack) {
            Logger('reader.pdf').warning(
              'Unable to release PDF input snapshot',
              error.runtimeType,
              stack,
            );
          }),
        ),
      );
    } catch (_) {
      await close();
      rethrow;
    }
  }, key: PdfDocumentRefKey(_snapshot.file.uri.toString()));

  /// PDFium 可并发请求不同偏移；串行化同一文件句柄的位置操作。
  Future<int> read(Uint8List buffer, int position, int size) {
    if (_closing != null) {
      return Future.error(StateError('PDF input is closed'));
    }
    if (position < 0 ||
        size < 0 ||
        size > buffer.length ||
        position + size > length) {
      return Future.error(RangeError('PDF read exceeds fixed input'));
    }
    final result = Completer<int>();
    _reads = _reads.then((_) async {
      try {
        await _input.setPosition(position);
        var offset = 0;
        while (offset < size) {
          final count = await _input.readInto(buffer, offset, size);
          if (count == 0) {
            throw const FileSystemException('PDF snapshot truncated');
          }
          offset += count;
        }
        result.complete(size);
      } catch (error, stack) {
        result.completeError(error, stack);
      }
    });
    return result.future;
  }

  /// 还未交给原生加载器的输入由 Provider 释放；接管后等原生 dispose 回调。
  Future<void> releaseIfUnused() async {
    if (!_adopted) await close();
  }

  Future<void> close() => _closing ??= _close();
  Future<void> _close() async {
    await _reads;
    try {
      await _input.close();
    } finally {
      await _snapshot.close();
    }
  }
}
