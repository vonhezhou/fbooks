import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:fbooks/application/library/local_publication_drop_importer.dart';
import 'package:fbooks/application/library/local_publication_importer.dart';
import 'package:fbooks/data/import/desktop_publication_drop_importer.dart';
import 'package:fbooks/data/import/file_picker_document_folder_picker.dart';
import 'package:flutter_test/flutter_test.dart';

class _Importer implements LocalPublicationImporter {
  final received = <LocalPublicationCandidate>[];
  Future<LocalPublicationImportResult> Function(LocalPublicationCandidate)?
  action;

  @override
  Future<LocalPublicationImportResult> importCandidates(
    List<LocalPublicationCandidate> candidates, {
    bool groupAudioByMetadata = true,
  }) async {
    received.addAll(candidates);
    return action?.call(candidates.single) ??
        LocalPublicationImportResult(
          imported: [],
          duplicates: candidates,
          unsupported: [],
        );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late Directory root;
  late File book;
  late File document;
  late _Importer importer;
  setUp(() async {
    root = await Directory.systemTemp.createTemp('fbooks-drop-');
    book = await File('${root.path}/book.txt').writeAsString('Book');
    document = await File('${root.path}/index.md').writeAsString('# Entry');
    importer = _Importer();
  });
  tearDown(() => root.delete(recursive: true));

  test('shared document reselects its resource folder and verifies the entry bytes', () async {
    final queued = await File('${root.path}/queued.md')
        .writeAsString('# Entry');
    var entries = 0;
    final picker = FilePickerDocumentFolderPicker(
      chooseDirectory: () async => root.path,
      chooseEntry: (directory, extensions) async {
        entries++;
        return document.path;
      },
    );
    final drop = DesktopPublicationDropImporter(importer, picker);
    await drop.import([
      LocalPublicationDrop(location: queued.uri, fromShare: true),
    ]);
    expect(entries, 1);
    expect(
      importer.received.single.location,
      File(await document.resolveSymbolicLinks()).uri,
    );
    expect(
      importer.received.single.resourceRoot,
      Directory(await root.resolveSymbolicLinks()).uri,
    );
    await queued.writeAsString('# Different document');
    await expectLater(
      drop.import([
        LocalPublicationDrop(location: queued.uri, fromShare: true),
      ]),
      throwsFormatException,
    );
    expect(importer.received, hasLength(1));
  });

  test(
    'folder and document drops retain the selected resource root and entry',
    () async {
      var directories = 0;
      var entries = 0;
      final picker = FilePickerDocumentFolderPicker(
        chooseDirectory: () async {
          directories++;
          return root.path;
        },
        chooseEntry: (path, extensions) async {
          entries++;
          return document.path;
        },
      );
      final drop = DesktopPublicationDropImporter(importer, picker);
      final result = await drop.import([
        LocalPublicationDrop(location: root.uri),
        LocalPublicationDrop(location: document.uri),
        LocalPublicationDrop(location: book.uri),
      ]);
      expect(directories, 1);
      expect(entries, 1);
      expect(result!.duplicates, hasLength(3));
      expect(
        importer.received.take(2).map((c) => c.resourceRoot),
        everyElement(Directory(await root.resolveSymbolicLinks()).uri),
      );
      expect(importer.received.last.resourceRoot, isNull);
    },
  );

  test('security-scoped access lasts until copying completes', () async {
    final events = <String>[];
    final copying = Completer<void>();
    final copyStarted = Completer<void>();
    importer.action = (candidate) async {
      events.add('copy');
      copyStarted.complete();
      await copying.future;
      return LocalPublicationImportResult(
        imported: [],
        duplicates: [candidate],
        unsupported: [],
      );
    };
    final drop = DesktopPublicationDropImporter(
      importer,
      FilePickerDocumentFolderPicker(),
      startAccess: (_) async {
        events.add('start');
        return true;
      },
      stopAccess: (_) async {
        events.add('stop');
        return true;
      },
    );
    final result = drop.import([
      LocalPublicationDrop(
        location: book.uri,
        appleBookmark: Uint8List.fromList([1]),
      ),
    ]);
    await copyStarted.future;
    expect(events, ['start', 'copy']);
    copying.complete();
    expect((await result)!.duplicates, hasLength(1));
    expect(events, ['start', 'copy', 'stop']);
  });

  test('cancellation and failed imports release access, denied access stops before copying', () async {
    var stops = 0;
    var allow = true;
    final drop = DesktopPublicationDropImporter(
      importer,
      FilePickerDocumentFolderPicker(chooseDirectory: () async => null),
      startAccess: (_) async => allow,
      stopAccess: (_) async {
        stops++;
        return true;
      },
    );
    LocalPublicationDrop item(Uri uri) => LocalPublicationDrop(
      location: uri,
      appleBookmark: Uint8List.fromList([1]),
    );
    expect(await drop.import([item(document.uri)]), isNull);
    expect(stops, 1);
    importer.action = (_) async => throw StateError('copy failed');
    await expectLater(drop.import([item(book.uri)]), throwsStateError);
    expect(stops, 2);
    allow = false;
    await expectLater(
      drop.import([item(book.uri)]),
      throwsA(isA<FileSystemException>()),
    );
    expect(importer.received, hasLength(1));
    expect(stops, 2);
  });

  test(
    'missing and non-file drops fail before entering the importer',
    () async {
      final drop = DesktopPublicationDropImporter(
        importer,
        FilePickerDocumentFolderPicker(),
      );
      await expectLater(
        drop.import([
          LocalPublicationDrop(
            location: Uri.parse('https://example.org/book.txt'),
          ),
        ]),
        throwsFormatException,
      );
      await expectLater(
        drop.import([
          LocalPublicationDrop(location: File('${root.path}/missing.txt').uri),
        ]),
        throwsA(isA<FileSystemException>()),
      );
      expect(importer.received, isEmpty);
    },
  );

  test(
    'mixed results aggregate and cleanup failure preserves committed results',
    () async {
      importer.action = (candidate) async => LocalPublicationImportResult(
        imported: [],
        duplicates: candidate.fileName.endsWith('.txt') ? [candidate] : [],
        unsupported: candidate.fileName.endsWith('.bin') ? [candidate] : [],
      );
      final other = await File('${root.path}/other.bin').writeAsString('Other');
      final drop = DesktopPublicationDropImporter(
        importer,
        FilePickerDocumentFolderPicker(),
        startAccess: (_) async => true,
        stopAccess: (_) async => throw StateError('release failed'),
      );
      final result = await drop.import([
        LocalPublicationDrop(
          location: book.uri,
          appleBookmark: Uint8List.fromList([1]),
        ),
        LocalPublicationDrop(location: other.uri),
      ]);
      expect(
        result!.duplicates.single.location,
        File(await book.resolveSymbolicLinks()).uri,
      );
      expect(
        result.unsupported.single.location,
        File(await other.resolveSymbolicLinks()).uri,
      );
    },
  );
}
