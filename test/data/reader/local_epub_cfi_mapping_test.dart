import 'package:fbooks/application/reader/annotation_cfi_export.dart';
import 'package:fbooks/application/reader/reading_annotation_export.dart';
import 'package:fbooks/data/reader/annotation_export_encoder.dart';
import 'package:fbooks/data/persistence/annotation_anchor_proof_codec.dart';
import 'package:fbooks/domain/reading/reading_annotation.dart';

import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:fbooks/application/reader/epub_cfi_mapping.dart';
import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/epub_source_snapshots.dart';
import 'package:fbooks/data/reader/local_epub_cfi_mapping.dart';
import 'package:fbooks/data/reader/local_flow_reading_session.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/reading/annotation_anchor_proof.dart';
import 'package:fbooks/domain/reading/epub_cfi_mapping.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory root;
  late File book;
  late Publication publication;
  late FlowReadingSession reading;
  late LocalEpubCfiMapping factory;
  setUp(() async {
    root = await Directory.systemTemp.createTemp('fbooks-ann04-cfi-');
    book = await _epub(File('${root.path}/book.epub'));
    publication = Publication(
      id: 'book',
      title: 'CFI fixture',
      format: PublicationFormat.epub,
      source: const LibrarySource(
        id: 'local',
        kind: LibrarySourceKind.local,
        name: 'Local',
      ),
      assets: [
        PublicationAsset(
          id: 'file',
          publicationId: 'book',
          kind: PublicationAssetKind.localFile,
          location: book.uri,
        ),
      ],
    );
    reading = await LocalFlowReadingSessionFactory(
      sourceSnapshots: EpubSourceSnapshots(
        Directory('${root.path}/flow-inputs'),
      ),
    ).open(publication);
    factory = LocalEpubCfiMapping(
      snapshots: EpubSourceSnapshots(Directory('${root.path}/cfi-inputs')),
    );
  });
  tearDown(() async {
    await reading.close();
    await root.delete(recursive: true);
  });

  Future<TextOffsetLocator> range(int chapter, String quote) async {
    final index = FlowTextIndex(await reading.loadChapter(chapter));
    final start = index.text.indexOf(FlowTextIndex.normalize(quote));
    expect(start, greaterThanOrEqualTo(0));
    return TextOffsetLocator(
      chapterIndex: chapter,
      offset: 0,
      chapterId: index.chapterKey,
      textRange: index.range(
        start,
        start + FlowTextIndex.normalize(quote).length,
      ),
    );
  }

  test('真实 EPUB 原始 XML 路径与范围双向回读，使用实际 OPF spine 步骤', () async {
    final mapper = await factory.open(publication, reading);
    try {
      final locator = await range(0, 'ab😀 def');
      final result = await mapper.encode(locator, expectedQuote: 'ab😀 def');
      expect(
        result.cfis.single,
        startsWith('epubcfi(/8[spine]/2[first]!/4/4[p^,a]'),
      );
      final decoded = await mapper.resolve(
        result.cfis.single,
        expectedSource: result.source,
        expectedQuote: result.quote,
      );
      expect(sameAnnotationRange(decoded.locator, locator), isTrue);
      expect(decoded.quote, 'ab😀 def');
      expect(
        (decoded.locator as TextOffsetLocator).textRange!.start,
        locator.textRange!.start,
      );
    } finally {
      await mapper.close();
    }
  });

  test('文本点保留 UTF-16 位置，CFI fragment 只解一层百分号编码', () async {
    final mapper = await factory.open(publication, reading);
    try {
      final index = FlowTextIndex(await reading.loadChapter(0));
      final locator = TextOffsetLocator(
        chapterIndex: 0,
        offset: 0,
        chapterId: index.chapterKey,
        textRange: index.range(1, 1),
      );
      final result = await mapper.encode(locator);
      expect(result.quote, isEmpty);
      expect(result.previewText, isNotEmpty);
      final decoded = await mapper.resolve(
        '#${Uri.encodeComponent(result.cfis.single)}',
      );
      expect(sameAnnotationRange(locator, decoded.locator), isTrue);
    } finally {
      await mapper.close();
    }
  });

  test('跨章选文按标准单章 CFI 分段导出，不扩大选择范围', () async {
    final mapper = await factory.open(publication, reading);
    try {
      final a = await range(0, 'ghi');
      final b = await range(1, 'Second passage');
      final result = await mapper.encode(
        TextMultiChapterLocator([a, b]),
        expectedQuote: 'ghi\nSecond passage',
      );
      expect(result.cfis, hasLength(2));
      expect((await mapper.resolve(result.cfis[0])).quote, 'ghi');
      expect((await mapper.resolve(result.cfis[1])).quote, 'Second passage');
      await expectLater(
        mapper.resolve(
          'epubcfi(/8[spine],/2[first]!/4/4/1:0,/4[second]!/4/2/1:6)',
        ),
        throwsA(
          isA<EpubCfiMappingException>().having(
            (e) => e.reason,
            'reason',
            EpubCfiMappingReason.unsupportedFeature,
          ),
        ),
      );
    } finally {
      await mapper.close();
    }
  });

  test('标题被移除、空白内部、断言不符与代理对中间位置不跳到邻近文本', () async {
    final mapper = await factory.open(publication, reading);
    try {
      for (final value in [
        'epubcfi(/8/2!/4/2[removed]/1:0)',
        'epubcfi(/8/2!/4/4/2[em]/1:0)',
        'epubcfi(/8/2!/4/4/1:3)',
        'epubcfi(/8/2!/4/4[wrong]/1:0)',
        'epubcfi(/8/2!/4/4/1:0[incorrect,ab])',
      ]) {
        await expectLater(
          mapper.resolve(value),
          throwsA(isA<EpubCfiMappingException>()),
        );
      }
    } finally {
      await mapper.close();
    }
  });

  test('强身份与严格引文必须匹配，旧 locator 不被改变', () async {
    final mapper = await factory.open(publication, reading);
    try {
      final locator = await range(0, 'ghi');
      final result = await mapper.encode(locator);
      await expectLater(
        mapper.resolve(result.cfis.single, expectedQuote: 'other'),
        throwsA(
          isA<EpubCfiMappingException>().having(
            (e) => e.reason,
            'reason',
            EpubCfiMappingReason.assertionMismatch,
          ),
        ),
      );
      await expectLater(
        mapper.encode(
          locator,
          expectedSource: AnnotationSourceIdentity(
            scope: 'original-file',
            sha256: List.filled(64, '0').join(),
          ),
        ),
        throwsA(
          isA<EpubCfiMappingException>().having(
            (e) => e.reason,
            'reason',
            EpubCfiMappingReason.sourceMismatch,
          ),
        ),
      );
      expect(locator.textRange!.chapterKey, 'epub:first.xhtml#');
    } finally {
      await mapper.close();
    }
  });

  test('OPF 相对嵌套资源不改变本地章节身份', () async {
    await reading.close();
    await _epub(book, firstPath: 'Text/chapter-one.xhtml');
    reading = await LocalFlowReadingSessionFactory(
      sourceSnapshots: EpubSourceSnapshots(
        Directory('${root.path}/nested-inputs'),
      ),
    ).open(publication);
    final mapper = await factory.open(publication, reading);
    try {
      final locator = await range(0, 'ghi');
      final result = await mapper.encode(locator, expectedQuote: 'ghi');
      expect((await mapper.resolve(result.cfis.single)).quote, 'ghi');
      expect(locator.textRange!.chapterKey, 'epub:Text/chapter-one.xhtml#');
    } finally {
      await mapper.close();
    }
  });

  test('真实导出复用会话，缺证明和旧版本不补造 CFI，迁移目标独立核验', () async {
    const codec = JsonAnnotationAnchorProofCodec();
    final locator = await range(0, 'ghi');
    final source = (reading as FlowAnnotationEvidenceReadingSession)
        .annotationSourceIdentity!;
    String proof(AnnotationSourceIdentity source) => codec.encode(
      AnnotationAnchorProof(
        publicationId: publication.id,
        source: source,
        parts: [AnnotationAnchorPart(locator: locator, quote: 'ghi')],
      ),
    );
    ReadingAnnotation mark(String id, String? proof) => ReadingAnnotation(
      id: id,
      publicationId: publication.id,
      locator: locator,
      quote: 'ghi',
      note: '',
      color: AnnotationColor.yellow,
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
      anchorProof: proof,
    );
    final annotations = [
      mark('valid', proof(source)),
      mark('missing', null),
      mark(
        'migrated',
        proof(
          AnnotationSourceIdentity(
            scope: 'original-file',
            sha256: List.filled(64, '0').join(),
          ),
        ),
      ),
    ];
    var opens = 0;
    final supplement =
        await AnnotationCfiExport(
          sessions: LocalFlowReadingSessionFactory(
            sourceSnapshots: EpubSourceSnapshots(
              Directory('${root.path}/export-inputs'),
            ),
          ),
          mappings: (publication, session, {isCancelled}) {
            opens++;
            return factory.open(publication, session, isCancelled: isCancelled);
          },
          codec: codec,
        ).call(publication, annotations, {
          'migrated': AnnotationResolution(
            AnnotationResolutionState.valid,
            targetLocator: locator,
            targetQuote: 'ghi',
            targetProof: proof(source),
            bindingId: 'binding',
          ),
        });
    expect(opens, 1);
    final valid = supplement['valid'] as Map;
    expect((valid['original'] as Map)['cfis'], hasLength(1));
    expect(
      ((supplement['missing'] as Map)['original'] as Map)['reason'],
      'missingOrUnsupportedProof',
    );
    final migrated = supplement['migrated'] as Map;
    expect((migrated['original'] as Map)['reason'], 'sourceMismatch');
    expect((migrated['migrationTarget'] as Map)['cfis'], hasLength(1));
    for (final format in AnnotationExportFormat.values) {
      final text = utf8.decode(
        encodeAnnotations(
          publication,
          annotations,
          format,
          cfis: supplement,
        ).bytes,
      );
      expect(text, contains('epubcfi('));
      expect(text, contains('anchorProof'));
      expect(text, contains('locator'));
      expect(text, contains('migrationTarget'));
    }
    expect(await _snapshots(root), isEmpty);
  });

  test('原路径换成另一份有效文件时不使用旧会话身份补造映射', () async {
    await _epub(book, first: '<p>Different content.</p>');
    await expectLater(
      factory.open(publication, reading),
      throwsA(
        isA<EpubCfiMappingException>().having(
          (e) => e.reason,
          'reason',
          EpubCfiMappingReason.sourceMismatch,
        ),
      ),
    );
    expect(await _snapshots(root), isEmpty);
  });

  test('取消与关闭释放快照，不能晚到返回可用目标', () async {
    await expectLater(
      factory.open(publication, reading, isCancelled: () => true),
      throwsA(isA<EpubCfiMappingCancelled>()),
    );
    final mapper = await factory.open(publication, reading);
    final pending = mapper.resolve('epubcfi(/8/2!/4/4/1:0)');
    final rejected = expectLater(
      pending,
      throwsA(isA<EpubCfiMappingException>()),
    );
    await mapper.close();
    await rejected;
    expect(await _snapshots(root), isEmpty);
  });

  test('关闭阅读源后 CFI 会话不能继续映射，也不替调用方重开正文', () async {
    final mapper = await factory.open(publication, reading);
    await reading.close();
    try {
      await expectLater(
        mapper.resolve('epubcfi(/8/2!/4/4/1:0)'),
        throwsA(
          isA<EpubCfiMappingException>().having(
            (e) => e.reason,
            'reason',
            EpubCfiMappingReason.sourceUnavailable,
          ),
        ),
      );
    } finally {
      await mapper.close();
    }
    expect(await _snapshots(root), isEmpty);
  });
}

