import 'dart:io';

import 'package:fbooks/application/backup/library_backup.dart';
import 'package:fbooks/data/backup/platform_backup_file_exchange.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_test/flutter_test.dart';

class BackupPicker extends FilePicker {
  String? directory;
  String? selected;
  FileType? requestedType;
  List<String>? extensions;
  @override
  Future<String?> getDirectoryPath({
    String? dialogTitle,
    bool lockParentWindow = false,
    String? initialDirectory,
  }) async => directory;
  @override
  Future<FilePickerResult?> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    void Function(FilePickerStatus)? onFileLoading,
    bool allowCompression = false,
    int compressionQuality = 0,
    bool allowMultiple = false,
    bool withData = false,
    bool withReadStream = false,
    bool lockParentWindow = false,
    bool readSequential = false,
  }) async {
    requestedType = type;
    extensions = allowedExtensions;
    return selected == null
        ? null
        : FilePickerResult([
            PlatformFile(name: 'backup.zip', path: selected, size: 0),
          ]);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  late Directory target;
  late File source;
  late BackupPicker picker;
  final exchange = PlatformBackupFileExchange();
  Future<BackupExportOutcome> export() =>
      exchange.export(source.uri, x: 0, y: 0, width: 100, height: 40);
  setUp(() async {
    root = await Directory.systemTemp.createTemp('fbooks-backup-exchange-');
    target = await Directory('${root.path}/target').create();
    source = await File('${root.path}/backup.zip')
        .writeAsBytes(List<int>.generate(1024 * 1024, (i) => i % 256));
    picker = BackupPicker()..directory = target.path;
    FilePicker.platform = picker;
  });
  tearDown(() => root.delete(recursive: true));
  test('ZIP picker returns selected path and supports cancellation', () async {
    expect(await exchange.pick(), isNull);
    picker.selected = source.path;
    expect(await exchange.pick(), source.uri);
    expect(picker.requestedType, FileType.custom);
    expect(picker.extensions, ['zip']);
  });
  test(
    'desktop export streams bytes into unique archives without overwriting',
    () async {
      for (var i = 0; i < 2; i++) {
        expect(await export(), BackupExportOutcome.saved);
      }
      final files = await target
          .list()
          .where((entity) => entity is File)
          .cast<File>()
          .toList();
      expect(files, hasLength(2));
      for (final file in files) {
        expect(file.path, endsWith('.zip'));
        expect(await file.readAsBytes(), await source.readAsBytes());
      }
    },
  );
  test('cancelled directory selection writes no file', () async {
    picker.directory = null;
    expect(await export(), BackupExportOutcome.cancelled);
    expect(await target.list().toList(), isEmpty);
  });
  test('copy failure leaves no partial file and allows retry', () async {
    final bytes = await source.readAsBytes();
    await source.delete();
    await expectLater(export(), throwsA(isA<FileSystemException>()));
    expect(await target.list().toList(), isEmpty);
    await source.writeAsBytes(bytes);
    expect(await export(), BackupExportOutcome.saved);
  });
}
