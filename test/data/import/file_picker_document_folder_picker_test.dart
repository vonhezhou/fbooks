import 'dart:io';

import 'package:fbooks/data/import/file_picker_document_folder_picker.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'folder picker selects a constrained entry and retains the authorized root',
    () async {
      final root = await Directory.systemTemp.createTemp(
        'fbooks-folder-picker-',
      );
      addTearDown(() => root.delete(recursive: true));
      final file = await File('${root.path}/entry.md').writeAsString('# Entry');
      final picker = FilePickerDocumentFolderPicker(
        chooseDirectory: () async => root.path,
        chooseEntry: (directory, extensions) async {
          expect(directory, await root.resolveSymbolicLinks());
          expect(extensions, ['md', 'markdown']);
          return file.path;
        },
      );
      final candidate = await picker.pick(format: PublicationFormat.markdown);
      expect(candidate!.fileName, 'entry.md');
      expect(candidate.location, File(await file.resolveSymbolicLinks()).uri);
      expect(
        candidate.resourceRoot,
        Directory(await root.resolveSymbolicLinks()).uri,
      );
    },
  );

  test(
    'canceling either panel stops selection and outside entries are rejected',
    () async {
      var entryCalls = 0;
      final canceled = FilePickerDocumentFolderPicker(
        chooseDirectory: () async => null,
        chooseEntry: (_, _) async {
          entryCalls++;
          return null;
        },
      );
      expect(await canceled.pick(), isNull);
      expect(entryCalls, 0);
      final root = await Directory.systemTemp.createTemp(
        'fbooks-folder-cancel-',
      );
      addTearDown(() => root.delete(recursive: true));
      final inside = Directory('${root.path}/inside');
      await inside.create();
      final outside = await File('${root.path}/outside.html')
          .writeAsString('<p>Body</p>');
      final picker = FilePickerDocumentFolderPicker(
        chooseDirectory: () async => inside.path,
        chooseEntry: (_, _) async => outside.path,
      );
      await expectLater(picker.pick(), throwsFormatException);
      final canceledEntry = FilePickerDocumentFolderPicker(
        chooseDirectory: () async => inside.path,
        chooseEntry: (_, _) async => null,
      );
      expect(await canceledEntry.pick(), isNull);
    },
  );
}
