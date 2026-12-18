import 'package:fbooks/application/transfers/transfer_tasks.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:fbooks/application/library/local_publication_importer.dart';
import 'package:fbooks/application/library/system_file_open.dart';
import 'package:fbooks/application/library/wifi_transfer.dart';
import 'package:fbooks/data/import/wifi_upload_page.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

const wifiMaximumFileBytes = 2 * 1024 * 1024 * 1024;

bool isWifiBookFileName(String name) {
  if (name.isEmpty ||
      name.trim() != name ||
      name.endsWith('.') ||
      RegExp(r'[\x00-\x1f/\\:*?"<>|]').hasMatch(name)) {
    return false;
  }
  final format = PublicationFormatDetector.fromFileName(name);
  return format != null &&
      format != PublicationFormat.markdown &&
      format != PublicationFormat.html;
}

class LocalWifiTransfer implements WifiTransfer {
  LocalWifiTransfer({
    Future<Directory> Function()? directory,
    this.maximumFileBytes = wifiMaximumFileBytes,
    TransferTasks? tasks,
    this.availableBytes,
    this.storageReserveBytes = 512 * 1024 * 1024,
    Timer Function(Duration, void Function())? createTimer,
    DateTime Function()? now,
    Future<HttpServer> Function(InternetAddress, int)? bind,
  }) : tasks = tasks ?? TransferTasks(),
       _ownsTasks = tasks == null,
       _directory =
           directory ??
           (() async => Directory(
             '${(await getApplicationSupportDirectory()).path}/wifi-inbox',
           )),
       _createTimer = createTimer ?? Timer.new,
       _now = now ?? DateTime.now,
       _bind = bind ?? ((address, port) => HttpServer.bind(address, port));
  final Future<Directory> Function() _directory;
  final int maximumFileBytes;
  final TransferTasks tasks;
  final Future<int?> Function(String path)? availableBytes;
  final int storageReserveBytes;
  final bool _ownsTasks;
  final _entryTasks = <String, String>{};
  final _sessionTasks = <String>{};
  final _registrations = <String, (String, List<String>)>{};
  static const _idleTimeout = Duration(minutes: 10);
  final Timer Function(Duration, void Function()) _createTimer;
  Timer? _idleTimer;
  final DateTime Function() _now;
  final Future<HttpServer> Function(InternetAddress, int) _bind;
  final _updates = StreamController<WifiTransferState>.broadcast(sync: true);
  final _changes = StreamController<void>.broadcast(sync: true);
  final _entries = <String, SystemFileOpenRequest>{};
  final _inFlight = <String>{};
  final _deferred = <String>{};
  Directory? _root;
  Future<void>? _initialization;
  Future<void> _operations = Future.value();
  HttpServer? _server;
  Uri? _url;
  String? _code;
  String? _fileName;
  int _received = 0;
  int? _total;
  Object? _error;
  Future<void>? _upload;
  StreamIterator<List<int>>? _body;
  int _generation = 0;
  int _authFailures = 0;
  DateTime? _authWindow;
  bool _closed = false;

  @override
  WifiTransferState get state => WifiTransferState(
    url: _url,
    code: _code,
    fileName: _fileName,
    receivedBytes: _received,
    totalBytes: _total,
    pendingCount: _entries.length,
    error: _error,
  );
  @override
  Stream<WifiTransferState> get states => _updates.stream;
  @override
  Stream<void> get changes => _changes.stream;
  void _publish() {
    if (!_closed) _updates.add(state);
  }

  Future<void> _initialize() async {
    try {
      await (_initialization ??= _loadInbox());
    } catch (_) {
      _initialization = null;
      rethrow;
    }
  }

