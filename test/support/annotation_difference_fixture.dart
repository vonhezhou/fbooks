import 'dart:io';
import 'dart:convert';

import 'package:archive/archive.dart';

import 'package:drift/drift.dart' show Variable;
import 'package:drift/native.dart';
import 'package:fbooks/application/library/annotation_difference_migration.dart';
import 'package:fbooks/application/library/local_publication_importer.dart';
import 'package:fbooks/application/library/publication_versions.dart';
import 'package:fbooks/application/reader/annotation_difference_source.dart';
import 'package:fbooks/application/reader/annotation_resolver.dart';
import 'package:fbooks/data/persistence/annotation_anchor_proof_codec.dart';
import 'package:fbooks/data/persistence/drift_publication_repository.dart';
import 'package:fbooks/data/persistence/drift_publication_version_repository.dart';
import 'package:fbooks/data/persistence/drift_reading_annotation_repository.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/data/reader/local_annotation_difference_source.dart';
import 'package:fbooks/data/reader/local_flow_reading_session.dart';
import 'package:fbooks/data/storage/publication_version_files.dart';
import 'package:fbooks/domain/publication/publication_version.dart';
import 'package:fbooks/domain/reading/reading_annotation.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';

const differenceCodec = JsonAnnotationAnchorProofCodec();

class AnnotationDifferenceFixture {
  late Directory root;
  late LocalDatabase db;
  late DriftPublicationVersionRepository repository;
  late DriftPublicationRepository books;
  late DriftReadingAnnotationRepository annotations;
  late LocalPublicationVersionFiles files;
  late PublicationVersions service;
  late AnnotationDifferenceMigration migration;
  late PublicationVersion oldVersion;
  final sources = LocalAnnotationDifferenceSources(
    LocalFlowReadingSessionFactory(),
  );

  Future<void> init() async {
    root = await Directory.systemTemp.createTemp('fbooks-ann03-contract-');
    db = LocalDatabase.forTesting(
      NativeDatabase(File('${root.path}/library.sqlite')),
    );
    repository = DriftPublicationVersionRepository(db);
    books = DriftPublicationRepository(db);
    annotations = DriftReadingAnnotationRepository(db);
    files = LocalPublicationVersionFiles(
      root: () async => Directory('${root.path}/versions'),
    );
    service = PublicationVersions(
      repository: repository,
      publications: books,
      files: files,
      sessions: PublicationVersionSessions(),
    );
    migration = AnnotationDifferenceMigration(
      versions: repository,
      publications: books,
      annotations: annotations,
      files: files,
      openSource: sources.open,
      codec: differenceCodec,
    );
  }

  Future<void> seed({
    String? updated,
    String? originalText,
    bool unproven = false,
  }) async {
    final original =
        originalText ?? 'First target phrase.\nSecond target phrase.\n';
    final old = await File('${root.path}/old.txt').writeAsString(original);
    await db.customStatement(
      "INSERT INTO stored_library_sources (id,kind,name,created_at) VALUES ('local','local','Local',0)",
    );
    await db.customStatement(
      "INSERT INTO stored_publications (id,source_id,title,format,created_at,updated_at) VALUES ('book','local','Original','text',0,0)",
    );
    await db.customStatement(
      "INSERT INTO stored_publication_assets (id,publication_id,kind,location,created_at) VALUES ('asset','book','localFile',?,0)",
      [old.uri.toString()],
    );
    await service.ensureCurrent('book');
    oldVersion = await current();
    final source = await sources.open(
      (await books.findById('book'))!,
      oldVersion,
    );
    try {
      for (final (id, phrase) in [
        ('a', 'First target'),
        ('b', 'Second target'),
      ]) {
        final start = original.indexOf(phrase);
        final locator = (await source.locator(
          ContentSelection(0, start, start + phrase.length),
        ))!;
        final capture = (await AnnotationResolver(
          reader: source,
          codec: differenceCodec,
        ).capture(publicationId: 'book', locator: locator))!;
        await annotations.save(
          ReadingAnnotation(
            id: id,
            publicationId: 'book',
            locator: locator,
            quote: capture.quote,
            anchorProof: unproven ? null : capture.anchorProof,
            color: AnnotationColor.yellow,
            note: 'Keep original $id',
            createdAt: DateTime.utc(2026),
            updatedAt: DateTime.utc(2026),
          ),
        );
      }
    } finally {
      await source.close();
    }
    final replacement = await File('${root.path}/new.txt')
        .writeAsString(updated ?? 'New preface.\n$original');
    await service.add(
      publicationId: 'book',
      input: LocalPublicationCandidate(
        fileName: 'new.txt',
        location: replacement.uri,
      ),
    );
  }

