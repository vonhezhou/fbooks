import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/reader/annotation_resolver.dart';
import 'package:fbooks/data/persistence/annotation_anchor_proof_codec.dart';
import 'package:fbooks/domain/reading/annotation_anchor_proof.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/features/reader/presentation/annotation_migration_dialog.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/publication_version_fixture.dart';

class _Evidence implements AnnotationEvidenceReader {
  @override
  String get publicationId => 'book';
  @override
  Future<AnnotationSourceIdentity?> sourceIdentity() async =>
      AnnotationSourceIdentity(
        scope: 'original-file',
        sha256: PublicationVersionFixture.newHash,
      );
  @override
  Future<String?> readQuote(ReadingLocator locator) async => 'Target quote';
}

void main() {
  for (final size in [
    const Size(360, 800),
    const Size(800, 1000),
    const Size(1280, 900),
  ]) {
    testWidgets(
      'explicit target preview cancels without writes then confirms one independent binding at $size',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final fixture = PublicationVersionFixture();
        await fixture.seed();
        addTearDown(fixture.database.close);
        final originalStamp = await fixture.repository.annotationStamp(
          'book',
          'note',
        );
        final resolver = AnnotationResolver(
          reader: _Evidence(),
          codec: const JsonAnnotationAnchorProofCodec(),
        );
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              localDatabaseProvider.overrideWithValue(fixture.database),
              publicationVersionRepositoryProvider.overrideWithValue(
                fixture.repository,
              ),
              readingAnnotationRepositoryProvider.overrideWithValue(
                fixture.annotations,
              ),
            ],
            child: MaterialApp(
              locale: const Locale('en'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: Scaffold(
                body: Consumer(
                  builder: (context, ref, _) => TextButton(
                    onPressed: () => offerAnnotationMigration(
                      context,
                      ref,
                      publicationId: 'book',
                      target: PublicationVersionFixture.range(20),
                      resolver: resolver,
                      isCurrent: () => true,
                    ),
                    child: const Text('Select target'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Select target'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('annotation-migrate-note')));
        await tester.pumpAndSettle();
        expect(find.text('Original quote'), findsNWidgets(2));
        expect(find.text('Target quote'), findsNWidgets(2));
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(await fixture.repository.bindings('book'), isEmpty);
        await tester.tap(find.text('Select target'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('annotation-migrate-note')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('annotation-confirm-migration')));
        await tester.pumpAndSettle();
        expect(await fixture.repository.bindings('book'), hasLength(1));
        expect(
          await fixture.repository.annotationStamp('book', 'note'),
          originalStamp,
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
      },
    );
  }
}