  Future<void> _loadInbox() async {
    final root = _root = await _directory();
    await root.create(recursive: true);
    await for (final entity in root.list(followLinks: false)) {
      if (entity is! Directory) continue;
      final name = entity.uri.pathSegments.where((p) => p.isNotEmpty).last;
      if (name.startsWith('.partial-') || name.startsWith('.finished-')) {
        await entity.delete(recursive: true);
      } else if (name.startsWith('batch-')) {
        try {
          final manifest = jsonDecode(
            await File('${entity.path}/manifest.json').readAsString(),
          ) as Map<String, dynamic>;
          final fileName = manifest['fileName'] as String;
          if (manifest['version'] != 1 || !isWifiBookFileName(fileName)) {
            throw const FormatException('Invalid Wi-Fi batch');
          }
          final file = File('${entity.path}/$fileName');
          if (await FileSystemEntity.type(file.path, followLinks: false) !=
              FileSystemEntityType.file) {
            throw const FormatException('Missing Wi-Fi batch file');
          }
          final taskId = _registerTask(
            fileName,
            await file.length(),
            id: manifest['taskId'] as String?,
          );
          _entryTasks[name] = taskId;
          tasks.update(taskId, TransferStage.waitingImport);
          _entries[name] = SystemFileOpenRequest(
            id: name,
            transferId: taskId,
            locations: [file.uri],
            persistent: true,
            openAfterImport: false,
          );
          if (await File('${entity.path}/deferred').exists()) {
            _deferred.add(name);
            tasks.update(taskId, TransferStage.failed, error: 'import');
          }
        } catch (error) {
          _error = error;
        }
      }
    }
    _publish();
  }

  @override
  Future<List<WifiTransferAddress>> addresses() async => [
    for (final network in await NetworkInterface.list(
      type: InternetAddressType.IPv4,
    ))
      for (final address in network.addresses)
        if (!address.isLoopback && !address.isLinkLocal)
          WifiTransferAddress(address: address.address, name: network.name),
  ];

  Future<void> _operation(Future<void> Function() operation) {
    _operations = _operations
        .catchError((Object _) {})
        .then((_) => operation());
    return _operations;
  }

  @override
  Future<void> start(WifiTransferAddress address) => _operation(() async {
    await _initialize();
    await _stop();
    if (_closed) return;
    try {
      final ip = InternetAddress(address.address);
      if (ip.type != InternetAddressType.IPv4 || ip.address == '0.0.0.0') {
        throw ArgumentError('Select a local IPv4 address');
      }
      final server = await _bind(ip, 0);
      _server = server;
      _url = Uri(scheme: 'http', host: ip.address, port: server.port);
      _code = (10000000 + Random.secure().nextInt(90000000)).toString();
      _authWindow = null;
      _authFailures = 0;
      _error = null;
      server.idleTimeout = const Duration(seconds: 30);
      server.listen(
        (request) {
          unawaited(
            _handle(request).catchError((Object error) {
              if (_server == server) {
                _error = error;
                _publish();
              }
            }),
          );
        },
        onError: (Object error) => _listenerEnded(server, error),
        onDone: () => _listenerEnded(server),
      );
      _armIdleTimer();
      _publish();
    } catch (error) {
      await _stop();
      _error = error;
      _publish();
      rethrow;
    }
  });

  void _armIdleTimer() {
    _idleTimer?.cancel();
    final server = _server;
    if (server == null || _upload != null || _hasImportWork) return;
    late final Timer timer;
    timer = _createTimer(_idleTimeout, () {
      unawaited(
        _operation(() async {
          // 排队期间可能已开始上传或重开服务，旧计时器不能影响当前会话。
          if (!identical(_idleTimer, timer) ||
              !identical(_server, server) ||
              _upload != null ||
              _hasImportWork) {
            return;
          }
          await _stop();
        }),
      );
    });
    _idleTimer = timer;
  }

  void _listenerEnded(HttpServer server, [Object? error]) {
    unawaited(
      _operation(() async {
        // 无线接口消失会结束监听；旧会话的晚到事件不能停止新会话。
        if (!identical(_server, server)) return;
        await _stop();
        _error = error ?? const HttpException('Wi-Fi receiver stopped');
        _publish();
      }),
    );
  }

