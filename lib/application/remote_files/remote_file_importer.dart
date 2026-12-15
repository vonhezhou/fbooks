import 'dart:io';

import 'package:fbooks/application/library/local_publication_importer.dart';
import 'package:fbooks/application/library/local_publication_repairer.dart';
import 'package:fbooks/application/library/publication_import_coordinator.dart';
import 'package:fbooks/application/library/shared_publication_identity.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/remote_files/remote_file_source.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/publication/publication_repository.dart';
import 'package:uuid/uuid.dart';

class RemoteFileImporter {
  RemoteFileImporter(this.sources, this.files, {this.comicDigest});
  final Future<String> Function(File)? comicDigest;
  final RemoteFileSources sources;
  final ManagedFileImport files;

  Future<Publication> acquire(
    LibrarySource source,
    RemoteFileEntry entry,
    MansouImportCancellation token, {
    required void Function(int) progress,
    required void Function() committing,
  }) async {
    token.check();
    final size = entry.size;
    if (size == null || size <= 0 || !supportedRemoteFile(entry.name)) {
      throw RemoteFileFailure.invalidFile;
    }
    final origin = entry.identity(source);
    return files.acquire(
      origin,
      token,
      directIdentity: entry.canStream(source.kind) && comicDigest != null
          ? (file) async {
              try {
                return entry.comicIdentity(source, await comicDigest!(file));
              } on RemoteFileFailure {
                // 完整下载仍支持无法分段打开的 ZIP。
                return null;
              }
            }
          : null,
      committing: committing,
      prepare: () async {
        final account = await sources.login(source);
        return (
          name: entry.name,
          size: size,
          download: (String path) => sources.client.download(
            source.endpoint!,
            account,
            entry,
            path,
            token,
            progress,
          ),
          verify: () async {
            final current = await sources.login(source);
            if (current.user != account.user ||
                current.password != account.password) {
              throw RemoteFileFailure.changed;
            }
          },
        );
      },
    );
  }
}

typedef PreparedDownload = ({
  String name,
  int size,
  Future<void> Function(String) download,
  Future<void> Function() verify,
});

class ManagedFileImport {
  ManagedFileImport({
    required this.books,
    required this.importer,
    required this.repairer,
    required this.identity,
    required this.coordinator,
    required this.freeBytes,
    required this.validate,
  });
  final Future<void> Function(PublicationFormat, File, MansouImportCancellation)
  validate;
  final PublicationRepository books;
  final LocalPublicationImporter importer;
  final LocalPublicationRepairer repairer;
  final SharedPublicationIdentity identity;
  final PublicationImportCoordinator coordinator;
  final Future<int?> Function(String) freeBytes;

  Future<bool> availableLocally(Publication book) async {
    for (final asset in book.assets.where(
      (a) => a.kind.isReadableLocalFile && a.location.scheme == 'file',
    )) {
      if (await File.fromUri(asset.location).exists()) return true;
    }
    return false;
  }

  Future<Publication> acquire(
    Uri origin,
    MansouImportCancellation token, {
    Future<Uri?> Function(File)? directIdentity,
    required Future<PreparedDownload> Function() prepare,
    required void Function() committing,
  }) async {
    token.check();
    final known = await books.findByAssetLocation(origin);
    if (known != null && await availableLocally(known)) {
      token.check();
      return known;
    }
    final entry = await prepare();
    final size = entry.size;
    if (size <= 0 || !supportedRemoteFile(entry.name)) {
      throw RemoteFileFailure.invalidFile;
    }
    final dir = await Directory.systemTemp.createTemp('fbooks-download-');
    try {
      final available = await freeBytes(dir.path);
      if (available != null && size > available ~/ 2) {
        throw RemoteFileFailure.space;
      }
      // 暂存路径只取受支持的扩展名，远端名称仅用于显示和元数据。
      final ext = entry.name.toLowerCase().endsWith('.fb2.zip')
          ? 'fb2.zip'
          : entry.name.split('.').last;
      final file = File('${dir.path}/book.$ext');
      token.check();
      await entry.download(file.path);
      token.check();
      if (await file.length() != size) throw RemoteFileFailure.changed;
      final format = PublicationFormatDetector.fromFileName(entry.name)!;
      if (const {
        PublicationFormat.epub,
        PublicationFormat.pdf,
        PublicationFormat.comicArchive,
      }.contains(format)) {
        await validate(format, file, token);
      }
      final content = await identity.identify(file.uri);
      if (content == null) throw RemoteFileFailure.invalidFile;
      final direct = await directIdentity?.call(file);
      return await coordinator.run(() async {
        token.check();
        await entry.verify();
        token.check();
        final previous = await books.findByAssetLocation(origin);
        if (previous?.id != known?.id) throw RemoteFileFailure.changed;
        final match = await books.findByAssetLocation(content);
        if (previous == null && match == null && direct != null) {
          final online = await books.findByAssetLocation(direct);
          if (online != null &&
              online.assets.any(
                (a) =>
                    a.kind == PublicationAssetKind.importedSource &&
                    a.location == direct,
              ) &&
              !online.assets.any((a) => a.kind.isReadableLocalFile)) {
            token.check();
            committing();
            return repairer.repair(
              publicationId: online.id,
              verifiedRemoteComic: direct,
              replacement: LocalPublicationCandidate(
                fileName: entry.name,
                location: file.uri,
                sourceLocation: origin,
                contentIdentity: content,
              ),
            );
          }
        }
        final book = previous ?? match;
        if (book != null) {
          if (book.source.kind != LibrarySourceKind.local ||
              book.format != format) {
            throw RemoteFileFailure.changed;
          }
          if (await availableLocally(book)) {
            token.check();
            if (previous != null) return book;
            committing();
            final linked = book.withAssets([
              ...book.assets,
              PublicationAsset(
                id: const Uuid().v4(),
                publicationId: book.id,
                kind: PublicationAssetKind.importedSource,
                location: origin,
              ),
            ]);
            await books.save(linked);
            return linked;
          }
          // 已纳管原件以当前版本摘要为准，禁止用同路径的新内容修复旧书。
          final versions = repairer.versions?.repository;
          final head = await versions?.head(book.id);
          final matches = head == null
              ? book.assets.any((a) => a.location == content)
              : (await versions!.list(book.id)).any(
                  (v) =>
                      v.id == head.versionId &&
                      v.sha256 == content.pathSegments.last,
                );
          if (!matches) throw RemoteFileFailure.changed;
          token.check();
          committing();
          return repairer.repair(
            publicationId: book.id,
            replacement: LocalPublicationCandidate(
              fileName: entry.name,
              location: file.uri,
              sourceLocation: origin,
            ),
          );
        }
        token.check();
        committing();
        final result = await importer.importCandidates([
          LocalPublicationCandidate(
            fileName: entry.name,
            location: file.uri,
            sourceLocation: origin,
            contentIdentity: content,
          ),
        ], groupAudioByMetadata: false);
        if (result.imported.isEmpty) throw RemoteFileFailure.invalidFile;
        return result.imported.single;
      });
    } finally {
      try {
        await dir.delete(recursive: true);
      } on FileSystemException {
        // 已提交的书库结果不因系统临时目录的清理错误而变为可重试失败。
      }
    }
  }
}
