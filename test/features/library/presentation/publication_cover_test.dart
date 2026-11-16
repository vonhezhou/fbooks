import 'dart:convert';
import 'dart:typed_data';

import 'package:fbooks/app/providers.dart';
import 'package:fbooks/data/reader/local_svg_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../support/svg_fixture.dart';

import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/features/library/presentation/publication_cover.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const source = LibrarySource(
    id: 'local-library',
    kind: LibrarySourceKind.local,
    name: 'Local library',
  );

  testWidgets(
    'local SVG covers use validated bytes and retain the default fallback on load failure',
    (tester) async {
      final uri = Uri.file('/managed/opaque-cover');
      final book = Publication(
        id: 'svg-cover',
        source: source,
        title: 'SVG',
        format: PublicationFormat.epub,
        assets: [
          PublicationAsset(
            id: 'cover',
            publicationId: 'svg-cover',
            kind: PublicationAssetKind.coverImage,
            location: uri,
            mediaType: 'image/svg+xml',
          ),
        ],
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            localSvgImageProvider(uri).overrideWith(
              (ref) async =>
                  LocalSvgImage(Uint8List.fromList(utf8.encode(svgFixture)))
                      .prepare(),
            ),
          ],
          child: MaterialApp(
            home: SizedBox(
              width: 120,
              height: 180,
              child: PublicationCover(publication: book),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(SvgPicture), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            localSvgImageProvider(uri).overrideWith(
              (ref) async => throw const FormatException('Invalid SVG'),
            ),
          ],
          child: MaterialApp(
            home: SizedBox(
              width: 120,
              height: 180,
              child: PublicationCover(publication: book),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.widget<Image>(find.byType(Image)).image, isA<AssetImage>());
    },
  );

  testWidgets('uses the generated default-cover asset when no cover exists', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 120,
            height: 180,
            child: PublicationCover(
              publication: Publication(
                id: 'without-cover',
                source: source,
                title: 'Without cover',
                format: PublicationFormat.epub,
              ),
            ),
          ),
        ),
      ),
    );

    final image = tester.widget<Image>(find.byType(Image));

    expect(image.image, isA<AssetImage>());
  });

  testWidgets('prefers a generated cover asset over the remote cover URI', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 120,
            height: 180,
            child: PublicationCover(
              publication: Publication(
                id: 'with-cover',
                source: source,
                title: 'With cover',
                format: PublicationFormat.comicArchive,
                coverUri: Uri.parse('https://example.test/cover.jpg'),
                assets: [
                  PublicationAsset(
                    id: 'generated-cover',
                    publicationId: 'with-cover',
                    kind: PublicationAssetKind.coverImage,
                    location: Uri.file('/managed/cover.jpg'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    final image = tester.widget<Image>(find.byType(Image));

    expect(image.image, isA<FileImage>());
  });
}