  Future<void> _reply(
    HttpRequest request,
    int status,
    String body, {
    bool html = false,
    bool discardBody = true,
    Future<void>? pendingUpload,
  }) async {
    // 先订阅再响应，避免 Dart HTTP 自动等完整请求体排空后才发送拒绝信息。
    final discarded = discardBody
        ? request.listen(null, onError: (Object _) {})
        : null;
    try {
      request.response.statusCode = status;
      request.response.persistentConnection = false;
      request.response.headers.contentType = html
          ? ContentType.html
          : ContentType.json;
      request.response.headers.set('Cache-Control', 'no-store');
      request.response.headers.set('X-Content-Type-Options', 'nosniff');
      request.response.headers.set(
        'Content-Security-Policy',
        "default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; connect-src 'self'; base-uri 'none'; frame-ancestors 'none'",
      );
      request.response.write(body);
      if (pendingUpload != null) {
        // Windows 在仍有上传数据时关连接可能发出 RST，客户端会丢失空间错误。
        // 先发响应，再给在途数据短暂的排空机会，不阻塞下一本上传。
        await request.response.flush();
        await pendingUpload.timeout(
          const Duration(seconds: 1),
          onTimeout: () {},
        );
      }
      await request.response.close();
    } finally {
      await discarded?.cancel();
    }
  }

  bool get _hasImportWork => _entries.keys.any((id) => !_deferred.contains(id));

  String _registerTask(String name, int? size, {String? id, String? batchId}) {
    final taskId = id ?? const Uuid().v4();
    return tasks.add(
      id: taskId,
      title: name,
      kind: TransferKind.wifi,
      totalBytes: size,
      batchId: batchId,
      retry: () => _retryTask(taskId),
      skip: () => _skipTask(taskId),
    );
  }

  String? _entryFor(String taskId) => _entryTasks.entries
      .where((e) => e.value == taskId)
      .map((e) => e.key)
      .firstOrNull;

  Future<void> _retryTask(String taskId) async {
    final entry = _entryFor(taskId);
    if (entry == null) {
      tasks.update(taskId, TransferStage.waiting, receivedBytes: 0);
      return;
    }
    if (_inFlight.contains(entry)) return;
    final marker = File('${_root!.path}/$entry/deferred');
    if (await marker.exists()) await marker.delete();
    _deferred.remove(entry);
    tasks.update(taskId, TransferStage.waitingImport);
    _idleTimer?.cancel();
    _idleTimer = null;
    _changes.add(null);
  }

  Future<void> _skipTask(String taskId) async {
    final entry = _entryFor(taskId);
    if (entry != null && _inFlight.contains(entry)) return;
    if (entry != null) {
      // 复用完成日志清理；跳过前明确标记，不能把它显示为已导入。
      tasks.update(taskId, TransferStage.skipped);
      await finish(entry);
    } else {
      tasks.update(taskId, TransferStage.skipped);
    }
  }

