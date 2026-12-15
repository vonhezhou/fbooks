import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:fbooks/application/library/publication_import_coordinator.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/reader/comic_reader_session.dart';
import 'package:fbooks/application/remote_files/remote_file_source.dart';
import 'package:fbooks/domain/reading/comic_archive_file_name_encoding_repository.dart';
import 'package:fbooks/data/remote_files/remote_comic_reader.dart';
import 'package:fbooks/data/smb/native_smb_client.dart';
import 'package:fbooks/data/webdav/webdav_client.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/io_client.dart';

import '../test/support/mansou_fakes.dart';
import '../test/support/opds_fakes.dart';

// macOS 下用 tool/flutter test tool/probe_remote_cbz_test.dart 启动。
// FBOOKS_PERF_CONFIG 指向私有临时 JSON：smb、user、password、folder、
// root（HTTPS 目录）、ca（PEM）、secret（reader 密码）、digest（整本 SHA-256）。
// 两端目录中需有同一份 sample.cbz，至少 73 张可解码图片。输出不含端点、路径或账号。
class _AutoEncoding extends Fake
    implements ComicArchiveFileNameEncodingRepository {
  @override
  Future<String?> load(String publicationId) async => null;
}

class _Meter implements PersistentRangeClient {
  _Meter(this.client);
  final RemoteRangeClient client;
  int calls = 0, bytes = 0, pools = 0;
  @override
  Future<RemoteRangeConnection> connectRanges(
    Uri endpoint,
    RemoteFileLogin login,
    RemoteFileEntry entry,
  ) async {
    final base = client;
    if (base is! PersistentRangeClient) {
      return (
        read: (o, n, t) => readRange(endpoint, login, entry, o, n, t),
        close: () async {},
      );
    }
    final connection = await base.connectRanges(endpoint, login, entry);
    pools++;
    return (
      read: (o, n, t) async {
        calls++;
        final data = await connection.read(o, n, t);
        bytes += data.length;
        return data;
      },
      close: connection.close,
    );
  }

  @override
  Future<Uint8List> readRange(
    Uri endpoint,
    RemoteFileLogin login,
    RemoteFileEntry entry,
    int offset,
    int length,
    MansouImportCancellation cancellation,
  ) async {
    calls++;
    if (client is NativeSmbClient) pools++;
    final value = await client.readRange(
      endpoint,
      login,
      entry,
      offset,
      length,
      cancellation,
    );
    bytes += value.length;
    return value;
  }

  @override
  Future<List<RemoteFileEntry>> list(
    Uri endpoint,
    RemoteFileLogin login,
    List<String> directory,
    MansouImportCancellation token,
  ) => client.list(endpoint, login, directory, token);
  @override
  Future<void> download(
    Uri endpoint,
    RemoteFileLogin login,
    RemoteFileEntry entry,
    String destination,
    MansouImportCancellation token,
    void Function(int) progress,
  ) => client.download(endpoint, login, entry, destination, token, progress);
}

Future<int> _cpuMs() async {
  final time = await Process.run('ps', ['-p', '$pid', '-o', 'time=']);
  final parts = (time.stdout as String).trim().split(':');
  return (parts.fold<double>(0, (s, n) => s * 60 + double.parse(n)) * 1000)
      .round();
}

Future<void> _decode(Uint8List bytes) async {
  final codec = await ui.instantiateImageCodec(bytes);
  try {
    final frame = await codec.getNextFrame();
    frame.image.dispose();
  } finally {
    codec.dispose();
  }
}

void main() {
  final cfg = jsonDecode(
    File(Platform.environment['FBOOKS_PERF_CONFIG']!).readAsStringSync(),
  ) as Map<String, dynamic>;
  for (final kind in [LibrarySourceKind.smb, LibrarySourceKind.webdav]) {
    test(kind.name, () async {
      final smb = kind == LibrarySourceKind.smb;
      final endpoint = Uri.parse(cfg[smb ? 'smb' : 'root'] as String);
      final login = smb
          ? RemoteFileLogin(cfg['user'], cfg['password'])
          : RemoteFileLogin('reader', cfg['secret']);
      final directory = <String>[if (smb) cfg['folder']];
      final temp = await Directory.systemTemp.createTemp('cbz-perf');
      addTearDown(() => temp.delete(recursive: true));
      for (var round = 0; round < 3; round++) {
        final token = MansouImportCancellation();
        final http = IOClient(
          HttpClient(
            context: SecurityContext()
              ..setTrustedCertificatesBytes(utf8.encode(cfg['ca'])),
          )..findProxy = (_) => 'DIRECT',
        );
        final meter = _Meter(smb ? NativeSmbClient() : WebdavClient(http));
        final sources = RemoteFileSources(
          FakeLibrarySourceRepository(),
          MemoryMansouTokens(),
          meter,
          kind: kind,
        );
        final source = await sources.save(endpoint, login, 'fixture');
        final books = MemoryMansouPublications();
        final reader = RemoteComicReader(
          sources,
          books,
          PublicationImportCoordinator(),
          _AutoEncoding(),
          RemotePageCache(() async => Directory('${temp.path}/$round')),
        );
        final entry = (await sources.browse(
          source,
          directory,
          token,
        )).singleWhere((e) => e.name == 'sample.cbz');
        expect(entry.canStream(kind), isTrue);
        final cpu = await _cpuMs();
        final watch = Stopwatch()..start();
        final book = await reader.prepare(source, entry, token);
        final session =
            await reader.open(book, token) as PrefetchingComicSession;
        try {
          await _decode(await session.readPage(0));
          final first = watch.elapsedMicroseconds;
          final firstBytes = meter.bytes;
          final durations = <String, List<int>>{};
          final counts = <String, int>{};
          var peak = ProcessInfo.currentRss;
          final order = List.generate(24, (i) => 25 + i)..shuffle(Random(42));
          for (final phase in ['next', 'jump', 'cached', 'prefetched']) {
            final start = meter.calls;
            final times = durations[phase] = [];
            for (var j = 0; j < 24; j++) {
              final index = switch (phase) {
                'next' => j + 1,
                'prefetched' => 49 + j,
                _ => order[j],
              };
              if (phase == 'prefetched') await session.prefetch(index);
              final before = watch.elapsedMicroseconds;
              await _decode(await session.readPage(index));
              times.add(watch.elapsedMicroseconds - before);
              peak = max(peak, ProcessInfo.currentRss);
            }
            counts[phase] = meter.calls - start;
          }
          final ms = watch.elapsedMilliseconds;
          final cpuMs = await _cpuMs() - cpu;
          final dest = File('${temp.path}/sample.cbz');
          final download = Stopwatch()..start();
          await meter.download(
            endpoint,
            login,
            entry,
            dest.path,
            token,
            (_) {},
          );
          download.stop();
          expect(
            (await sha256.bind(dest.openRead()).first).toString(),
            cfg['digest'],
          );
          expect(counts['cached'], 0);
          final result = {
            'kind': kind.name,
            'round': round,
            'firstUs': first,
            'firstBytes': firstBytes,
            'timesUs': durations,
            'counts': counts,
            'calls': meter.calls,
            'rangePools': meter.pools,
            'bytes': meter.bytes,
            'cpuMs': cpuMs,
            'wallMs': ms,
            'peakRss': peak,
            'downloadUs': download.elapsedMicroseconds,
            'size': entry.size,
          };
          stdout.writeln('BENCH ${jsonEncode(result)}');
        } finally {
          await session.close();
          http.close();
          await books.close();
        }
      }
    }, timeout: const Timeout(Duration(minutes: 3)));
  }
}