  Future<PublicationVersion> current() async {
    final head = (await repository.head('book'))!;
    return (await repository.list('book'))
        .singleWhere((v) => v.id == head.versionId);
  }

  Future<void> seedEpub({
    bool reverse = false,
    bool changeSecond = false,
  }) async {
    Future<File> epub(String name, List<(String, String)> chapters) async {
      final archive = Archive();
      void text(String path, String content) {
        final bytes = utf8.encode(content);
        archive.addFile(ArchiveFile(path, bytes.length, bytes));
      }

      text('mimetype', 'application/epub+zip');
      text(
        'META-INF/container.xml',
        '<container xmlns="urn:oasis:names:tc:opendocument:xmlns:container"><rootfiles><rootfile full-path="OPS/book.opf"/></rootfiles></container>',
      );
      text(
        'OPS/book.opf',
        '<package xmlns="http://www.idpf.org/2007/opf" version="2.0"><metadata xmlns:dc="http://purl.org/dc/elements/1.1/"><dc:title>Migration fixture</dc:title></metadata><manifest>${[for (var i = 0; i < chapters.length; i++) '<item id="c$i" href="${chapters[i].$1}" media-type="application/xhtml+xml"/>'].join()}<item id="toc" href="toc.ncx" media-type="application/x-dtbncx+xml"/></manifest><spine toc="toc">${[for (var i = 0; i < chapters.length; i++) '<itemref idref="c$i"/>'].join()}</spine></package>',
      );
      text(
        'OPS/toc.ncx',
        '<ncx xmlns="http://www.daisy.org/z3986/2005/ncx/"><head/><docTitle><text>Migration</text></docTitle><navMap>${[for (var i = 0; i < chapters.length; i++) '<navPoint id="c$i" playOrder="${i + 1}"><navLabel><text>Chapter ${i + 1}</text></navLabel><content src="${chapters[i].$1}"/></navPoint>'].join()}</navMap></ncx>',
      );
      for (final c in chapters) {
        text(
          'OPS/${c.$1}',
          '<html xmlns="http://www.w3.org/1999/xhtml"><body><p>${c.$2}</p></body></html>',
        );
      }
      return File('${root.path}/$name.epub')
          .writeAsBytes(ZipEncoder().encode(archive));
    }

    final old = await epub('old', [
      ('first.xhtml', 'First target phrase.'),
      ('second.xhtml', 'Second target phrase.'),
    ]);
    await db.customStatement(
      "INSERT INTO stored_library_sources (id,kind,name,created_at) VALUES ('local','local','Local',0)",
    );
    await db.customStatement(
      "INSERT INTO stored_publications (id,source_id,title,format,created_at,updated_at) VALUES ('book','local','Original','epub',0,0)",
    );
    await db.customStatement(
      "INSERT INTO stored_publication_assets (id,publication_id,kind,location,created_at) VALUES ('asset','book','localFile',?,0)",
      [old.uri.toString()],
    );
    await service.ensureCurrent('book');
    oldVersion = await current();
    final source = await sources.open(
      (await books.findById('book'))!,
      oldVersion,
    );
    try {
      final ranges = <TextOffsetLocator>[];
      for (final (i, quote) in [(0, 'First target'), (1, 'Second target')]) {
        final text = (await source.chapter(i)).text;
        final start = text.indexOf(quote);
        ranges.add(
          (await source.locator(
                ContentSelection(i, start, start + quote.length),
              ))!
              as TextOffsetLocator,
        );
      }
      final locator = TextMultiChapterLocator(ranges);
      final capture = (await AnnotationResolver(
        reader: source,
        codec: differenceCodec,
      ).capture(publicationId: 'book', locator: locator))!;
      await annotations.save(
        ReadingAnnotation(
          id: 'cross',
          publicationId: 'book',
          locator: locator,
          quote: capture.quote,
          anchorProof: capture.anchorProof,
          color: AnnotationColor.green,
          note: 'Preserve every original segment',
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
        ),
      );
    } finally {
      await source.close();
    }
    final first = ('renamed-first.xhtml', 'First target phrase.');
    final second = (
      'renamed-second.xhtml',
      changeSecond ? 'Second revised passage.' : 'Second target phrase.',
    );
    final updated = await epub('new', [
      ('preface.xhtml', 'New preface.'),
      if (reverse) second,
      first,
      if (!reverse) second,
    ]);
    await service.add(
      publicationId: 'book',
      input: LocalPublicationCandidate(
        fileName: 'new.epub',
        location: updated.uri,
      ),
    );
  }