  Future<bool> _handleBatchRoute(HttpRequest request) async {
    final route = request.uri.path;
    if (route == '/upload') return false;
    if (route == '/tasks' && request.method == 'GET') {
      await _reply(
        request,
        200,
        jsonEncode({
          'tasks': [
            for (final id in _sessionTasks)
              if (tasks[id] case final task?)
                {
                  'id': id,
                  'name': task.title,
                  'size': task.totalBytes,
                  'received': task.receivedBytes,
                  'stage': task.stage.name,
                  'error': task.error,
                },
          ],
        }),
      );
      return true;
    }
    if (request.method != 'POST') {
      await _reply(request, 405, '{"error":"method"}');
      return true;
    }
    if (route == '/batch') {
      try {
        // 限制元数据请求字节数，防止未上传的清单耗尽内存；不设置书籍数量配额。
        final bytes = <int>[];
        await for (final chunk in request.timeout(
          const Duration(seconds: 30),
        )) {
          if (bytes.length + chunk.length > 256 * 1024) {
            throw const FormatException('manifest');
          }
          bytes.addAll(chunk);
        }
        final manifest = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
        final rows = manifest['files'] as List;
        final clientId = manifest['clientId'];
        if (clientId != null &&
            (clientId is! String ||
                !RegExp(r'^[a-zA-Z0-9-]{1,64}$').hasMatch(clientId))) {
          throw const FormatException('client');
        }
        if (rows.isEmpty) throw const FormatException('files');
        final files = <(String, int)>[];
        for (final row in rows) {
          final name = (row as Map)['name'];
          final size = row['size'];
          if (name is! String ||
              !isWifiBookFileName(name) ||
              size is! int ||
              size < 0 ||
              size > maximumFileBytes) {
            throw const FormatException('file');
          }
          files.add((name, size));
        }
        final registration = _registrations[clientId];
        if (registration != null) {
          final ids = registration.$2;
          if (ids.length != files.length ||
              [
                for (var i = 0; i < files.length; i++)
                  tasks[ids[i]]?.title != files[i].$1 ||
                      tasks[ids[i]]?.totalBytes != files[i].$2,
              ].any((changed) => changed)) {
            throw const FormatException('changed manifest');
          }
          await _reply(
            request,
            201,
            jsonEncode({'batchId': registration.$1, 'ids': ids}),
            discardBody: false,
          );
          return true;
        }
        // 同时只接受一个尚未完成的浏览器批次。
        if (_sessionTasks.any(
          (id) =>
              tasks[id]?.stage.active == true ||
              tasks[id]?.stage == TransferStage.failed,
        )) {
          await _reply(request, 409, '{"error":"busy"}', discardBody: false);
          return true;
        }
        final batchId = const Uuid().v4();
        final ids = <String>[];
        for (final (name, size) in files) {
          final id = _registerTask(name, size, batchId: batchId);
          _sessionTasks.add(id);
          ids.add(id);
        }
        if (clientId is String) _registrations[clientId] = (batchId, ids);
        await _reply(
          request,
          201,
          jsonEncode({'batchId': batchId, 'ids': ids}),
          discardBody: false,
        );
      } catch (_) {
        await _reply(request, 400, '{"error":"manifest"}', discardBody: false);
      }
      return true;
    }
    if (route == '/cancel') {
      for (final id in _sessionTasks) {
        if (tasks[id]?.stage == TransferStage.waiting ||
            tasks[id]?.stage == TransferStage.transferring) {
          tasks.update(id, TransferStage.cancelled);
        }
      }
      await _body?.cancel();
      await _reply(request, 200, '{}');
      return true;
    }
    final id = request.uri.queryParameters['id'];
    if (!_sessionTasks.contains(id) || tasks[id!] == null) {
      await _reply(request, 404, '{"error":"task"}');
      return true;
    }
    if (route == '/retry' && tasks.canRetry(id)) {
      await tasks.retry(id);
    } else if (route == '/skip' &&
        (tasks.canSkip(id) || tasks[id]?.stage == TransferStage.waiting)) {
      await _skipTask(id);
    } else {
      await _reply(request, 409, '{"error":"state"}');
      return true;
    }
    await _reply(request, 200, '{}');
    return true;
  }

