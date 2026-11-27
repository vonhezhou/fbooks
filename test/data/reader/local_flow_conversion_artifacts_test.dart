import 'dart:async';
import 'dart:io';

import 'package:fbooks/application/reader/converted_flow_reading_session.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/local_flow_conversion_artifacts.dart';
import 'package:fbooks/domain/reading/converted_flow_book.dart';
import 'package:fbooks/domain/reading/flow_conversion_artifact.dart';
import 'package:fbooks/domain/reading/flow_link.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/converted_flow_fixture.dart';

void main() {
  late Directory directory;
  setUp(() async {
    directory = await Directory.systemTemp.createTemp(
      'fbooks-conversion-store-',
    );
    addTearDown(() => directory.delete(recursive: true));
  });

  test('only the current version fingerprint names its published head', () async {
    final artifact = await convertedFlowFixture();
    final store = LocalFlowConversionArtifacts(directory);
    await store.publish(artifact);
    final key = artifact.key;
    final changed = FlowConversionKey(
      publicationId: key.publicationId,
      assetId: key.assetId,
      sourceDigest: key.sourceDigest,
      converterVersion: '${key.converterVersion}/next',
      profileVersion: key.profileVersion,
      documentVersion: key.documentVersion,
    );
    File head(FlowConversionKey value) => File(
      '${directory.path}/${LocalFlowConversionArtifacts.directoryNameForKey(value)}/head',
    );
    expect(await head(key).exists(), isTrue);
    expect(await head(changed).exists(), isFalse);
    expect(await store.load(changed), isNull);
    expect(await store.load(key), isNotNull);
  });

  test('a symbolic cache root cannot redirect publication writes outside its owner', () async {
    final artifact = await convertedFlowFixture();
    final outside = await Directory('${directory.path}/outside').create();
    final sentinel = File('${outside.path}/keep.txt');
    await sentinel.writeAsString('keep');
    final link = await Link('${directory.path}/redirect').create(outside.path);
    final store = LocalFlowConversionArtifacts(Directory(link.path));
    await expectLater(store.publish(artifact), throwsFormatException);
    expect(await store.load(artifact.key), isNull);
    expect(await sentinel.readAsString(), 'keep');
    expect((await outside.list().toList()).length, 1);
  });

  test('new repository instance restores document anchors notes and diagnostic provenance', () async {
    final artifact = await convertedFlowFixture();
    final store = LocalFlowConversionArtifacts(directory);
    await store.publish(artifact);
    final restored = (await LocalFlowConversionArtifacts(directory)
        .load(artifact.key))!;
    final session = ConvertedFlowReadingSession(restored.book);
    final destination = (await session.loadLinkContent(
      const FlowLinkTarget(chapterIndex: 1, anchor: 'target', isFootnote: true),
    ))!;
    expect(destination.footnote!.text, 'Second target');
    expect(
      FlowTextIndex(await session.loadChapter(1))
          .validate(destination.locator.textRange!),
      TextRangeStatus.resolved,
    );
    expect(
      await session.loadLinkContent(
        const FlowLinkTarget(chapterIndex: 1, anchor: 'duplicate'),
      ),
      isNull,
    );
    expect(restored.notices, artifact.notices);
    expect(restored.book.chapterKeyPrefixes, artifact.book.chapterKeyPrefixes);
    expect(restored.unavailableResources, artifact.unavailableResources);
  });

  test('manifest write failure preserves the prior head and cleans this request staging', () async {
    final artifact = await convertedFlowFixture();
    final store = LocalFlowConversionArtifacts(directory);
    await store.publish(artifact);
    final filesBefore = await directory
        .list(recursive: true)
        .map((entry) => entry.path)
        .toList();
    final failing = LocalFlowConversionArtifacts(
      directory,
      write: (file, bytes) async {
        if (file.path.endsWith('manifest.json')) {
          throw const FileSystemException('injected write failure');
        }
        await file.writeAsBytes(bytes, flush: true);
      },
    );
    await expectLater(
      failing.publish(artifact),
      throwsA(isA<FileSystemException>()),
    );
    expect(
      (await store.load(artifact.key))!.book.document.chapters.first.text,
      artifact.book.document.chapters.first.text,
    );
    final filesAfter = await directory
        .list(recursive: true)
        .map((entry) => entry.path)
        .toList();
    expect(filesAfter.toSet(), filesBefore.toSet());
    await store.publish(artifact);
    expect(await store.load(artifact.key), isNotNull);
  });

  test('cancellation before head replacement removes promoted output and retains prior state', () async {
    final artifact = await convertedFlowFixture();
    final store = LocalFlowConversionArtifacts(directory);
    await store.publish(artifact);
    final before = await directory
        .list(recursive: true)
        .map((entry) => entry.path)
        .toList();
    var cancelled = false;
    final cancelling = LocalFlowConversionArtifacts(
      directory,
      write: (file, bytes) async {
        await file.writeAsBytes(bytes, flush: true);
        if (file.path.split('/').last.startsWith('.head-')) cancelled = true;
      },
    );
    await expectLater(
      cancelling.publish(artifact, isCancelled: () => cancelled),
      throwsA(isA<FlowConversionCancelled>()),
    );
    expect(
      (await directory
              .list(recursive: true)
              .map((entry) => entry.path)
              .toList())
          .toSet(),
      before.toSet(),
    );
    expect(await store.load(artifact.key), isNotNull);
  });

  test(
    'reader observes old complete output while another publish is staged',
    () async {
      final artifact = await convertedFlowFixture();
      final store = LocalFlowConversionArtifacts(directory);
      await store.publish(artifact);
      final staged = Completer<void>();
      final release = Completer<void>();
      final publishing = LocalFlowConversionArtifacts(
        directory,
        write: (file, bytes) async {
          await file.writeAsBytes(bytes, flush: true);
          if (file.path.endsWith('manifest.json')) {
            staged.complete();
            await release.future;
          }
        },
      ).publish(artifact);
      await staged.future;
      expect(await store.load(artifact.key), isNotNull);
      await store.publish(artifact);
      expect(await store.load(artifact.key), isNotNull);
      release.complete();
      await publishing;
      expect(await store.load(artifact.key), isNotNull);
    },
  );

  test(
    'corrupt cached bytes are a miss and rebuilding retains a readable book',
    () async {
      final artifact = await convertedFlowFixture();
      final store = LocalFlowConversionArtifacts(directory);
      await store.publish(artifact);
      final document =
          (await directory
                      .list(recursive: true)
                      .where(
                        (entry) =>
                            entry is File &&
                            entry.path.endsWith('document.json'),
                      )
                      .toList())
                  .single
              as File;
      await document.writeAsString('corrupt');
      expect(await store.load(artifact.key), isNull);
      await store.publish(artifact);
      expect(
        (await store.load(artifact.key))!.book.document.chapters.length,
        2,
      );
    },
  );

  test(
    'profile changes never reuse an artifact built with the earlier profile',
    () async {
      final first = await convertedFlowFixture();
      final second = await convertedFlowFixture(profileVersion: 2);
      final store = LocalFlowConversionArtifacts(directory);
      await store.publish(first);
      expect(await store.load(second.key), isNull);
      await store.publish(second);
      expect((await store.load(first.key))!.key.profileVersion, 1);
      expect((await store.load(second.key))!.key.profileVersion, 2);
    },
  );

  test('head path traversal never reads a file outside the dedicated key directory', () async {
    final artifact = await convertedFlowFixture();
    final store = LocalFlowConversionArtifacts(directory);
    await store.publish(artifact);
    final head =
        (await directory
                    .list(recursive: true)
                    .where(
                      (entry) => entry is File && entry.path.endsWith('/head'),
                    )
                    .toList())
                .single
            as File;
    await head.writeAsString('../../outside');
    expect(await store.load(artifact.key), isNull);
  });
}
