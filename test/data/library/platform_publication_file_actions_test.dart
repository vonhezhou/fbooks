import 'dart:io';

import 'package:fbooks/application/library/publication_file_actions.dart';
import 'package:fbooks/data/library/platform_publication_file_actions.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const share = MethodChannel('dev.fluttercommunity.plus/share');
  const files = MethodChannel('fbooks/file_actions');
  late Directory root;
  late File source;
  late PreparedPublicationExport prepared;
  setUp(() async {
    root = await Directory.systemTemp.createTemp('fbooks-share-platform-');
    source = await File('${root.path}/book, with spaces.txt')
        .writeAsString('Contents');
    prepared = PreparedPublicationExport(
      location: source.uri,
      fileName: 'book-name.txt',
      mimeType: 'text/plain',
      release: (_) async {},
    );
  });
  tearDown(() async {
    messenger.setMockMethodCallHandler(share, null);
    messenger.setMockMethodCallHandler(files, null);
    await root.delete(recursive: true);
  });
  test('native sharing retains file URI, MIME and iPad anchor, with distinct cancellation and unknown outcomes', () async {
    var response = 'selected-service';
    Map? params;
    messenger.setMockMethodCallHandler(share, (call) async {
      expect(call.method, 'share');
      params = call.arguments as Map;
      return response;
    });
    final platform = PlatformPublicationFileActions(operatingSystem: 'ios');
    Future<PublicationShareOutcome> invoke() =>
        platform.share(prepared, x: 10, y: 20, width: 48, height: 48);
    expect(await invoke(), PublicationShareOutcome.selected);
    expect(params!['paths'], [source.path]);
    expect(params!['mimeTypes'], ['text/plain']);
    expect(params!['originWidth'], 48);
    response = '';
    expect(await invoke(), PublicationShareOutcome.cancelled);
    response = 'dev.fluttercommunity.plus/share/unavailable';
    expect(await invoke(), PublicationShareOutcome.unknown);
  });
  test('Android hands the retained snapshot to its native provider with distinct outcomes', () async {
    var response = 'selected';
    var pluginCalls = 0;
    Map? arguments;
    messenger.setMockMethodCallHandler(share, (call) async {
      pluginCalls++;
      return 'legacy-target';
    });
    messenger.setMockMethodCallHandler(files, (call) async {
      expect(call.method, 'share');
      arguments = call.arguments as Map;
      return response;
    });
    final platform = PlatformPublicationFileActions(operatingSystem: 'android');
    Future<PublicationShareOutcome> invoke() =>
        platform.share(prepared, x: 10, y: 20, width: 48, height: 48);
    expect(await invoke(), PublicationShareOutcome.selected);
    expect(arguments, {'path': source.path, 'mimeType': 'text/plain'});
    response = 'cancelled';
    expect(await invoke(), PublicationShareOutcome.cancelled);
    response = 'unknown';
    expect(await invoke(), PublicationShareOutcome.unknown);
    response = 'future-status';
    expect(await invoke(), PublicationShareOutcome.unknown);
    expect(pluginCalls, 0);
  });

  test('Android native errors propagate without falling back to the destructive shared cache', () async {
    var pluginCalls = 0;
    messenger.setMockMethodCallHandler(share, (call) async {
      pluginCalls++;
      return 'legacy-target';
    });
    messenger.setMockMethodCallHandler(files, (call) async {
      throw PlatformException(code: 'share_busy');
    });
    final platform = PlatformPublicationFileActions(operatingSystem: 'android');
    await expectLater(
      platform.share(prepared, x: 0, y: 0, width: 48, height: 48),
      throwsA(
        isA<PlatformException>().having(
          (error) => error.code,
          'code',
          'share_busy',
        ),
      ),
    );
    expect(pluginCalls, 0);
  });

  test('copy export is atomic, cancellation leaves files alone and retries never overwrite prior output', () async {
    String? destination;
    final platform = PlatformPublicationFileActions(
      operatingSystem: 'linux',
      chooseDirectory: () async => destination,
    );
    expect(platform.canShareFiles, false);
    expect(await platform.saveCopy(prepared), false);
    destination = (await Directory('${root.path}/out').create()).path;
    expect(await platform.saveCopy(prepared), true);
    expect(await platform.saveCopy(prepared), true);
    final outputs = await Directory(destination).list().toList();
    expect(outputs, hasLength(2));
    for (final file in outputs) {
      expect(await File(file.path).readAsString(), 'Contents');
    }
    await source.delete();
    await expectLater(
      platform.saveCopy(prepared),
      throwsA(isA<FileSystemException>()),
    );
    expect(await Directory(destination).list().toList(), hasLength(2));
  });
  test('reveal uses native macOS channel and argument arrays on Windows/Linux without shell interpolation', () async {
    Uri? selected;
    messenger.setMockMethodCallHandler(files, (call) async {
      expect(call.method, 'reveal');
      selected = Uri.parse(call.arguments as String);
      return null;
    });
    await PlatformPublicationFileActions(operatingSystem: 'macos')
        .reveal(source.uri);
    expect(selected, source.uri);
    final calls = <List<Object>>[];
    Future<int> run(String command, List<String> args) async {
      calls.add([command, args]);
      return 0;
    }

    await PlatformPublicationFileActions(
      operatingSystem: 'windows',
      run: run,
    ).reveal(source.uri);
    expect(calls.last, [
      'explorer.exe',
      ['/select,', source.path],
    ]);
    await PlatformPublicationFileActions(
      operatingSystem: 'linux',
      run: run,
    ).reveal(source.uri);
    final arguments = calls.last[1] as List<String>;
    expect(
      arguments,
      contains('array:string:${source.uri.toString().replaceAll(',', '%2C')}'),
    );
    await expectLater(
      PlatformPublicationFileActions(
        operatingSystem: 'linux',
        run: (_, _) async => 1,
      ).reveal(source.uri),
      throwsA(isA<FileSystemException>()),
    );
    await source.delete();
    await expectLater(
      PlatformPublicationFileActions(operatingSystem: 'macos')
          .reveal(source.uri),
      throwsA(isA<FileSystemException>()),
    );
  });
}
