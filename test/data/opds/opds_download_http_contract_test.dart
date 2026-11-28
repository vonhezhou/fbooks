import 'dart:async';
import 'dart:io';

import 'package:fbooks/application/opds/opds_acquisition_importer.dart';
import 'package:fbooks/application/opds/opds_catalog.dart';
import 'package:fbooks/data/opds/http_remote_asset_fetcher.dart';
import 'package:fbooks/data/storage/managed_asset_store.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import '../../support/mansou_fakes.dart';
import '../../support/opds_fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  late MemoryMansouPublications repository;
  late http.Client client;
  const channel = MethodChannel('plugins.flutter.io/path_provider');
  setUp(() async {
    root = await Directory.systemTemp.createTemp('fbooks-opds-http-');
    repository = MemoryMansouPublications();
    // 仅此本机契约客户端绕过 Widget 测试默认的 HTTP 400 替身。
    client = HttpOverrides.runWithHttpOverrides(
      http.Client.new,
      _RealHttpOverrides(),
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'getApplicationSupportDirectory') return root.path;
          throw MissingPluginException();
        });
  });
  tearDown(() async {
    client.close();
    await repository.close();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    await root.delete(recursive: true);
  });

  Future<void> acquire(
    HttpServer server,
    String name, {
    OpdsDownloadCancellation? cancellation,
    void Function(OpdsDownloadProgress)? onProgress,
  }) async {
    final endpoint = Uri.parse('http://127.0.0.1:${server.port}/');
    await OpdsAcquisitionImporter(
      repository,
      HttpRemoteAssetFetcher(client),
      AppSupportManagedAssetStore(),
      credentialsRepository: FakeOpdsCredentialsRepository(),
    ).acquire(
      source: LibrarySource(
        id: 'http-contract',
        kind: LibrarySourceKind.opds,
        name: 'Contract',
        endpoint: endpoint,
      ),
      publication: const OpdsPublication(
        title: 'Contract text',
        authors: [],
        acquisitions: [],
      ),
      acquisition: OpdsAcquisition(href: endpoint.resolve(name)),
      cancellation: cancellation,
      onProgress: onProgress,
    );
  }

  test(
    'real HTTP success, 404 and subsequent acquisition share one client',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final subscription = server.listen((request) async {
        expect(request.headers.value('authorization'), isNull);
        if (request.uri.path == '/missing.txt') {
          request.response.statusCode = 404;
        } else {
          request.response.headers.contentType = ContentType.text;
          request.response.write('Offline text.');
        }
        await request.response.close();
      });
      addTearDown(() async {
        await server.close(force: true);
        await subscription.cancel();
      });
      await expectLater(
        acquire(server, 'missing.txt'),
        throwsA(
          isA<http.ClientException>().having(
            (e) => e.message,
            'status',
            contains('404'),
          ),
        ),
      );
      expect(repository.items, isEmpty);
      expect(
        await root.list(recursive: true).where((e) => e is File).toList(),
        isEmpty,
      );
      await acquire(server, 'book.txt');
      final local = repository.items.single.assets.singleWhere(
        (asset) => asset.kind == PublicationAssetKind.managedFile,
      );
      expect(
        await File.fromUri(local.location).readAsString(),
        'Offline text.',
      );
      expect(
        await root.list(recursive: true).where((e) => e is File).toList(),
        hasLength(1),
      );
    },
  );

  for (final headersSent in [false, true]) {
    test(
      'real OPDS cancellation clears staging headersSent=$headersSent',
      () async {
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        final entered = Completer<void>();
        final release = Completer<void>();
        final firstChunk = Completer<void>();
        final subscription = server.listen((request) async {
          try {
            request.response.bufferOutput = false;
            if (request.uri.path == '/stall.txt') {
              if (headersSent) {
                request.response.write('Partial text.');
                await request.response.flush();
              }
              entered.complete();
              await release.future;
            } else {
              request.response.write('Recovered text.');
            }
            await request.response.close();
          } on IOException {
            // 客户端取消连接后，服务器关闭已中断的响应。
          }
        });
        addTearDown(() async {
          if (!release.isCompleted) release.complete();
          await server.close(force: true);
          await subscription.cancel();
        });
        final token = OpdsDownloadCancellation();
        final expected = expectLater(
          acquire(
            server,
            'stall.txt',
            cancellation: token,
            onProgress: (_) {
              if (!firstChunk.isCompleted) firstChunk.complete();
            },
          ).timeout(const Duration(seconds: 5)),
          throwsA(isA<OpdsDownloadCancelled>()),
        );
        await entered.future.timeout(const Duration(seconds: 5));
        if (headersSent) {
          await firstChunk.future.timeout(const Duration(seconds: 5));
        }
        token.cancel();
        await expected;
        expect(repository.items, isEmpty);
        expect(
          await root.list(recursive: true).where((e) => e is File).toList(),
          isEmpty,
        );
        await acquire(server, 'recovered.txt');
        expect(repository.items, hasLength(1));
      },
    );
  }
}

class _RealHttpOverrides extends HttpOverrides {}
