import 'dart:io';
import 'dart:isolate';
import 'dart:async';

import 'package:crypto/crypto.dart';
import 'package:fbooks/data/reader/epub_flow_converter.dart';
import 'package:fbooks/data/reader/epub_source_snapshots.dart';
import 'package:fbooks/data/reader/flow_document_codec.dart';
import 'package:fbooks/domain/reading/converted_flow_book.dart';
import 'package:fbooks/domain/reading/flow_conversion_artifact.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';

class LocalEpubFlowConversion
    implements FlowPublicationConverter, FlowChapterPublicationConverter {
  LocalEpubFlowConversion(
    this.repository, {
    EpubSourceSnapshots? sourceSnapshots,
  }) : sourceSnapshots = sourceSnapshots ?? EpubSourceSnapshots.temporary();

  final FlowConversionArtifactRepository repository;
  final EpubSourceSnapshots sourceSnapshots;
  static const converterVersion = 'fbooks-epub-4/epub_pro-5.6.0';
  static const profileVersion = 1;
  static const chapterConverterVersion =
      '$converterVersion/chapters-2/windows-1';

  @override
  Future<FlowConversionArtifact> convert(
    Publication publication, {
    bool Function()? isCancelled,
  }) async {
    void checkCancelled() {
      if (isCancelled?.call() == true) throw const FlowConversionCancelled();
    }

    checkCancelled();
    final (file, digest, asset) = await _source(publication, checkCancelled);
    final key = FlowConversionKey(
      publicationId: publication.id,
      assetId: asset.id,
      sourceDigest: digest,
      converterVersion: converterVersion,
      profileVersion: profileVersion,
      documentVersion: FlowDocumentCodec.version,
    );
    checkCancelled();
    final cached = await repository.load(key);
    checkCancelled();
    if (cached != null) {
      await _checkSource(file, digest, checkCancelled);
      checkCancelled();
      return cached;
    }
    final artifact = await sourceSnapshots.use(
      file,
      digest,
      checkCancelled,
      (snapshot) => _background(snapshot.path, key),
    );
    checkCancelled();
    await _checkSource(file, digest, checkCancelled);
    checkCancelled();
    await repository.publish(artifact, isCancelled: isCancelled);
    return artifact;
  }

  @override
  Future<FlowChapterConversionArtifact> convertChapters(
    Publication publication, {
    bool Function()? isCancelled,
  }) async {
    void check() {
      if (isCancelled?.call() == true) throw const FlowConversionCancelled();
    }

    check();
    if (repository is! FlowChapterArtifactRepository) {
      throw UnsupportedError('Chapter repository is unavailable');
    }
    final chapterStore = repository as FlowChapterArtifactRepository;
    final (file, digest, asset) = await _source(publication, check);
    check();
    final key = FlowConversionKey(
      publicationId: publication.id,
      assetId: asset.id,
      sourceDigest: digest,
      converterVersion: chapterConverterVersion,
      profileVersion: profileVersion,
      documentVersion: FlowDocumentCodec.version,
    );
    FlowChapterConversionArtifact? artifact;
    try {
      artifact = await chapterStore.openChapters(key);
      check();
      if (artifact == null) {
        await sourceSnapshots.use(
          file,
          digest,
          check,
          (snapshot) => chapterStore.publishChapters(
            key,
            produce: (write) =>
                _backgroundChapters(snapshot.path, key, write, check),
            beforePublish: () => _checkSource(file, digest, check),
            isCancelled: isCancelled,
          ),
        );
        check();
        artifact = await chapterStore.openChapters(key);
        if (artifact == null) {
          throw const FormatException(
            'Published chapter snapshot is unavailable',
          );
        }
      }
      await _checkSource(file, digest, check);
      check();
      return artifact;
    } catch (_) {
      await artifact?.reader.close();
      rethrow;
    }
  }

  Future<(File, String, PublicationAsset)> _source(
    Publication publication,
    void Function() checkCancelled,
  ) async {
    if (publication.format != PublicationFormat.epub) {
      throw UnsupportedError('Only EPUB flow conversion is available');
    }
    final asset = publication.assets
        .where((asset) => asset.kind.isReadableLocalFile)
        .firstOrNull;
    if (asset == null || asset.location.scheme != 'file') {
      throw const FormatException('A local EPUB asset is required');
    }
    final file = File.fromUri(asset.location);
    final digest = await _fingerprint(file, checkCancelled);
    return (file, digest, asset);
  }

  // 命中缓存只做有界流式指纹；不为查询派生产物积累整包字节。
  static Future<String> _fingerprint(
    File file,
    void Function() checkCancelled,
  ) async {
    checkCancelled();
    if (await file.length() > EpubFlowConverter.maxArchiveBytes) {
      throw const FormatException('EPUB archive budget exceeded');
    }
    var count = 0;
    final digest = await sha256
        .bind(
          file.openRead().map((chunk) {
            checkCancelled();
            count += chunk.length;
            if (count > EpubFlowConverter.maxArchiveBytes) {
              throw const FormatException('EPUB archive budget exceeded');
            }
            return chunk;
          }),
        )
        .first;
    checkCancelled();
    return digest.toString();
  }

  static Future<FlowChapterConversionResult> _backgroundChapters(
    String inputPath,
    FlowConversionKey key,
    Future<void> Function(FlowChapter) write,
    void Function() check,
  ) async {
    final events = ReceivePort();
    final messages = StreamIterator<Object?>(events);
    var exited = false;
    Isolate? worker;
    try {
      worker = await Isolate.spawn(
        _runChapterConversion,
        (events.sendPort, inputPath, key),
        onError: events.sendPort,
        onExit: events.sendPort,
        debugName: 'epub-chapter-conversion',
      );
      while (await messages.moveNext()) {
        final event = messages.current;
        if (event == null) exited = true;
        check();
        if (event is (FlowChapter, SendPort)) {
          await write(event.$1);
          check();
          event.$2.send(null);
        } else if (event is FlowChapterConversionResult) {
          return event;
        } else if (event is (Object, StackTrace)) {
          Error.throwWithStackTrace(event.$1, event.$2);
        } else {
          throw StateError(
            'EPUB chapter worker exited without a completed index',
          );
        }
      }
      throw StateError('EPUB chapter worker stopped');
    } finally {
      worker?.kill(priority: Isolate.immediate);
      // 同一事件端口保留结果／退出顺序；收到真正的退出通知后才允许删除磁盘输入。
      if (worker != null && !exited) {
        while (await messages.moveNext()) {
          if (messages.current == null) break;
        }
      }
      await messages.cancel();
      events.close();
    }
  }

  Future<void> _checkSource(
    File file,
    String digest,
    void Function() check,
  ) async {
    if (await _fingerprint(file, check) != digest) {
      throw const FormatException('EPUB source changed during conversion');
    }
  }

  static Future<FlowConversionArtifact> _convert(
    String inputPath,
    FlowConversionKey key,
  ) async {
    return EpubFlowConverter().useFile(File(inputPath), (converted) async {
      final snapshot = await converted.book.snapshot(key.publicationId);
      return FlowConversionArtifact(
        key: key,
        book: snapshot,
        notices: Map.unmodifiable(
          converted.notices.map(
            (chapter, notices) => MapEntry(
              chapter,
              List<String>.unmodifiable(notices.map((notice) => notice.name)),
            ),
          ),
        ),
        unavailableResources: converted.unavailableResources,
      );
    });
  }

  // 只捕获输入快照与版本键，避免后台闭包携带仓储或界面取消回调。
  static Future<FlowConversionArtifact> _background(
    String inputPath,
    FlowConversionKey key,
  ) => Isolate.run(() => _convert(inputPath, key));
}

Future<void> _runChapterConversion(
  (SendPort, String, FlowConversionKey) request,
) async {
  final (events, inputPath, key) = request;
  try {
    final result = await EpubFlowConverter().useFile(File(inputPath), (
      converted,
    ) async {
      final index = await converted.book.snapshotTo(
        key.publicationId,
        writeChapter: (chapter) async {
          final ack = ReceivePort();
          try {
            events.send((chapter, ack.sendPort));
            await ack.first;
          } finally {
            ack.close();
          }
        },
      );
      return FlowChapterConversionResult(
        index: index,
        notices: Map.unmodifiable(
          converted.notices.map(
            (chapter, notices) => MapEntry(
              chapter,
              List<String>.unmodifiable(notices.map((notice) => notice.name)),
            ),
          ),
        ),
        unavailableResources: converted.unavailableResources,
      );
    });
    events.send(result);
  } catch (error, stack) {
    events.send((error, stack));
  }
}
