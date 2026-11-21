import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:fbooks/data/reader/epub_flow_converter.dart';
import 'package:fbooks/data/reader/flow_document_codec.dart';
import 'package:fbooks/domain/reading/converted_flow_book.dart';
import 'package:fbooks/domain/reading/flow_conversion_artifact.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';

class LocalEpubFlowConversion implements FlowPublicationConverter {
  LocalEpubFlowConversion(this.repository);
  final FlowConversionArtifactRepository repository;
  static const converterVersion = 'fbooks-epub-3/epub_pro-5.6.0';
  static const profileVersion = 1;

  @override
  Future<FlowConversionArtifact> convert(
    Publication publication, {
    bool Function()? isCancelled,
  }) async {
    void checkCancelled() {
      if (isCancelled?.call() == true) throw const FlowConversionCancelled();
    }

    checkCancelled();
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
    if (await file.length() > EpubFlowConverter.maxArchiveBytes) {
      throw const FormatException('EPUB archive budget exceeded');
    }
    final buffer = BytesBuilder(copy: false);
    await for (final chunk in file.openRead()) {
      if (buffer.length + chunk.length > EpubFlowConverter.maxArchiveBytes) {
        throw const FormatException('EPUB archive budget exceeded');
      }
      checkCancelled();
      buffer.add(chunk);
    }
    final bytes = buffer.takeBytes();
    final digest = sha256.convert(bytes).toString();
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
      await _checkSource(file, digest);
      checkCancelled();
      return cached;
    }
    final artifact = await _background(bytes, key);
    checkCancelled();
    await _checkSource(file, digest);
    checkCancelled();
    await repository.publish(artifact, isCancelled: isCancelled);
    return artifact;
  }

  Future<void> _checkSource(File file, String digest) async {
    var count = 0;
    final current = await sha256
        .bind(
          file.openRead().map((chunk) {
            count += chunk.length;
            if (count > EpubFlowConverter.maxArchiveBytes) {
              throw const FormatException('EPUB archive budget exceeded');
            }
            return chunk;
          }),
        )
        .first;
    if (current.toString() != digest) {
      throw const FormatException('EPUB source changed during conversion');
    }
  }

  static Future<FlowConversionArtifact> _convert(
    Uint8List bytes,
    FlowConversionKey key,
  ) async {
    final converted = await EpubFlowConverter().convert(bytes);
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
  }

  // 只捕获输入快照与版本键，避免后台闭包携带仓储或界面取消回调。
  static Future<FlowConversionArtifact> _background(
    Uint8List bytes,
    FlowConversionKey key,
  ) => Isolate.run(() => _convert(bytes, key));
}
