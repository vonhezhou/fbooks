import 'dart:io';

import 'package:fbooks/data/import/ios_document_folder_picker.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('fbooks/document_folder');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test(
    'original entry stays under authorized root until released once',
    () async {
      final root = await Directory.systemTemp.createTemp('fbooks-ios-folder-');
      addTearDown(() => root.delete(recursive: true));
      final entry = await File('${root.path}/entry.md')
          .writeAsString('# Entry');
      var releases = 0;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'release') {
          expect(call.arguments, 'lease');
          releases++;
          return null;
        }
        expect((call.arguments as Map)['extensions'], ['md', 'markdown']);
        return {
          'token': 'lease',
          'directory': root.uri.toString(),
          'entry': entry.uri.toString(),
        };
      });
      final candidate = await IosDocumentFolderPicker().pick(
        format: PublicationFormat.markdown,
      );
      expect(candidate!.fileName, 'entry.md');
      expect(
        candidate.resourceRoot,
        Directory(await root.resolveSymbolicLinks()).uri,
      );
      expect(releases, 0);
      await Future.wait([
        candidate.access!.release(),
        candidate.access!.release(),
      ]);
      expect(releases, 1);
    },
  );

  test(
    'validation failure releases scope and cancellation has no lease',
    () async {
      final root = await Directory.systemTemp.createTemp('fbooks-ios-outside-');
      addTearDown(() => root.delete(recursive: true));
      final inside = await Directory('${root.path}/inside').create();
      final entry = await File('${root.path}/entry.md')
          .writeAsString('# Entry');
      var releases = 0;
      var cancel = false;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'release') {
          releases++;
          return null;
        }
        if (cancel) return null;
        return {
          'token': 'lease',
          'directory': inside.uri.toString(),
          'entry': entry.uri.toString(),
        };
      });
      await expectLater(
        IosDocumentFolderPicker().pick(),
        throwsFormatException,
      );
      expect(releases, 1);
      cancel = true;
      expect(await IosDocumentFolderPicker().pick(), isNull);
      expect(releases, 1);
    },
  );
}
