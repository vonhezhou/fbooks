import 'dart:io';

import 'package:fbooks/application/backup/library_backup.dart';
import 'package:fbooks/data/backup/platform_backup_file_exchange.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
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
  const channel = MethodChannel('fbooks/file_actions');
  const plugin = MethodChannel('dev.fluttercommunity.plus/share');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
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
  tearDown(() async {
    messenger.setMockMethodCallHandler(channel, null);
    messenger.setMockMethodCallHandler(plugin, null);
    await root.delete(recursive: true);
  });
  group('Android backup snapshot lifecycle', () {
    late PlatformBackupFileExchange android;
    late Directory cache;
    late DateTime now;
    setUp(() {
      cache = Directory('${root.path}/fbooks-backup-share');
      now = DateTime.utc(2026, 12, 4);
      android = PlatformBackupFileExchange(
        operatingSystem: 'android',
        shareDirectory: () async => cache,
        now: () => now,
      );
      messenger.setMockMethodCallHandler(plugin, (_) async {
        fail('Android backup must not use the destructive plugin cache');
      });
    });
    Future<BackupExportOutcome> send() =>
        android.export(source.uri, x: 0, y: 0, width: 100, height: 40);
    test(
      'later export preserves first URI snapshot after source discard',
      () async {
        final shared = <File>[];
        messenger.setMockMethodCallHandler(channel, (call) async {
          expect(call.method, 'share');
          expect(call.arguments['mimeType'], 'application/zip');
          final file = File(call.arguments['path'] as String);
          expect(file.parent.parent.path, cache.path);
          expect(await file.readAsBytes(), await source.readAsBytes());
          shared.add(file);
          return shared.length == 1 ? 'selected' : 'unknown';
        });
        final bytes = await source.readAsBytes();
        expect(await send(), BackupExportOutcome.shared);
        await source.delete();
        await source.writeAsString('Second backup');
        expect(await send(), BackupExportOutcome.shared);
        await source.delete();
        expect(shared[0].path, isNot(shared[1].path));
        expect(await shared[0].readAsBytes(), bytes);
        expect(await shared[1].readAsString(), 'Second backup');
      },
    );
    test('cancel and native error clean only their own snapshot', () async {
      File? first;
      messenger.setMockMethodCallHandler(channel, (call) async {
        first = File(call.arguments['path'] as String);
        return 'selected';
      });
      await send();
      for (final failNative in [false, true]) {
        File? cancelled;
        messenger.setMockMethodCallHandler(channel, (call) async {
          cancelled = File(call.arguments['path'] as String);
          if (failNative) throw PlatformException(code: 'share_failed');
          return 'cancelled';
        });
        if (failNative) {
          await expectLater(send(), throwsA(isA<PlatformException>()));
        } else {
          expect(await send(), BackupExportOutcome.cancelled);
        }
        expect(await cancelled!.parent.exists(), isFalse);
        expect(await first!.exists(), isTrue);
        expect(await source.exists(), isTrue);
      }
    });
    test(
      'copy failure does not call native and next export recovers',
      () async {
        var calls = 0;
        messenger.setMockMethodCallHandler(channel, (_) async {
          calls++;
          return 'selected';
        });
        await source.delete();
        await expectLater(send(), throwsA(isA<FileSystemException>()));
        expect(calls, 0);
        expect(await cache.list().toList(), isEmpty);
        await source.writeAsString('Recovered');
        expect(await send(), BackupExportOutcome.shared);
        expect(calls, 1);
      },
    );
    test(
      'prunes only expired marked snapshots and preserves active handoff',
      () async {
        File? active;
        var calls = 0;
        messenger.setMockMethodCallHandler(channel, (call) async {
          calls++;
          final file = File(call.arguments['path'] as String);
          if (calls == 1) {
            active = file;
            now = now.add(const Duration(days: 8));
            expect(await send(), BackupExportOutcome.shared);
            expect(await file.exists(), isTrue);
          }
          return 'selected';
        });
        expect(await send(), BackupExportOutcome.shared);
        final unmarked = await Directory('${cache.path}/request-unmarked')
            .create();
        await File('${unmarked.path}/unrelated').writeAsString('Keep');
        expect(await send(), BackupExportOutcome.shared);
        expect(await active!.parent.exists(), isFalse);
        expect(await unmarked.exists(), isTrue);
        expect(await source.exists(), isTrue);
      },
    );
  });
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
