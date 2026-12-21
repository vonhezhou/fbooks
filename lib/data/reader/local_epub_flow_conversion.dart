import 'dart:io';
import 'dart:isolate';
import 'dart:async';

import 'package:fbooks/data/reader/reader_sha256.dart';
import 'package:logging/logging.dart';
import 'package:fbooks/data/reader/epub_flow_converter.dart';
import 'package:fbooks/data/reader/epub_source_snapshots.dart';
import 'package:fbooks/data/reader/flow_document_codec.dart';
import 'package:fbooks/domain/reading/converted_flow_book.dart';
import 'package:fbooks/domain/reading/flow_conversion_artifact.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';

final _logger = Logger('reader.conversion');

class LocalEpubFlowConversion
    implements FlowPublicationConverter, FlowChapterPublicationConverter {
  LocalEpubFlowConversion(
    this.repository, {
    EpubSourceSnapshots? sourceSnapshots,
  }) : sourceSnapshots = sourceSnapshots ?? EpubSourceSnapshots.temporary();

  final FlowConversionArtifactRepository repository;
  final EpubSourceSnapshots sourceSnapshots;
  static const converterVersion = 'fbooks-epub-5/epub_pro-5.6.0';
  static const profileVersion = 1;
  static const chapterConverterVersion =
      '$converterVersion/chapters-2/windows-3/parts-4';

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
    String? sourceDigestHint,
  }) async {
    void check() {
      if (isCancelled?.call() == true) throw const FlowConversionCancelled();
    }

    check();
    if (repository is! FlowChapterArtifactRepository) {
      throw UnsupportedError('Chapter repository is unavailable');
    }
    final chapterStore = repository as FlowChapterArtifactRepository;
    final (file, digest, asset) = await _source(
      publication,
      check,
      digestHint: sourceDigestHint,
    );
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
        _logger.fine('EPUB chapter publication started.');
        await sourceSnapshots.use(file, digest, check, (snapshot) async {
          await chapterStore.publishChapters(
            key,
            produce: (write) =>
                _backgroundChapters(snapshot.path, key, write, check),
            beforePublish: () => _checkSource(file, digest, check),
            isCancelled: isCancelled,
          );
          _logger.fine('EPUB chapter publication lease released.');
        });
        _logger.fine('EPUB conversion source snapshot released.');
        check();
        artifact = await chapterStore.openChapters(key);
        _logger.fine('EPUB published chapter snapshot reopened.');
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
    void Function() checkCancelled, {
    String? digestHint,
  }) async {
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
    if (digestHint != null &&
        (!RegExp(r'^[a-f0-9]{64}$').hasMatch(digestHint) ||
            await file.length() > EpubFlowConverter.maxArchiveBytes)) {
      throw const FormatException('Invalid EPUB source digest hint');
    }
    // 仅省去查询前的重复指纹；命中仍复核原件，首转仍验证输入副本及发布前原件。
    final digest = digestHint ?? await _fingerprint(file, checkCancelled);
    return (file, digest, asset);
  }

  // 命中缓存只做有界流式指纹；不为查询派生产物积累整包字节。
  static Future<String> _fingerprint(
    File file,
    void Function() checkCancelled,
  ) async {
    checkCancelled();
    final sourceLength = await file.length();
    if (sourceLength > EpubFlowConverter.maxArchiveBytes) {
      throw const FormatException('EPUB archive budget exceeded');
    }
    var count = 0;
    final digest =
        await readerSha256(nativeEligible: sourceLength >= 1024 * 1024)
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
        (events.sendPort, inputPath, key, _logger.isLoggable(Level.FINEST)),
        onError: events.sendPort,
        onExit: events.sendPort,
        debugName: 'epub-chapter-conversion',
      );
      while (await messages.moveNext()) {
        final event = messages.current;
        if (event == null) exited = true;
        check();
        if (event is String) {
          _logger.finest(event);
        } else if (event is (FlowChapter, SendPort)) {
          if (_logger.isLoggable(Level.FINEST)) {
            _logger.finest(
              'EPUB conversion chapter ${event.$1.index} received.',
            );
          }
          // 只放行下一章转换，与当前章编码／落盘重叠。接收循环仍等待本次写入，
          // worker 每章等待放行，因此最多排队一章，不并发调用仓储或提前发布索引。
          event.$2.send(null);
          await write(event.$1);
          if (_logger.isLoggable(Level.FINEST)) {
            _logger.finest(
              'EPUB conversion chapter ${event.$1.index} persisted.',
            );
          }
          check();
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
  (SendPort, String, FlowConversionKey, bool) request,
) async {
  final (events, inputPath, key, trace) = request;
  StreamSubscription<LogRecord>? logs;
  if (trace) {
    Logger.root.level = Level.FINEST;
    logs = Logger.root.onRecord.listen((record) {
      if (record.loggerName == 'reader.conversion') events.send(record.message);
    });
  }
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
  } finally {
    await logs?.cancel();
  }
}
