import 'dart:io';

import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/reader/comic_reader_session.dart';
import 'package:fbooks/application/webdav/epub_progress_sync.dart';
import 'package:fbooks/application/webdav/page_progress.dart';
import 'package:fbooks/data/reader/epub_source_snapshots.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/reading/annotation_anchor_proof.dart';
import 'package:pdfrx/pdfrx.dart';

class LocalProgressPages {
  LocalProgressPages(this.comics);
  final ComicReaderSessionFactory comics;

  Future<ProgressPages> load(
    Publication book,
    MansouImportCancellation cancel,
  ) async {
    final asset = book.assets.firstWhere((a) => a.kind.isReadableLocalFile);
    final pdf = book.format == PublicationFormat.pdf;
    final file = File.fromUri(asset.location);
    if (!pdf && !file.path.toLowerCase().endsWith('.cbz')) {
      throw ProgressFailure.unsupported;
    }
    // 摘要、页数和漫画排序都来自同一份临时快照，网络请求前即释放。
    final snapshot =
        await EpubSourceSnapshots(
          Directory('${Directory.systemTemp.path}/fbooks-sync-pages-v1'),
        ).open(
          file,
          maxArchiveBytes: null,
          checkCancelled: cancel.check,
          snapshotName: pdf ? 'source.pdf' : 'source.cbz',
        );
    try {
      cancel.check();
      final source = AnnotationSourceIdentity(
        scope: 'original-file',
        sha256: snapshot.digest,
      );
      if (pdf) {
        await pdfrxFlutterInitialize();
        final document = await PdfDocument.openFile(snapshot.file.path);
        try {
          return ProgressPages.pdf(source, document.pages.length);
        } finally {
          await document.dispose();
        }
      }
      final session = await comics.open(
        book.withAssets([
          PublicationAsset(
            id: asset.id,
            publicationId: book.id,
            kind: PublicationAssetKind.localFile,
            location: snapshot.file.uri,
          ),
        ]),
      );
      try {
        return ProgressPages.cbz(source, session.document);
      } finally {
        await session.close();
      }
    } finally {
      await snapshot.close();
    }
  }
}
