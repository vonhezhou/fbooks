import 'package:fbooks/application/audiobookshelf/audiobookshelf_ebook.dart';
import 'package:fbooks/features/library/presentation/publication_details_page.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/app/theme.dart';
import 'package:fbooks/application/sources/source_catalog.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/mansou_fakes.dart';
import '../../../support/source_visual_capture.dart';

void main() {
  setUpAll(loadSourcePreviewFonts);
  for (final width in [360, 800, 1280]) {
    testWidgets('offline pair follows library changes at $width', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width.toDouble(), 780);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final books = MemoryMansouPublications();
      addTearDown(books.close);

      final source = LibrarySource(
        id: 'abs',
        name: 'Shelf',
        kind: LibrarySourceKind.audiobookshelf,
        endpoint: Uri.parse('https://example.org/'),
      );
      Publication audio(String id) {
        final catalog = CatalogBook(
          source: source,
          key: id,
          sourceKey: 'library',
          title: 'Ocean Sounds',
          format: PublicationFormat.audio,
        );
        return Publication(
          id: id,
          source: source,
          title: catalog.title,
          format: catalog.format,
          assets: [
            PublicationAsset(
              id: 'identity-$id',
              publicationId: id,
              kind: PublicationAssetKind.importedSource,
              location: catalog.identity,
            ),
            PublicationAsset(
              id: 'remote-$id',
              publicationId: id,
              kind: PublicationAssetKind.remoteAcquisition,
              location: Uri.parse('https://example.org/$id'),
            ),
            PublicationAsset(
              id: 'file-$id',
              publicationId: id,
              kind: PublicationAssetKind.managedFile,
              location: Uri.file('/tmp/$id.mp3'),
            ),
          ],
        );
      }

      final first = audio('a'), other = audio('b');
      final text = Publication(
        id: 't',
        source: const LibrarySource(
          id: 'local',
          name: 'Local',
          kind: LibrarySourceKind.local,
        ),
        title: first.title,
        format: PublicationFormat.epub,
        assets: [
          PublicationAsset(
            id: 'link',
            publicationId: 't',
            kind: PublicationAssetKind.importedSource,
            location: ebookOrigin(first)!,
          ),
        ],
      );
      books.items.addAll([first, other]);
      final selected = ValueNotifier(first);
      addTearDown(selected.dispose);
      const boundary = Key('abs-pair');
      final preview = sourcePreviewTheme(buildFbooksTheme(Brightness.light));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            publicationRepositoryProvider.overrideWithValue(books),
            readingProgressProvider.overrideWith((ref, id) async => null),
            publicationContentInfoProvider.overrideWith(
              (ref, id) async => null,
            ),
          ],
          child: RepaintBoundary(
            key: boundary,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: preview.copyWith(
                appBarTheme: preview.appBarTheme.copyWith(
                  titleTextStyle: preview.appBarTheme.titleTextStyle?.copyWith(
                    fontFamily: preview.textTheme.titleLarge?.fontFamily,
                  ),
                ),
              ),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: ValueListenableBuilder(
                valueListenable: selected,
                builder: (_, book, _) => PublicationDetailsPage(
                  key: ValueKey(book.id),
                  publication: book,
                ),
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();
      expect(find.text('Download companion ebook'), findsOneWidget);
      await books.save(text);
      await tester.pumpAndSettle();
      expect(find.text('Open companion ebook'), findsOneWidget);
      await captureSourcePreview(tester, boundary, '/tmp/abs-pair-$width.png');
      selected.value = other;
      await tester.pumpAndSettle();
      expect(find.text('Download companion ebook'), findsOneWidget);
      selected.value = text;
      await tester.pumpAndSettle();
      expect(find.text('Open audiobook'), findsOneWidget);
      await books.delete(first.id);
      await books.save(other);
      await tester.pumpAndSettle();
      expect(find.text('Open audiobook'), findsNothing);
    });
  }
}
