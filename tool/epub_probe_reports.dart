import 'dart:io';

/// 独立验收包的只读回环通道；调用方先验证原生包身份，再传入隔离目录。
Future<HttpServer> serveEpubProbeReports(
  Directory root, {
  int port = 18766,
}) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
  server.listen((request) async {
    const names = {'report-first.json', 'report-reopen.json', 'failure.txt'};
    final name = request.uri.path.substring(1);
    try {
      if (request.method != 'GET' || !names.contains(name)) {
        request.response.statusCode = HttpStatus.notFound;
      } else {
        final file = File('${root.path}/$name');
        if (await FileSystemEntity.type(file.path, followLinks: false) ==
            FileSystemEntityType.file) {
          request.response.add(await file.readAsBytes());
        } else {
          request.response.statusCode = HttpStatus.notFound;
        }
      }
    } on FileSystemException {
      request.response.statusCode = HttpStatus.notFound;
    } finally {
      await request.response.close();
    }
  });
  return server;
}
