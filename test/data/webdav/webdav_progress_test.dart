import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/remote_files/remote_file_source.dart';
import 'package:fbooks/application/webdav/epub_progress_sync.dart';
import 'package:fbooks/data/webdav/webdav_progress.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  final target = ProgressTarget(
    'https://example.invalid/sync',
    RemoteFileLogin('reader', 'example'),
  );
  final point = (digest: 'a' * 64, chapter: 0, revision: 'rev', start: 2);

  testWidgets(
    'a transient weak ETag requires fresh content and a strong validator',
    (tester) async {
      final methods = <String>[];
      final dav = WebdavProgress(
        MockClient((request) async {
          methods.add(request.method);
          final fresh = methods.length == 2;
          return http.Response(
            encodeProgressPoint(
              fresh
                  ? (
                      digest: point.digest,
                      chapter: 0,
                      revision: 'rev',
                      start: 5,
                    )
                  : point,
            ),
            200,
            headers: {'etag': fresh ? '"v2"' : 'W/"v1"'},
          );
        }),
      );
      final pending = dav.read(
        target,
        point.digest,
        MansouImportCancellation(),
      );
      await tester.pump();
      expect(methods, ['GET']);
      await tester.pump(const Duration(milliseconds: 1100));
      final result = await pending;
      expect(result!.etag, '"v2"');
      expect(result.point.start, 5);
      expect(methods, ['GET', 'GET']);
    },
  );

  testWidgets('cancellation during weak tag delay prevents the second GET', (
    tester,
  ) async {
    final token = MansouImportCancellation();
    var reads = 0;
    final dav = WebdavProgress(
      MockClient((request) async {
        reads++;
        return http.Response(
          encodeProgressPoint(point),
          200,
          headers: {'etag': 'W/"v1"'},
        );
      }),
    );
    final pending = expectLater(
      dav.read(target, point.digest, token),
      throwsA(isA<MansouImportCancelled>()),
    );
    await tester.pump();
    token.isCancelled = true;
    await tester.pump(const Duration(seconds: 2));
    await pending;
    expect(reads, 1);
  });
}
