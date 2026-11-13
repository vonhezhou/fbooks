import 'dart:io';

import 'package:fbooks/application/library/local_publication_importer.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as path;

class FilePickerDocumentFolderPicker implements LocalDocumentFolderPicker {
  FilePickerDocumentFolderPicker({
    Future<String?> Function()? chooseDirectory,
    Future<String?> Function(String, List<String>)? chooseEntry,
  }) : _chooseDirectory =
           chooseDirectory ?? (() => FilePicker.platform.getDirectoryPath()),
       _chooseEntry = chooseEntry ?? _entry;
  final Future<String?> Function() _chooseDirectory;
  final Future<String?> Function(String, List<String>) _chooseEntry;

  static Future<String?> _entry(
    String directory,
    List<String> extensions,
  ) async => (await FilePicker.platform.pickFiles(
    initialDirectory: directory,
    type: FileType.custom,
    allowedExtensions: extensions,
  ))?.files.singleOrNull?.path;

  @override
  Future<LocalPublicationCandidate?> pick({PublicationFormat? format}) async {
    final chosen = await _chooseDirectory();
    if (chosen == null) return null;
    final root = await Directory(chosen).resolveSymbolicLinks();
    final extensions = PublicationFormatDetector.documentFolderExtensions
        .where(
          (extension) =>
              format == null ||
              PublicationFormatDetector.fromFileName('entry.$extension') ==
                  format,
        )
        .toList();
    final selected = await _chooseEntry(root, extensions);
    if (selected == null) return null;
    final entry = await File(selected).resolveSymbolicLinks();
    final detected = PublicationFormatDetector.fromFileName(entry);
    if (!path.isWithin(root, entry) ||
        detected != PublicationFormat.markdown &&
            detected != PublicationFormat.html ||
        format != null && detected != format) {
      throw const FormatException(
        'Choose an entry document within the selected directory',
      );
    }
    return LocalPublicationCandidate(
      fileName: path.relative(entry, from: root),
      location: File(entry).uri,
      resourceRoot: Directory(root).uri,
    );
  }
}
