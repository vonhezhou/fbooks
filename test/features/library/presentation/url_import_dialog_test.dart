import 'dart:async';

import 'package:flutter/services.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/library/local_publication_importer.dart';
import 'package:fbooks/application/library/publication_url_importer.dart';
import 'package:fbooks/features/library/presentation/url_import_dialog.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Importer implements PublicationUrlImporter {
  final received = <Uri>[];
  Future<LocalPublicationImportResult> Function(
    UrlImportCancellation,
    void Function(UrlImportProgress)?,
  )?
  action;
  @override
  Future<LocalPublicationImportResult> import(
    Uri uri, {
    UrlImportCancellation? cancellation,
    void Function(UrlImportProgress)? onProgress,
  }) async {
    received.add(uri);
    return action?.call(cancellation!, onProgress) ??
        LocalPublicationImportResult(
          imported: [],
          duplicates: [],
          unsupported: [],
        );
  }
}

void main() {
  late _Importer importer;
  setUp(() => importer = _Importer());

  Future<void> pump(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [publicationUrlImporterProvider.overrideWithValue(importer)],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showUrlImportDialog(context),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'invalid URLs are rejected and successful importing closes the dialog',
    (tester) async {
      await pump(tester);
      await tester.enterText(find.byType(TextField), 'file:///book.txt');
      await tester.tap(find.text('Import books'));
      await tester.pumpAndSettle();
      expect(find.text('Enter an HTTP or HTTPS URL.'), findsOneWidget);
      expect(importer.received, isEmpty);
      await tester.enterText(
        find.byType(TextField),
        ' https://example.org/book.txt#page ',
      );
      await tester.tap(find.text('Import books'));
      await tester.pumpAndSettle();
      expect(importer.received, [Uri.parse('https://example.org/book.txt')]);
      expect(find.byType(UrlImportDialog), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'download cancellation aborts the operation and closes the dialog',
    (tester) async {
      importer.action = (cancellation, progress) async {
        progress?.call(
          const UrlImportProgress(receivedBytes: 10, totalBytes: 100),
        );
        await cancellation.whenCancelled;
        throw const UrlImportCancelled();
      };
      await pump(tester);
      await tester.enterText(
        find.byType(TextField),
        'https://example.org/book.txt',
      );
      await tester.tap(find.text('Import books'));
      await tester.pump();
      expect(
        tester
            .widget<LinearProgressIndicator>(
              find.byType(LinearProgressIndicator),
            )
            .value,
        .1,
      );
      expect(find.text('Downloading…'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.byType(UrlImportDialog), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'the import commit phase keeps the dialog until the operation finishes',
    (tester) async {
      final gate = Completer<LocalPublicationImportResult>();
      importer.action = (_, progress) {
        progress?.call(const UrlImportProgress(importing: true));
        return gate.future;
      };
      await pump(tester);
      await tester.enterText(
        find.byType(TextField),
        'https://example.org/book.txt',
      );
      await tester.tap(find.text('Import books'));
      await tester.pump();
      expect(
        tester
            .widget<TextButton>(find.widgetWithText(TextButton, 'Cancel'))
            .onPressed,
        isNull,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(find.byType(UrlImportDialog), findsOneWidget);
      gate.complete(
        LocalPublicationImportResult(
          imported: [],
          duplicates: [],
          unsupported: [],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(UrlImportDialog), findsNothing);
    },
  );

  testWidgets(
    'failures preserve the URL for retry and web documents show a specific message',
    (tester) async {
      importer.action = (_, _) async => throw const WebDocumentImportRequired();
      await pump(tester);
      await tester.enterText(
        find.byType(TextField),
        'https://example.org/article',
      );
      await tester.tap(find.text('Import books'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'This link returns a web document. Enter a direct book-file URL or import its document folder.',
        ),
        findsOneWidget,
      );
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'https://example.org/article',
      );
      importer.action = null;
      await tester.tap(find.text('Import books'));
      await tester.pumpAndSettle();
      expect(importer.received, hasLength(2));
      expect(find.byType(UrlImportDialog), findsNothing);
    },
  );
}
