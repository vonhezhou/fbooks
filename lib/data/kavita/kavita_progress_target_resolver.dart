import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:archive/archive_io.dart';
import 'package:fbooks/application/kavita/kavita_client.dart';
import 'package:fbooks/application/kavita/kavita_progress_sync.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/mansou/mansou_token_repository.dart';
import 'package:fbooks/application/kavita/kavita_credentials.dart';
import 'package:fbooks/application/reader/comic_reader_session.dart';
import 'package:fbooks/application/sources/catalog_library.dart';
import 'package:fbooks/application/sources/source_catalog.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:pdfrx/pdfrx.dart';

/// 手动同步以原件强摘要为身份；服务端文件 ID、文件大小不能替代内容证明。
class VerifiedKavitaProgressTargetResolver
    implements KavitaProgressTargetResolver {
  const VerifiedKavitaProgressTargetResolver(
    this.client,
    this.comics,
    this.tokens,
  );
  final KavitaClient client;
  final MansouTokenRepository tokens;
  final ComicReaderSessionFactory comics;
  static const budget = 256 * 1024 * 1024;

  @override
  Future<KavitaProgressTarget> resolve(
    Publication publication,
    MansouImportCancellation cancellation,
  ) async {
    if (publication.format != PublicationFormat.comicArchive &&
        publication.format != PublicationFormat.pdf) {
      throw const KavitaSyncUnsupported();
    }
    final token = resolveKavitaToken(
      publication.source,
      await tokens.load(publication.source.id),
    );
    if (token == null) throw const KavitaRequestException(401);
    final book = catalogBookFromPublication(publication);
    if (book == null || book.key.split(':').length != 3) {
      throw const KavitaSyncUnsupported();
    }
    final details = await client.details(book, cancellation);
    final original = details.originalFile;
    if (original == null ||
        !original.singleFile ||
        original.packaged ||
        original.pageCount == null ||
        original.pageCount! <= 0 ||
        original.pageCount! > 100000 ||
        original.volumeId == null ||
        original.byteLength <= 0 ||
        original.byteLength > budget ||
        (publication.format == PublicationFormat.comicArchive &&
            details.pageStream == null)) {
      throw const KavitaSyncUnsupported();
    }
    final temporary = await Directory.systemTemp.createTemp(
      'fbooks-kavita-sync-',
    );
    try {
      final file = File(
        '${temporary.path}/original.${publication.format == PublicationFormat.pdf ? 'pdf' : 'cbz'}',
      );
      final download = await client.download(details, cancellation);
      var received = 0;
      final sink = file.openWrite();
      try {
        await for (final chunk in download.bytes) {
          cancellation.check();
          received += chunk.length;
          if (received > original.byteLength || received > budget) {
            throw const KavitaSyncUnsupported();
          }
          sink.add(chunk);
        }
      } finally {
        await sink.close();
      }
      if (received != original.byteLength) throw const KavitaSyncUnsupported();
      final digest = (await sha256.bind(file.openRead()).first).toString();
      cancellation.check();
      for (final asset in publication.assets.where(
        (a) => a.kind.isReadableLocalFile,
      )) {
        if (asset.location.scheme != 'file') {
          throw const KavitaSyncUnsupported();
        }
        final local = File.fromUri(asset.location);
        if (await local.length() != original.byteLength ||
            (await sha256.bind(local.openRead()).first).toString() != digest) {
          throw const KavitaOriginalChanged();
        }
        cancellation.check();
      }
      final hasLocal = publication.assets.any(
        (a) => a.kind.isReadableLocalFile,
      );
      final locators = <ReadingLocator>[];
      final hashes = <String>[];
      if (publication.format == PublicationFormat.pdf) {
        await pdfrxFlutterInitialize();
        final pdf = await PdfDocument.openFile(file.path);
        try {
          if (pdf.pages.length != original.pageCount) {
            throw const KavitaSyncUnsupported();
          }
          locators.addAll([
            for (var i = 1; i <= pdf.pages.length; i++) PdfPageLocator(i),
          ]);
        } finally {
          await pdf.dispose();
        }
      } else {
        final input = InputFileStream(file.path);
        try {
          var expanded = 0;
          for (final entry in ZipDirectory().headers(
            input.subset(position: 0),
            files: true,
          )) {
            expanded += entry.uncompressedSize;
            if (expanded > budget || entry.uncompressedSize < 0) {
              throw const KavitaSyncUnsupported();
            }
          }
        } finally {
          await input.close();
        }
        final session = await comics.open(
          publication.withAssets([
            PublicationAsset(
              id: 'sync-proof',
              publicationId: publication.id,
              kind: PublicationAssetKind.managedFile,
              location: file.uri,
            ),
          ]),
        );
        try {
          if (session.document.pages.length != original.pageCount) {
            throw const KavitaSyncUnsupported();
          }
          var expanded = 0;
          for (final page in session.document.pages) {
            cancellation.check();
            final bytes = await session.readPage(page.index);
            expanded += bytes.length;
            if (expanded > budget) throw const KavitaSyncUnsupported();
            hashes.add(sha256.convert(bytes).toString());
            locators.add(
              ComicPageLocator(
                page.index,
                documentRevision: hasLocal ? session.document.revision : null,
                pageFingerprint: hasLocal ? page.fingerprint : null,
              ),
            );
          }
        } finally {
          await session.close();
        }
      }
      if (resolveKavitaToken(
            publication.source,
            await tokens.load(publication.source.id),
          ) !=
          token) {
        throw const KavitaSyncChanged();
      }
      final keys = details.key.split(':').map(int.parse).toList();
      return _VerifiedTarget(
        book: details,
        hashes: hashes,
        library: int.parse(details.sourceKey!),
        series: keys[0],
        volume: original.volumeId!,
        chapter: keys[1],
        pages: original.pageCount!,
        locators: locators,
        pdf: publication.format == PublicationFormat.pdf,
        localOriginal: hasLocal,
        credentialDigest: sha256.convert(utf8.encode(token)).toString(),
        identity: sha256
            .convert(
              utf8.encode(
                jsonEncode([
                  publication.source.id,
                  publication.source.endpoint.toString(),
                  details.identity.toString(),
                  original.volumeId,
                  original.pageCount,
                  digest,
                  sha256.convert(utf8.encode(token)).toString(),
                ]),
              ),
            )
            .toString(),
      );
    } finally {
      await temporary.delete(recursive: true);
    }
  }

  @override
  Future<void> verifyPage(
    KavitaProgressTarget target,
    int page,
    MansouImportCancellation cancellation,
  ) async {
    cancellation.check();
    if (target is! _VerifiedTarget) throw const KavitaSyncUnsupported();
    // PDF 使用官方阅读器的 1 起始页码；漫画另核所选页的真实图像，拒绝排序歧义。
    if (target.pdf) return;
    final index = page.clamp(0, target.pages - 1);
    final bytes = await client.readPage(target.book, index, cancellation);
    if (sha256.convert(bytes).toString() != target.hashes[index]) {
      throw const KavitaSyncUnsupported();
    }
  }
}

class _VerifiedTarget extends KavitaProgressTarget {
  const _VerifiedTarget({
    required this.book,
    required this.hashes,
    required super.library,
    required super.series,
    required super.volume,
    required super.chapter,
    required super.pages,
    required super.identity,
    required super.locators,
    required super.pdf,
    required super.localOriginal,
    required super.credentialDigest,
  });
  final CatalogBook book;
  final List<String> hashes;
}
