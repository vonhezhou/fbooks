import 'dart:convert';
import 'dart:io';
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
    'an explicitly retained cover wins over other managed cover assets',
    (tester) async {
      final sourceCover = File('assets/images/default_audiobook_cover.jpg')
          .absolute
          .uri;
      final retained = File('assets/images/default_book_cover.png')
          .absolute
          .uri;
      await tester.pumpWidget(
        MaterialApp(
          home: PublicationCover(
            publication: Publication(
              id: 'merged',
              source: source,
              title: 'Merged book',
              format: PublicationFormat.audio,
              coverUri: retained,
              assets: [
                for (final location in [sourceCover, retained])
                  PublicationAsset(
                    id: location.path,
                    publicationId: 'merged',
                    kind: PublicationAssetKind.coverImage,
                    location: location,
                  ),
              ],
            ),
          ),
        ),
      );
      expect(
        (tester.widget<Image>(find.byType(Image)).image as FileImage).file.uri,
        retained,
      );
    },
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

  testWidgets(
    'uses the ink background with current title and authors when no cover exists',
    (tester) async {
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
                  title: '寒江诗集',
                  authors: ['柳宗元'],
                  format: PublicationFormat.epub,
                ),
              ),
            ),
          ),
        ),
      );

      final image = tester.widget<Image>(find.byType(Image));

      expect(image.image, isA<AssetImage>());
      expect(
        (image.image as AssetImage).assetName,
        'assets/images/default_book_cover.png',
      );
      expect(find.text('寒江诗集', findRichText: true), findsOneWidget);
      expect(find.text('柳宗元', findRichText: true), findsOneWidget);
    },
  );

  testWidgets(
    'existing TXT placeholders fall back while supplied covers remain usable',
    (tester) async {
      final legacyCover = Uri.file('/managed/old-uuid.png');
      final remoteCover = Uri.parse('https://example.test/cover.jpg');
      for (final coverUri in [null, legacyCover, remoteCover]) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: PublicationCover(
                width: 120,
                height: 160,
                publication: Publication(
                  id: 'legacy-text',
                  source: source,
                  title: '江雪',
                  format: PublicationFormat.text,
                  coverUri: coverUri,
                  assets: [
                    PublicationAsset(
                      id: 'legacy-cover',
                      publicationId: 'legacy-text',
                      kind: PublicationAssetKind.coverImage,
                      location: legacyCover,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        final image = tester.widget<Image>(find.byType(Image));
        if (coverUri == remoteCover) {
          expect(image.image, isA<NetworkImage>());
        } else {
          expect(image.image, isA<AssetImage>());
          expect(find.text('江雪', findRichText: true), findsOneWidget);
        }
      }
    },
  );

  testWidgets(
    'missing covers render at thumbnail, phone, tablet and desktop sizes',
    (tester) async {
      for (final size in [
        const Size(36, 48),
        const Size(120, 160),
        const Size(240, 320),
        const Size(360, 480),
      ]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark(),
            home: Scaffold(
              body: PublicationCover(
                width: size.width,
                height: size.height,
                publication: const Publication(
                  id: 'long-title',
                  source: source,
                  title: '一个很长很长的书名 Long Book Title 测试水墨封面的多行排版',
                  authors: ['作者甲', '作者乙', '  '],
                  format: PublicationFormat.comicArchive,
                ),
              ),
            ),
          ),
        );
        expect(find.text('作者甲 · 作者乙', findRichText: true), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    },
  );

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