  Future<void> seedMany(int count) async {
    final lines = [
      for (var i = 0; i < count; i++)
        'Entry ${i.toString().padLeft(4, '0')}: stable target evidence ${i.toString().padLeft(4, '0')}.',
    ];
    final old = await File('${root.path}/many-old.txt')
        .writeAsString('${lines.join('\n')}\n');
    await db.customStatement(
      "INSERT INTO stored_library_sources (id,kind,name,created_at) VALUES ('local','local','Local',0)",
    );
    await db.customStatement(
      "INSERT INTO stored_publications (id,source_id,title,format,created_at,updated_at) VALUES ('book','local','Original','text',0,0)",
    );
    await db.customStatement(
      "INSERT INTO stored_publication_assets (id,publication_id,kind,location,created_at) VALUES ('asset','book','localFile',?,0)",
      [old.uri.toString()],
    );
    await service.ensureCurrent('book');
    oldVersion = await current();
    final source = await sources.open(
      (await books.findById('book'))!,
      oldVersion,
    );
    final text = (await source.chapter(0)).text;
    try {
      await db.transaction(() async {
        for (var i = 0; i < count; i++) {
          final quote =
              'stable target evidence ${i.toString().padLeft(4, '0')}';
          final start = text.indexOf(quote);
          final locator = (await source.locator(
            ContentSelection(0, start, start + quote.length),
          ))!;
          final capture = (await AnnotationResolver(
            reader: source,
            codec: differenceCodec,
          ).capture(publicationId: 'book', locator: locator))!;
          await annotations.save(
            ReadingAnnotation(
              id: '$i',
              publicationId: 'book',
              locator: locator,
              quote: capture.quote,
              anchorProof: capture.anchorProof,
              color: AnnotationColor.blue,
              note: 'Keep note $i',
              createdAt: DateTime.utc(2026),
              updatedAt: DateTime.utc(2026),
            ),
          );
        }
      });
    } finally {
      await source.close();
    }
    final replacement = await File('${root.path}/many-new.txt').writeAsString(
      'New preface.\n${[for (var i = 0; i < count; i++)
        if (i % 5 == 3) lines[i].replaceFirst('stable target', 'revised target') else if (i % 5 == 4) '${lines[i]}\n${lines[i]}' else lines[i]].join('\n')}\n',
    );
    await service.add(
      publicationId: 'book',
      input: LocalPublicationCandidate(
        fileName: 'many-new.txt',
        location: replacement.uri,
      ),
    );
  }

  Future<AnnotationDifferencePlan> plan() =>
      migration.prepare(publicationId: 'book', sourceVersionId: oldVersion.id);
  Future<AnnotationDifferenceSource> openTarget() async =>
      sources.open((await books.findById('book'))!, await current());
  Future<List<String>> stamps() async => [
    for (final a in await annotations.list('book'))
      await repository.annotationStamp('book', a.id),
  ];
  Future<int> operationCount(String id) async =>
      (await db
              .customSelect(
                'SELECT COUNT(*) AS n FROM stored_publication_version_operations WHERE id = ?',
                variables: [Variable(id)],
              )
              .getSingle())
          .read<int>('n');
  Future<void> close() async {
    await db.close();
    await root.delete(recursive: true);
  }
}
