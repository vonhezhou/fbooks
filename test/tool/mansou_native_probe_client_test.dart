import 'dart:io';

import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/mansou/mansou_source_administration.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';

import '../../tool/mansou_native_probe_client.dart';

void main() {
  for (final kind in MansouManagedSourceKind.values) {
    test(
      'native probe rejects foreign $kind identity before any HTTP',
      () async {
        var requests = 0;
        final network = MockClient((_) async {
          requests++;
          throw StateError('Network must not be reached');
        });
        addTearDown(network.close);
        final client = NativeProbeMansouClient(Directory.systemTemp, {
          'owned',
        }, network: network);
        final source = LibrarySource(
          id: 'test',
          kind: LibrarySourceKind.mansou,
          name: 'Isolated',
          endpoint: Uri.parse('https://must-not-request.invalid'),
        );
        // 同 ID 的漫画也不能冒充获准的小说测试源。
        final key = (
          kind: kind,
          id: kind == MansouManagedSourceKind.comic ? 'owned' : 'foreign',
        );
        await expectLater(
          client.setEnabled(source, [key], true, MansouImportCancellation()),
          throwsStateError,
        );
        await expectLater(
          client.setFavorite(source, key, true, MansouImportCancellation()),
          throwsStateError,
        );
        expect(requests, 0);
        expect(client.calls, isEmpty);
      },
    );
  }
}