  Future<void> _handle(HttpRequest request) async {
    final url = _url;
    if (url == null ||
        request.headers.value('host') != url.authority ||
        (request.headers.value('origin') != null &&
            request.headers.value('origin') != url.origin)) {
      await _reply(request, HttpStatus.forbidden, '{"error":"origin"}');
      return;
    }
    if (request.method == 'GET' && request.uri.path == '/') {
      await _reply(request, HttpStatus.ok, wifiUploadPage, html: true);
      return;
    }
    if (![
          '/upload',
          '/batch',
          '/tasks',
          '/retry',
          '/skip',
          '/cancel',
        ].contains(request.uri.path) ||
        !['POST', 'GET'].contains(request.method)) {
      await _reply(request, HttpStatus.notFound, '{"error":"route"}');
      return;
    }
    final now = _now();
    if (_authWindow == null ||
        now.difference(_authWindow!) >= const Duration(minutes: 1)) {
      _authWindow = now;
      _authFailures = 0;
    }
    if (_authFailures >= 10) {
      await _reply(request, HttpStatus.tooManyRequests, '{"error":"rate"}');
      return;
    }
    if (request.headers.value('X-Fbooks-Code') != _code) {
      _authFailures++;
      await _reply(request, HttpStatus.unauthorized, '{"error":"code"}');
      return;
    }
    if (await _handleBatchRoute(request)) return;
    if (request.method != 'POST') {
      await _reply(request, HttpStatus.methodNotAllowed, '{"error":"method"}');
      return;
    }
    final fileName = request.uri.queryParameters['name'] ?? '';
    if (!isWifiBookFileName(fileName)) {
      await _reply(
        request,
        HttpStatus.unsupportedMediaType,
        '{"error":"format"}',
      );
      return;
    }
    if (request.contentLength > maximumFileBytes) {
      await _reply(
        request,
        HttpStatus.requestEntityTooLarge,
        '{"error":"size"}',
      );
      return;
    }
    if (_upload != null) {
      await _reply(request, HttpStatus.conflict, '{"error":"busy"}');
      return;
    }
    final requestedTask = request.uri.queryParameters['task'];
    final task = requestedTask == null ? null : tasks[requestedTask];
    if (requestedTask != null &&
        (!_sessionTasks.contains(requestedTask) ||
            task?.title != fileName ||
            task?.stage != TransferStage.waiting ||
            (request.contentLength >= 0 &&
                task?.totalBytes != request.contentLength))) {
      await _reply(request, HttpStatus.conflict, '{"error":"task"}');
      return;
    }
    final preceding = _sessionTasks
        .takeWhile((id) => id != requestedTask)
        .map((id) => tasks[id])
        .where((prior) => prior?.batchId == task?.batchId);
    if (requestedTask != null &&
        preceding.any(
          (prior) =>
              prior != null &&
              !prior.stage.successful &&
              prior.stage != TransferStage.skipped,
        )) {
      await _reply(request, 409, '{"error":"order"}');
      return;
    }
    if (requestedTask != null && _hasImportWork) {
      await _reply(request, HttpStatus.conflict, '{"error":"busy"}');
      return;
    }
    final taskId =
        requestedTask ??
        _registerTask(
          fileName,
          request.contentLength < 0 ? null : request.contentLength,
        );
    _idleTimer?.cancel();
    _idleTimer = null;
    final generation = _generation;
    final upload = _receive(request, fileName, generation, taskId);
    _upload = upload;
    try {
      await upload;
    } finally {
      if (identical(_upload, upload)) _upload = null;
      if (generation == _generation) _armIdleTimer();
    }
  }

  Future<void> _checkStorage({required int stored, required int? total}) async {
    final reader = availableBytes;
    if (reader == null) return; // 独立服务测试可不接平台边界，正式 Provider 必须装配。
    int? available;
    try {
      available = await reader(_root!.path);
    } catch (_) {
      throw const _StorageUnavailable();
    }
    if (available == null || available < 0) {
      throw const _StorageUnavailable();
    }
    var largest = total ?? stored;
    for (final id in _entryTasks.values) {
      largest = max(largest, tasks[id]?.totalBytes ?? 0);
    }
    // 已落盘字节包含在系统可用空间中，不重复扣减；另为最大一份导入副本预留空间。
    final remaining = max(0, (total ?? stored) - stored);
    if (available < remaining + largest + storageReserveBytes) {
      throw const _StorageLow();
    }
  }