Future<List<FileSystemEntity>> _snapshots(Directory root) async {
  final directory = Directory('${root.path}/cfi-inputs');
  if (!await directory.exists()) return [];
  return directory
      .list()
      .where(
        (e) =>
            e is Directory &&
            e.uri.pathSegments
                .where((p) => p.isNotEmpty)
                .last
                .startsWith('.input-'),
      )
      .toList();
}

Future<File> _epub(
  File file, {
  String? first,
  String firstPath = 'first.xhtml',
}) async {
  final archive = Archive();
  void text(String name, String value) {
    final bytes = utf8.encode(value);
    archive.addFile(ArchiveFile(name, bytes.length, bytes));
  }

  text('mimetype', 'application/epub+zip');
  text(
    'META-INF/container.xml',
    '<container xmlns="urn:oasis:names:tc:opendocument:xmlns:container"><rootfiles><rootfile full-path="OPS/book.opf"/></rootfiles></container>',
  );
  text(
    'OPS/book.opf',
    '<package xmlns="http://www.idpf.org/2007/opf" version="2.0"><metadata xmlns:dc="http://purl.org/dc/elements/1.1/"><dc:title>CFI fixture</dc:title></metadata><manifest><item id="c1" href="$firstPath" media-type="application/xhtml+xml"/><item id="c2" href="second.xhtml" media-type="application/xhtml+xml"/><item id="toc" href="toc.ncx" media-type="application/x-dtbncx+xml"/></manifest><guide/><spine id="spine" toc="toc"><itemref id="first" idref="c1"/><itemref id="second" idref="c2"/></spine></package>',
  );
  text(
    'OPS/toc.ncx',
    '<ncx xmlns="http://www.daisy.org/z3986/2005/ncx/"><head/><docTitle><text>CFI</text></docTitle><navMap><navPoint id="c1" playOrder="1"><navLabel><text>First</text></navLabel><content src="$firstPath"/></navPoint><navPoint id="c2" playOrder="2"><navLabel><text>Second</text></navLabel><content src="second.xhtml"/></navPoint></navMap></ncx>',
  );
  text(
    'OPS/${Uri.decodeFull(firstPath)}',
    '<html xmlns="http://www.w3.org/1999/xhtml"><head><title>First</title></head><body>${first ?? '<h1 id="removed">Removed heading</h1><p id="p,a">ab😀<em id="em"> def</em> ghi &amp;.</p><p>Percent %20 stays literal.</p>'}</body></html>',
  );
  text(
    'OPS/second.xhtml',
    '<html xmlns="http://www.w3.org/1999/xhtml"><head/><body><p id="second-p">Second passage.</p></body></html>',
  );
  return file.writeAsBytes(ZipEncoder().encode(archive));
}
