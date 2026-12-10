import 'dart:convert';

import 'package:fbooks/application/reader/annotation_resolver.dart';
import 'package:fbooks/data/persistence/annotation_anchor_proof_codec.dart';
import 'package:fbooks/domain/reading/annotation_anchor_proof.dart';
import 'package:fbooks/domain/reading/reading_annotation.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:flutter_test/flutter_test.dart';

const codec = JsonAnnotationAnchorProofCodec();
final original = AnnotationSourceIdentity(
  scope: 'original-file',
  sha256: List.filled(64, 'a').join(),
);
TextOffsetLocator range(String key, int index) => TextOffsetLocator(
  chapterIndex: index,
  offset: 0,
  textRange: TextRange(
    chapterKey: key,
    revision: 'r1',
    start: 0,
    end: key == 'b' ? 4 : 5,
  ),
);

class InputReader implements AnnotationEvidenceReader {
  @override
  String get publicationId => 'book';
  AnnotationSourceIdentity? source = original;
  final quotes = <String, String?>{'a': 'a part', 'b': '😀好文'};
  final reads = <String>[];
  Future<void> Function()? beforeRead;
  Object? failure;
  @override
  Future<AnnotationSourceIdentity?> sourceIdentity() async {
    if (failure != null) throw failure!;
    return source;
  }

  @override
  Future<String?> readQuote(ReadingLocator locator) async {
    final key = (locator as TextOffsetLocator).textRange!.chapterKey;
    reads.add(key);
    await beforeRead?.call();
    return quotes[key];
  }
}

ReadingAnnotation mark({
  String? proof,
  String quote = 'a part',
  ReadingLocator? locator,
  String publicationId = 'book',
}) => ReadingAnnotation(
  id: 'one',
  publicationId: publicationId,
  locator: locator ?? range('a', 0),
  quote: quote,
  color: AnnotationColor.yellow,
  note: 'note',
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
  anchorProof: proof,
);