  Future<void> _receive(
    HttpRequest request,
    String fileName,
    int token,
    String taskId,
  ) async {
    final expected = request.contentLength >= 0
        ? request.contentLength
        : tasks[taskId]?.totalBytes;
    try {
      await _checkStorage(stored: 0, total: expected);
    } catch (error) {
      _error = error;
      final low = error is _StorageLow;
      tasks.update(
        taskId,
        TransferStage.failed,
        error: low ? 'space' : 'storage',
      );
      _publish();
      // 正文尚未开始订阅，复用提前拒绝路径；不能先取消流再触发 HTTP 自动排空。
      await _reply(
        request,
        low ? HttpStatus.insufficientStorage : HttpStatus.serviceUnavailable,
        jsonEncode({'error': low ? 'space' : 'storage'}),
      );
      return;
    }
    final id = const Uuid().v4();
    final partial = Directory('${_root!.path}/.partial-$id');
    var committed = false;
    var status = HttpStatus.accepted;
    var response = '{"queued":true}';
    RandomAccessFile? file;
    final body = StreamIterator(request.timeout(const Duration(seconds: 30)));
    _body = body;
    _fileName = fileName;
    tasks.update(taskId, TransferStage.transferring, receivedBytes: 0);
    _received = 0;
    _total = request.contentLength >= 0
        ? request.contentLength
        : tasks[taskId]?.totalBytes;
    _error = null;
    _publish();
    try {
      await partial.create();
      file = await File('${partial.path}/$fileName')
          .open(mode: FileMode.writeOnly);
      var reported = 0;
      var checked = 0;
      while (await body.moveNext()) {
        if (token != _generation) throw const HttpException('Upload cancelled');
        _received += body.current.length;
        if (_received > maximumFileBytes) throw const _UploadTooLarge();
        if (_received - checked >= 8 * 1024 * 1024) {
          await file.flush();
          await _checkStorage(
            stored: _received - body.current.length,
            total: _total ?? _received,
          );
          checked = _received;
        }
        await file.writeFrom(body.current);
        if (_received - reported >= 64 * 1024) {
          reported = _received;
          tasks.update(
            taskId,
            TransferStage.transferring,
            receivedBytes: _received,
            totalBytes: _total,
          );
          _publish();
        }
      }
      if (token != _generation || (_total != null && _received != _total)) {
        throw const HttpException('Upload incomplete');
      }
      await file.flush();
      await _checkStorage(stored: _received, total: _received);
      await file.close();
      file = null;
      await File('${partial.path}/manifest.json').writeAsString(
        jsonEncode({'version': 1, 'fileName': fileName, 'taskId': taskId}),
        flush: true,
      );
      final batch = await partial.rename('${_root!.path}/batch-$id');
      committed = true;
      _entryTasks['batch-$id'] = taskId;
      tasks.update(
        taskId,
        TransferStage.waitingImport,
        receivedBytes: _received,
      );
      _entries['batch-$id'] = SystemFileOpenRequest(
        id: 'batch-$id',
        transferId: taskId,
        locations: [File('${batch.path}/$fileName').uri],
        persistent: true,
        openAfterImport: false,
      );
      _changes.add(null);
    } catch (error) {
      if (token == _generation) _error = error;
      if (tasks[taskId]?.stage != TransferStage.cancelled) {
        tasks.update(
          taskId,
          token == _generation ? TransferStage.failed : TransferStage.cancelled,
          error: error is _UploadTooLarge
              ? 'size'
              : error is _StorageLow
              ? 'space'
              : error is _StorageUnavailable
              ? 'storage'
              : 'upload',
        );
      }
      status = error is _UploadTooLarge
          ? HttpStatus.requestEntityTooLarge
          : error is _StorageLow
          ? HttpStatus.insufficientStorage
          : error is _StorageUnavailable
          ? HttpStatus.serviceUnavailable
          : HttpStatus.internalServerError;
      response = jsonEncode({
        'error': error is _UploadTooLarge
            ? 'size'
            : error is _StorageLow
            ? 'space'
            : error is _StorageUnavailable
            ? 'storage'
            : 'upload',
      });
    } finally {
      try {
        if (file != null) await file.close();
      } catch (error) {
        _error ??= error;
      }
      try {
        if (!committed && await partial.exists()) {
          await partial.delete(recursive: true);
        }
      } catch (error) {
        // 中间目录由启动恢复继续清理，当前请求仍及时返回失败。
        _error ??= error;
      }
      _fileName = null;
      _total = null;
      _publish();
    }
    // 先完成落盘与清理再回复，浏览器收到响应后可立即上传下一本。
    _upload = null;
    // 拒绝剩余正文时保持订阅，响应发出后再取消，避免丢失错误响应。
    final discarded = () async {
      try {
        while (await body.moveNext()) {}
      } catch (_) {}
    }();
    try {
      await _reply(
        request,
        status,
        response,
        discardBody: false,
        pendingUpload:
            status == HttpStatus.insufficientStorage ||
                status == HttpStatus.serviceUnavailable
            ? discarded
            : null,
      );
    } catch (_) {
      /* 断开连接后已提交的待导入批次继续保留。 */
    } finally {
      await body.cancel();
      await discarded;
      if (identical(_body, body)) _body = null;
    }
  }

