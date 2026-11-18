import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:fbooks/application/library/local_publication_importer.dart';
import 'package:fbooks/data/import/android_document_folder_picker.dart';
import 'package:fbooks/data/reader/local_document_bundle.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('fbooks/document_folder');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late Directory temporary;
  late List<String> reads;
  late int releases;
  late String entry;
  late bool cancelled;
  late bool failRead;
  final content = {
    'docs/entry.md': '# Authorized book\n\n[Next](../next.html)\n\n![Cover](../images/cover.svg)\n\n![Outside](../../secret.svg)',
    'next.html': '<p>Second chapter</p>',
    'images/cover.svg': '<svg xmlns="http://www.w3.org/2000/svg" width="10" height="10"><rect width="10" height="10"/></svg>',
    'unused.txt': 'Do not copy',
  };
  setUp(() async {
    temporary = await Directory.systemTemp.createTemp(
      'fbooks-android-picker-test-',
    );
    reads = [];
    releases = 0;
    entry = 'docs/entry.md';
    cancelled = false;
    failRead = false;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'release') {
        releases++;
        return null;
      }
      if (call.method == 'pick') {
        expect((call.arguments as Map)['extensions'], ['md', 'markdown']);
        return cancelled
            ? null
            : {
                'token': 'lease',
                'entry': entry,
                'source': 'content://documents/selected',
              };
      }
      expect(call.method, 'read');
      final args = call.arguments as Map;
      expect(args['token'], 'lease');
      final name = args['path'] as String;
      reads.add(name);
      if (failRead) throw PlatformException(code: 'read_failed');
      return content[name] == null
          ? null
          : Uint8List.fromList(utf8.encode(content[name]!));
    });
  });
  tearDown(() async {
    messenger.setMockMethodCallHandler(channel, null);
    await temporary.delete(recursive: true);
  });
  Future<LocalPublicationCandidate?> pick() =>
      AndroidDocumentFolderPicker(temporary: () async => temporary)
          .pick(format: PublicationFormat.markdown);

  test('authorized resource reads retain only references and release scope and staged bundle', () async {
    final candidate = (await pick())!;
    expect(candidate.fileName, 'entry.md');
    expect(candidate.sourceLocation!.scheme, 'content');
    expect(candidate.resourceRoot, isNull);
    expect(releases, 1);
    expect(
      reads,
      containsAll(['docs/entry.md', 'next.html', 'images/cover.svg']),
    );
    expect(
      reads.any((name) => name.contains('secret') || name.contains('unused')),
      false,
    );
    final archive = ZipDecoder().decodeBytes(
      await File.fromUri(candidate.location).readAsBytes(),
    );
    expect(
      archive.files.map((file) => file.name),
      containsAll([
        'content/docs/entry.md',
        'content/next.html',
        'content/images/cover.svg',
      ]),
    );
    expect(archive.files.any((file) => file.name.contains('unused')), false);
    archive.clear();
    final book = await openLocalDocumentBundle(
      candidate.location.toFilePath(),
      isMarkdown: true,
    );
    expect((await book.chapter(0)).text, contains('Authorized book'));
    await Future.wait([
      candidate.access!.release(),
      candidate.access!.release(),
    ]);
    expect(await temporary.list().toList(), isEmpty);
  });
  test('cancel does not read or allocate and failed reads clean the scope and staging', () async {
    cancelled = true;
    expect(await pick(), isNull);
    expect(releases, 0);
    expect(reads, isEmpty);
    cancelled = false;
    failRead = true;
    await expectLater(pick(), throwsA(isA<PlatformException>()));
    expect(releases, 1);
    expect(await temporary.list().toList(), isEmpty);
  });
  test(
    'outside and wrong-format entries are rejected before resource reads',
    () async {
      for (final invalid in [
        '../entry.md',
        '/entry.md',
        'docs/../entry.md',
        'docs\\entry.md',
        'entry.html',
      ]) {
        entry = invalid;
        await expectLater(pick(), throwsFormatException);
      }
      expect(reads, isEmpty);
      expect(releases, 5);
      expect(await temporary.list().toList(), isEmpty);
    },
  );
}
