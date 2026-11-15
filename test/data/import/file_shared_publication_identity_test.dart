import 'dart:io';

import 'package:fbooks/data/import/file_shared_publication_identity.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'shared identity depends on bytes and format, and survives renamed paths',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'fbooks-share-identity-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final first = File('${directory.path}/one.txt');
      final second = File('${directory.path}/中文 二.txt');
      final markdown = File('${directory.path}/one.md');
      await first.writeAsString('same body');
      await second.writeAsString('same body');
      await markdown.writeAsString('same body');
      const identity = FileSharedPublicationIdentity();
      expect(
        await identity.identify(first.uri),
        await identity.identify(second.uri),
      );
      expect(
        await identity.identify(first.uri),
        isNot(await identity.identify(markdown.uri)),
      );
      await second.writeAsString('changed body');
      expect(
        await identity.identify(first.uri),
        isNot(await identity.identify(second.uri)),
      );
      expect(
        await identity.identify(File('${directory.path}/unsupported.bin').uri),
        isNull,
      );
    },
  );
}