  @override
  Future<List<SystemFileOpenRequest>> takePending() async {
    await _initialize();
    final ready = _entries.values
        .where((e) => !_inFlight.contains(e.id) && !_deferred.contains(e.id))
        .toList();
    _inFlight.addAll(ready.map((e) => e.id));
    return ready;
  }

  @override
  Future<void> finish(String id, {bool succeeded = true}) async {
    await _initialize();
    if (!_entries.containsKey(id)) return;
    final batch = Directory('${_root!.path}/$id');
    try {
      if (succeeded) {
        // 重命名提交已完成状态，清理中断后下次启动继续删除。
        final finished = await batch.rename('${_root!.path}/.finished-$id');
        _entries.remove(id);
        final taskId = _entryTasks.remove(id);
        if (taskId != null &&
            tasks[taskId]?.stage.successful != true &&
            tasks[taskId]?.stage != TransferStage.skipped) {
          tasks.update(taskId, TransferStage.completed);
        }
        _deferred.remove(id);
        await finished.delete(recursive: true);
      } else {
        await File('${batch.path}/deferred').writeAsString('1', flush: true);
        _deferred.add(id);
        final taskId = _entryTasks[id];
        if (taskId != null) {
          tasks.update(taskId, TransferStage.failed, error: 'import');
        }
      }
    } catch (error) {
      _error = error;
      rethrow;
    } finally {
      _inFlight.remove(id);
      _armIdleTimer();
      _publish();
    }
  }

  @override
  Future<void> retryPending() async {
    await _initialize();
    for (final id in _deferred.toList()) {
      final marker = File('${_root!.path}/$id/deferred');
      if (await marker.exists()) await marker.delete();
      _deferred.remove(id);
      final taskId = _entryTasks[id];
      if (taskId != null) tasks.update(taskId, TransferStage.waitingImport);
    }
    _idleTimer?.cancel();
    _idleTimer = null;
    _changes.add(null);
    _publish();
  }

  Future<void> _stop() async {
    _idleTimer?.cancel();
    _idleTimer = null;
    for (final id in _sessionTasks) {
      if (tasks[id]?.stage == TransferStage.waiting ||
          tasks[id]?.stage == TransferStage.transferring) {
        tasks.update(id, TransferStage.cancelled);
      }
    }
    _sessionTasks.clear();
    _registrations.clear();
    ++_generation;
    final server = _server;
    _server = null;
    _url = null;
    _code = null;
    await _body?.cancel();
    await server?.close(force: true);
    await _upload;
    _publish();
  }

  @override
  Future<void> stop() => _operation(_stop);
  @override
  Future<void> close() async {
    await stop();
    _closed = true;
    await _updates.close();
    await _changes.close();
    if (_ownsTasks) await tasks.close();
  }
}

class _UploadTooLarge implements Exception {
  const _UploadTooLarge();
}

class _StorageLow implements Exception {
  const _StorageLow();
}

class _StorageUnavailable implements Exception {
  const _StorageUnavailable();
}
