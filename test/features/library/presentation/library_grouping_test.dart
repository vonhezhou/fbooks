import 'dart:io';

import 'package:flutter/services.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/features/library/presentation/publication_browser_controls.dart';
import 'package:fbooks/features/library/presentation/publication_group_entry.dart';
import 'package:fbooks/features/library/presentation/publication_list.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/source_visual_capture.dart';

const _source = LibrarySource(
  id: 'local',
  kind: LibrarySourceKind.local,
  name: 'Local',
);
Publication _book(
  String id,
  bool audio, {
  String? series = 'Adventure saga',
  String? volume,
}) => Publication(
  id: id,
  source: _source,
  title: id,
  format: audio ? PublicationFormat.audio : PublicationFormat.epub,
  series: series,
  seriesNumber: volume,
);

void main() {
  setUpAll(() async {
    await loadSourcePreviewFonts();
    final font = Platform.environment['FBOOKS_VISUAL_FONT'];
    if (font != null) {
      await (FontLoader('serif')..addFont(
            Future.value(ByteData.sublistView(await File(font).readAsBytes())),
          ))
          .load();
    }
  });
  for (final width in [390.0, 800.0, 1280.0]) {
    for (final view in PublicationViewMode.values) {
      testWidgets(
        'fixed audio grouping, book view and member selection at $width $view',
        (tester) async {
          await tester.binding.setSurfaceSize(Size(width, 844));
          addTearDown(() => tester.binding.setSurfaceSize(null));
          final books = [
            _book('Audio volume 2', true, volume: '2'),
            _book('Audio volume 1', true, volume: '1'),
            _book('Ebook volume 1', false, volume: '1'),
            _book('Ebook volume 2', false, volume: '2'),
            _book('Standalone audio', true, series: null),
          ];
          final all = [
            ...books,
            _book('Excluded audio volume 3', true, volume: '3'),
          ];
          var grouped = false;
          var selecting = false;
          final selected = <String>{};
          late StateSetter refresh;
          await tester.pumpWidget(
            const MaterialApp(home: SizedBox(key: Key('preload'))),
          );
          final preload = tester.element(find.byKey(const Key('preload')));
          await tester.runAsync(() async {
            for (final asset in [
              'assets/images/default_book_cover.png',
              'assets/images/default_audiobook_cover.jpg',
            ]) {
              await precacheImage(AssetImage(asset), preload);
            }
          });
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                libraryPublicationsProvider.overrideWith(
                  (ref) => Stream.value(all),
                ),
                readingProgressProvider.overrideWith((ref, id) async => null),
                audioTracksProvider.overrideWith((ref, id) => Stream.value([])),
              ],
              child: MaterialApp(
                theme: sourcePreviewTheme(ThemeData()),
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                builder: (context, child) => RepaintBoundary(
                  key: const Key('library-grouping-preview'),
                  child: child!,
                ),
                home: StatefulBuilder(
                  builder: (context, setState) {
                    refresh = setState;
                    return Scaffold(
                      body: Column(
                        children: [
                          TextButton(
                            onPressed: () => setState(() => grouped = !grouped),
                            child: const Text('Toggle ordinary books'),
                          ),
                          Expanded(
                            child: CustomScrollView(
                              slivers: [
                                PublicationSliver(
                                  publications: books,
                                  viewMode: view,
                                  groupBooksBySeries: grouped,
                                  selectionMode: selecting,
                                  selectedPublicationIds: selected,
                                  onSelectionStarted: (id) => setState(() {
                                    selecting = true;
                                    selected.add(id);
                                  }),
                                  onSelectionChanged: (id) => setState(() {
                                    if (!selected.add(id)) selected.remove(id);
                                  }),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.byType(PublicationGroupEntry), findsOneWidget);
          expect(find.text('Ebook volume 1', findRichText: true), findsWidgets);
          expect(
            find.text('Standalone audio', findRichText: true),
            findsWidgets,
          );
          expect(find.text('Without a series'), findsNothing);
          await tester.tap(find.text('Toggle ordinary books'));
          await tester.pumpAndSettle();
          expect(find.byType(PublicationGroupEntry), findsNWidgets(2));
          final audio = find.byWidgetPredicate(
            (widget) => widget is PublicationGroupEntry && widget.entry.isAudio,
          );
          await tester.ensureVisible(audio);
          await tester.tap(audio);
          await tester.pumpAndSettle();
          expect(find.text('Audio volume 1'), findsOneWidget);
          expect(find.text('Audio volume 2'), findsOneWidget);
          expect(find.text('Excluded audio volume 3'), findsNothing);
          expect(find.text('Ebook volume 1'), findsNothing);
          await tester.pageBack();
          await tester.pumpAndSettle();
          await captureSourcePreview(
            tester,
            const Key('library-grouping-preview'),
            '/tmp/fbooks-library-grouping-$width-${view.name}.png',
          );

          await tester.ensureVisible(audio);
          await tester.longPress(audio);
          await tester.pumpAndSettle();
          expect(selected, {'Audio volume 1', 'Audio volume 2'});
          final checks = find.descendant(
            of: audio,
            matching: find.byType(Checkbox),
          );
          expect(tester.widget<Checkbox>(checks).value, isTrue);
          await tester.tap(audio);
          await tester.pumpAndSettle();
          expect(selected, isEmpty);
          refresh(() => selected.add('Audio volume 1'));
          await tester.pumpAndSettle();
          expect(tester.widget<Checkbox>(checks).value, isNull);
          await tester.tap(audio);
          await tester.pumpAndSettle();
          expect(selected, {'Audio volume 1', 'Audio volume 2'});
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}
