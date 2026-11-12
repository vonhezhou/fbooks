import 'dart:io';
import 'dart:typed_data';

import 'package:fbooks/data/fonts/local_reader_font_repository.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_test/flutter_test.dart';

// 只供容器校验与外部字体引擎替身使用，非可渲染的字形字体。
Uint8List containerFont() {
  const tags = ['head', 'maxp', 'cmap', 'name', 'glyf', 'loca'];
  final bytes = Uint8List(12 + tags.length * 20);
  final data = ByteData.sublistView(bytes);
  data.setUint32(0, 0x00010000);
  data.setUint16(4, tags.length);
  for (var index = 0; index < tags.length; index++) {
    final start = 12 + index * 16;
    bytes.setRange(start, start + 4, tags[index].codeUnits);
    data.setUint32(start + 8, 12 + tags.length * 16 + index * 4);
    data.setUint32(start + 12, 4);
  }
  return bytes;
}

class CancelPicker extends FilePicker {
  @override
  Future<FilePickerResult?> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    dynamic onFileLoading,
    bool allowCompression = true,
    int compressionQuality = 30,
    bool allowMultiple = false,
    bool withData = false,
    bool withReadStream = false,
    bool lockParentWindow = false,
    bool readSequential = false,
  }) async => null;
}

void main() {
  late Directory root;
  setUp(() async {
    root = await Directory.systemTemp.createTemp('reader-fonts-');
  });
  tearDown(() async {
    await root.delete(recursive: true);
  });

  test(
    'imports content once, persists independently, and reloads after restart',
    () async {
      final registered = <String>[];
      final repository = LocalReaderFontRepository(
        directory: () async => root,
        register: (family, bytes) async {
          registered.add(family);
        },
      );
      final font = await repository.importBytes('中文字体.ttf', containerFont());
      final duplicate = await repository.importBytes(
        'renamed.ttf',
        containerFont(),
      );
      expect(duplicate.id, font.id);
      expect(registered, hasLength(1));
      expect(await root.list().length, 1);
      final restarted = LocalReaderFontRepository(
        directory: () async => root,
        register: (family, bytes) async {
          registered.add(family);
        },
      );
      final restored = (await restarted.load()).last;
      expect(restored.id, font.id);
      expect(restored.name, 'renamed.ttf');
      expect(restored.available, isTrue);
      expect(registered, hasLength(2));
    },
  );

  test(
    'registration failure leaves no managed font and permits retry',
    () async {
      var fail = true;
      final repository = LocalReaderFontRepository(
        directory: () async => root,
        register: (_, _) async {
          if (fail) throw StateError('engine');
        },
      );
      await expectLater(
        repository.importBytes('font.ttf', containerFont()),
        throwsStateError,
      );
      expect(await root.list().length, 0);
      fail = false;
      await repository.importBytes('font.ttf', containerFont());
      expect((await repository.load()).last.available, isTrue);
    },
  );

  test(
    'corrupt or missing fonts retain identity, degrade, and can be reimported',
    () async {
      final repository = LocalReaderFontRepository(
        directory: () async => root,
        register: (_, _) async {},
      );
      final font = await repository.importBytes('font.ttf', containerFont());
      final stored = File('${root.path}/${font.id}/font.bin');
      await stored.writeAsBytes([1, 2, 3]);
      final unavailable = (await repository.load()).last;
      expect(unavailable.id, font.id);
      expect(unavailable.available, isFalse);
      expect(unavailable.family, isNull);
      await repository.importBytes('font.ttf', containerFont());
      expect((await repository.load()).last.available, isTrue);
      await stored.delete();
      expect((await repository.load()).last.available, isFalse);
    },
  );

  test('cancelled native picker creates no font', () async {
    final repository = LocalReaderFontRepository(
      directory: () async => root,
      picker: CancelPicker(),
    );
    expect(await repository.pickAndImport(), isNull);
    expect(await root.list().length, 0);
  });

  test('rejects truncated, collection, duplicate, out of bounds and missing tables', () {
    for (final bytes in [
      Uint8List(0),
      Uint8List.fromList('ttcfxxxxxxxx'.codeUnits),
      containerFont()..[4] = 255,
      containerFont()..[23] = 255,
      containerFont()..[12] = 0,
      containerFont()..setRange(28, 32, 'head'.codeUnits),
    ]) {
      expect(() => validateFont(bytes), throwsFormatException);
    }
  });

  test('storage failure reports failure and keeps selected preferences independent', () async {
    final file = File('${root.path}/blocked');
    await file.writeAsString('occupied');
    final repository = LocalReaderFontRepository(
      directory: () async => Directory(file.path),
      register: (_, _) async {},
    );
    await expectLater(
      repository.importBytes('font.ttf', containerFont()),
      throwsA(isA<FileSystemException>()),
    );
    expect(await file.readAsString(), 'occupied');
  });
}
