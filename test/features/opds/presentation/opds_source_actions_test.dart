import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/opds/opds_url_credentials.dart';
import 'package:fbooks/application/opds/opds_credentials.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/features/opds/presentation/opds_source_actions.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/opds_fakes.dart';

void main() {
  testWidgets(
    'editor returns safe source and retains URL credential when editing its name',
    (tester) async {
      final sources = FakeLibrarySourceRepository();
      final credentials = FakeOpdsCredentialsRepository();
      LibrarySource? saved;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            librarySourceRepositoryProvider.overrideWithValue(sources),
            publicationRepositoryProvider.overrideWithValue(
              FakePublicationRepository(),
            ),
            opdsCredentialsRepositoryProvider.overrideWithValue(credentials),
          ],
          child: MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () async {
                    saved = await showOpdsSourceEditor(context, source: saved);
                  },
                  child: const Text('Open editor'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open editor'));
      await tester.pumpAndSettle();
      final endpoint = Uri.parse('https://books.test/api/opds/private-secret');
      await tester.enterText(find.byType(TextField).at(0), endpoint.toString());
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();
      expect(saved, isNotNull);
      expect(saved!.id, isNot(contains('private-secret')));
      expect(saved!.endpoint.toString(), isNot(contains('private-secret')));
      final original = credentials.values[saved!.id]!.url!;
      await tester.tap(find.text('Open editor'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byType(TextField).first).controller!.text,
        OpdsUrlCredentials.displayEndpoint(saved!.endpoint),
      );
      await tester.enterText(find.byType(TextField).at(3), 'Renamed');
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();
      expect(saved!.name, 'Renamed');
      expect(credentials.values[saved!.id]!.url, same(original));
      expect(original.reveal(saved!.endpoint!), endpoint);
      // 改为公开地址后，再次改名仍须保留历史下载认证和迁移身份。
      await credentials.save(
        saved!.id,
        OpdsCredentials(
          url: original,
          migrationPreviousIds: const [
            'opds:https://old.test/api/opds/old-secret',
          ],
        ),
      );
      await tester.tap(find.text('Open editor'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField).first,
        'https://public.test/catalog',
      );
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();
      expect(saved!.endpoint, Uri.parse('https://public.test/catalog'));
      final historical = credentials.values[saved!.id]!.url!;
      expect(historical.origin, 'https://public.test');
      expect(historical.reveal(original.conceal(endpoint)), endpoint);
      await tester.tap(find.text('Open editor'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(3), 'Public renamed');
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();
      expect(saved!.name, 'Public renamed');
      expect(credentials.values[saved!.id]!.url, same(historical));
      expect(credentials.values[saved!.id]!.migrationPreviousIds, [
        'opds:https://old.test/api/opds/old-secret',
      ]);
      expect(tester.takeException(), isNull);
    },
  );
}
