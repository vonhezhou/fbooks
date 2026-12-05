import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/library/local_publication_importer.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/features/library/presentation/publication_details_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late _ImagePicker images;
  late _FilePicker files;

  setUp(() {
    images = _ImagePicker();
    files = _FilePicker();
  });

  Future<void> openRepair(
    WidgetTester tester, {
    bool imageFolder = true,
    Size size = const Size(390, 844),
  }) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final publication = Publication(
      id: 'comic',
      source: const LibrarySource(
        id: 'local',
        kind: LibrarySourceKind.local,
        name: 'Local',
      ),
      title: 'Comic',
      authors: const [],
      format: PublicationFormat.comicArchive,
      assets: [
        if (imageFolder)
          PublicationAsset(
            id: 'origin',
            publicationId: 'comic',
            kind: PublicationAssetKind.importedSource,
            location: Uri.parse('fbooks-image-folder://sha256/original'),
          ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          localImageFolderPickerProvider.overrideWithValue(images),
          localPublicationPickerProvider.overrideWithValue(files),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Consumer(
              builder: (context, ref, _) => FilledButton(
                onPressed: () => repairLocalPublication(
                  context,
                  ref,
                  publication,
                  closePageOnSuccess: false,
                ),
                child: const Text('Repair'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Repair'));
    await tester.pumpAndSettle();
  }

  testWidgets('image-folder repair can reselect its original source kind', (
    tester,
  ) async {
    await openRepair(tester);
    expect(files.formats, isEmpty);
    await tester.tap(find.text('Import image folder'));
    await tester.pumpAndSettle();
    expect(images.calls, 1);
    expect(files.formats, isEmpty);
    expect(find.text('Repair'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('image-folder repair retains explicit CBZ file replacement', (
    tester,
  ) async {
    await openRepair(tester, size: const Size(1024, 768));
    await tester.tap(find.text('Local files'));
    await tester.pumpAndSettle();
    expect(files.formats, [PublicationFormat.comicArchive]);
    expect(images.calls, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('cancelling source choice opens neither external picker', (
    tester,
  ) async {
    await openRepair(tester, size: const Size(1440, 900));
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(images.calls, 0);
    expect(files.formats, isEmpty);
    expect(find.text('Repair'), findsOneWidget);
  });

  testWidgets('ordinary CBZ repair still opens the file picker directly', (
    tester,
  ) async {
    await openRepair(tester, imageFolder: false);
    expect(files.formats, [PublicationFormat.comicArchive]);
    expect(images.calls, 0);
    expect(find.text('Import image folder'), findsNothing);
  });
}

// 只替代系统选择器边界；返回取消，避免为选择分流加载持久化和修复服务。
class _ImagePicker implements LocalImageFolderPicker {
  int calls = 0;

  @override
  Future<LocalPublicationCandidate?> pick({Uri? directory}) async {
    calls++;
    return null;
  }
}

class _FilePicker implements LocalPublicationPicker {
  final formats = <PublicationFormat>[];

  @override
  Future<List<LocalPublicationCandidate>> pick() =>
      throw StateError('Repair must not use the import picker');

  @override
  Future<LocalPublicationCandidate?> pickReplacement(
    PublicationFormat format,
  ) async {
    formats.add(format);
    return null;
  }
}
