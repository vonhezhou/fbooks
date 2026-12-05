import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:drift/native.dart';
import 'package:fbooks/application/opds/opds_source_manager.dart';
import 'package:fbooks/data/backup/local_library_backup.dart';
import 'package:fbooks/data/opds/http_opds_catalog_client.dart';
import 'package:fbooks/data/persistence/drift_library_source_repository.dart';
import 'package:fbooks/data/persistence/drift_publication_repository.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/opds_fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'source, publication URLs and exported backup retain no URL credential',
    () async {
      final root = await Directory.systemTemp.createTemp(
        'fbooks-opds-safe-backup-',
      );
      final database = LocalDatabase.forTesting(NativeDatabase.memory());
      addTearDown(() async {
        await database.close();
        await root.delete(recursive: true);
      });
      SharedPreferences.setMockInitialValues({});
      final sources = DriftLibrarySourceRepository(database);
      final publications = DriftPublicationRepository(database);
      final secure = FakeOpdsCredentialsRepository();
      final raw = Uri.parse('https://books.test/api/opds/private-secret');
      final source = await OpdsSourceManager(sources, secure, publications)
          .save(
            LibrarySource(
              id: 'opds:$raw',
              kind: LibrarySourceKind.opds,
              name: 'Books',
              endpoint: raw,
            ),
            null,
            creating: true,
          );
      final client = HttpOpdsCatalogClient(
        MockClient(
          (_) async => http.Response(
            jsonEncode({
              'publications': [
                {
                  'metadata': {'title': 'A book'},
                  'images': [
                    {'href': '$raw/cover'},
                  ],
                  'links': [
                    {
                      'rel': 'http://opds-spec.org/acquisition',
                      'href': '$raw/book.epub',
                      'type': 'application/epub+zip',
                    },
                  ],
                },
              ],
            }),
            200,
          ),
        ),
      );
      final book = (await client.fetch(
        source.endpoint!,
        credentials: await secure.load(source.id),
      )).publications.single;
      await publications.save(
        Publication(
          id: 'book',
          source: source,
          title: book.title,
          authors: book.authors,
          format: PublicationFormat.epub,
          coverUri: book.coverUri,
          assets: [
            PublicationAsset(
              id: 'remote',
              publicationId: 'book',
              kind: PublicationAssetKind.remoteAcquisition,
              location: book.acquisitions.single.href,
            ),
          ],
        ),
      );
      for (final table in [
        'stored_library_sources',
        'stored_publications',
        'stored_publication_assets',
      ]) {
        final rows = await database.customSelect('SELECT * FROM $table').get();
        expect(
          rows.map((row) => row.data).toString(),
          isNot(contains('private-secret')),
        );
      }
      final backup = await LocalLibraryBackup(
        database,
        root: () async => root,
        temporary: () async => root,
      ).create(includeBooks: false);
      final archive = ZipDecoder().decodeBytes(
        await File.fromUri(backup).readAsBytes(),
      );
      for (final file in archive.files.where((file) => file.isFile)) {
        expect(
          utf8.decode(file.content as List<int>, allowMalformed: true),
          isNot(contains('private-secret')),
        );
      }
      expect((await sources.listSources()).single.endpoint, source.endpoint);
      expect(
        (await publications.listPublications()).single.assets.single.location,
        book.acquisitions.single.href,
      );
    },
  );
}