void main() {
  late InputReader input;
  late AnnotationResolver resolver;
  setUp(() {
    input = InputReader();
    resolver = AnnotationResolver(reader: input, codec: codec);
  });

  Future<String> capture({ReadingLocator? locator}) async =>
      (await resolver.capture(
        publicationId: 'book',
        locator: locator ?? range('a', 0),
      ))!.anchorProof;

  test(
    'legacy and unknown proof remain pending without reading current content',
    () async {
      for (final proof in [null, '{"version":99,"opaque":"保留"}', 'broken']) {
        final annotation = mark(proof: proof);
        final result = await resolver.resolve(annotation);
        expect(result.state, AnnotationResolutionState.pendingConfirmation);
        expect(input.reads, isEmpty);
        expect(
          annotation
              .edit(
                color: AnnotationColor.blue,
                note: 'new',
                updatedAt: DateTime.utc(2027),
              )
              .anchorProof,
          proof,
        );
      }
    },
  );

  test(
    'new proof preserves strict whitespace and resolves against fixed input',
    () async {
      final captured = await resolver.capture(
        publicationId: 'book',
        locator: range('a', 0),
      );
      expect(captured!.quote, 'a part');
      final result = await resolver.resolve(mark(proof: captured.anchorProof));
      expect(result.isValid, isTrue);
    },
  );

  test(
    'same canonical quote with changed semantic whitespace is unlocatable',
    () async {
      final proof = await capture();
      input.quotes['a'] = 'apart';
      final result = await resolver.resolve(mark(proof: proof));
      expect(result.state, AnnotationResolutionState.unlocatable);
      expect(result.reason, AnnotationResolutionReason.changedQuote);
    },
  );

  test(
    'source digest changes reject equal quotes before range reads',
    () async {
      final proof = await capture();
      input.reads.clear();
      input.source = AnnotationSourceIdentity(
        scope: 'original-file',
        sha256: List.filled(64, 'b').join(),
      );
      final result = await resolver.resolve(mark(proof: proof));
      expect(result.reason, AnnotationResolutionReason.changedSource);
      expect(input.reads, isEmpty);
    },
  );

  test(
    'unavailable input stays pending instead of deleting or rebinding',
    () async {
      final annotation = mark(proof: await capture());
      input.failure = StateError('closed');
      expect(
        (await resolver.resolve(annotation)).reason,
        AnnotationResolutionReason.sourceUnavailable,
      );
      expect(annotation.quote, 'a part');
      expect(annotation.note, 'note');
    },
  );

  test(
    'missing range is unlocatable and never searches another identical quote',
    () async {
      final proof = await capture();
      input.quotes['a'] = null;
      input.quotes['b'] = 'a part';
      expect(
        (await resolver.resolve(mark(proof: proof))).reason,
        AnnotationResolutionReason.invalidRange,
      );
      expect(input.reads, everyElement('a'));
    },
  );

  test(
    'proof cannot be attached to another publication or changed locator',
    () async {
      final proof = await capture();
      for (final annotation in [
        mark(proof: proof, publicationId: 'other'),
        mark(proof: proof, locator: range('a', 1)),
        mark(proof: proof, quote: 'apart'),
      ]) {
        expect(
          (await resolver.resolve(annotation)).reason,
          AnnotationResolutionReason.invalidProof,
        );
      }
    },
  );

  test(
    'cross chapter proof requires every original range and strict quote',
    () async {
      final locator = TextMultiChapterLocator([range('a', 0), range('b', 1)]);
      final proof = await capture(locator: locator);
      final annotation = mark(
        proof: proof,
        locator: locator,
        quote: 'a part\n😀好文',
      );
      expect((await resolver.resolve(annotation)).isValid, isTrue);
      input.quotes['b'] = '😀改文';
      expect(
        (await resolver.resolve(annotation)).reason,
        AnnotationResolutionReason.changedQuote,
      );
      input.quotes['b'] = null;
      expect(
        (await resolver.resolve(annotation)).reason,
        AnnotationResolutionReason.invalidRange,
      );
    },
  );

  test(
    'source change while reading cannot publish a valid result or capture',
    () async {
      final proof = await capture();
      input.beforeRead = () async {
        input.source = AnnotationSourceIdentity(
          scope: 'original-file',
          sha256: List.filled(64, 'b').join(),
        );
      };
      expect(
        (await resolver.resolve(mark(proof: proof))).reason,
        AnnotationResolutionReason.changedSource,
      );
      input.source = original;
      expect(
        await resolver.capture(publicationId: 'book', locator: range('a', 0)),
        isNull,
      );
    },
  );

  test('cancelled generation cannot finish resolving or capturing', () async {
    final proof = await capture();
    var cancelled = false;
    input.beforeRead = () async => cancelled = true;
    await expectLater(
      resolver.resolve(mark(proof: proof), isCancelled: () => cancelled),
      throwsA(isA<AnnotationResolutionCancelled>()),
    );
    cancelled = false;
    await expectLater(
      resolver.capture(
        publicationId: 'book',
        locator: range('a', 0),
        isCancelled: () => cancelled,
      ),
      throwsA(isA<AnnotationResolutionCancelled>()),
    );
  });

  test(
    'malformed and unsupported proofs never crash annotation loading',
    () async {
      final valid = jsonDecode(await capture()) as Map<String, dynamic>;
      for (final parts in [
        [42],
        [null],
        [
          {'locator': 1},
        ],
        [
          {
            'locator': {
              'type': 'pdf-text-range',
              'value': '{"page":1,"ranges":[42]}',
            },
            'quote': 'a',
          },
        ],
      ]) {
        final raw = jsonEncode({...valid, 'parts': parts});
        expect(
          (await resolver.resolve(mark(proof: raw))).state,
          AnnotationResolutionState.pendingConfirmation,
        );
      }
      expect(
        codec.decode(
          jsonEncode({
            ...valid,
            'source': {
              'scope': 'mtime',
              'algorithm': 'sha256',
              'digest': original.sha256,
            },
          }),
        ),
        isNull,
      );
    },
  );
}
