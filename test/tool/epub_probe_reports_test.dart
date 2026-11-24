import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/epub_probe_reports.dart';

void main() {
  late Directory root;
  late HttpServer server;
  late HttpClient client;
  late Uri base;
  setUp(() async {
    root = await Directory.systemTemp.createTemp('fbooks-report-contract-');
    server = await serveEpubProbeReports(root, port: 0);
    client = HttpClient();
    base = Uri.parse('http://127.0.0.1:${server.port}/');
  });
  tearDown(() async {
    client.close(force: true);
    await server.close(force: true);
    await root.delete(recursive: true);
  });

  test('serves only existing report files on loopback', () async {
    expect(server.address, InternetAddress.loopbackIPv4);
    await File('${root.path}/report-first.json')
        .writeAsString('{"passed":true}');
    final response = await (await client.getUrl(
      base.resolve('report-first.json'),
    )).close();
    expect(response.statusCode, HttpStatus.ok);
    expect(
      String.fromCharCodes(
        await response.fold<List<int>>(
          [],
          (bytes, chunk) => bytes..addAll(chunk),
        ),
      ),
      '{"passed":true}',
    );
    final missing = await (await client.getUrl(
      base.resolve('report-reopen.json'),
    )).close();
    expect(missing.statusCode, HttpStatus.notFound);
    await missing.drain<void>();
  });

  test('rejects other paths, writes and symbolic links without exposing private files', () async {
    final secret = await File('${root.path}/library.sqlite')
        .writeAsString('private test data');
    await Link('${root.path}/failure.txt').create(secret.path);
    for (final (path, method) in [
      ('library.sqlite', 'GET'),
      ('failure.txt', 'GET'),
      ('report-first.json', 'POST'),
      ('../library.sqlite', 'GET'),
    ]) {
      final response = await (await client.openUrl(
        method,
        base.resolve(path),
      )).close();
      expect(response.statusCode, HttpStatus.notFound, reason: '$method $path');
      expect(
        await response.fold<int>(0, (count, chunk) => count + chunk.length),
        0,
      );
    }
    expect(await secret.readAsString(), 'private test data');
    expect(await File('${root.path}/report-first.json').exists(), isFalse);
  });
}
