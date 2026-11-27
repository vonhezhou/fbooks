// 隔离移动宿主：正式元数据／书单控件使用独立磁盘数据库，输入由系统驱动注入。
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/data/persistence/drift_book_collection_repository.dart';
import 'package:fbooks/data/persistence/drift_publication_repository.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/domain/collection/book_collection.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/application/mansou/mansou_source_administration.dart';
import 'package:fbooks/features/mansou/presentation/mansou_source_administration_page.dart';
import 'package:fbooks/features/collections/presentation/collection_membership_manager.dart';
import 'package:fbooks/features/library/presentation/publication_metadata_editor.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'epub_native_probe_paths.dart';
import 'mansou_native_probe_client.dart';

const _mansou = bool.fromEnvironment('FBOOKS_MANSOU_NATIVE');

const _run = String.fromEnvironment(
  'FBOOKS_LIBRARY_RUN',
  defaultValue: 'library-mobile-20261127-01',
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final root = Directory(
    await isolatedNativeEpubProbePath(
      (await getApplicationSupportDirectory()).path,
      _run,
    ),
  );
  await root.create(recursive: true);
  final database = LocalDatabase.forTesting(
    NativeDatabase(File('${root.path}/library.sqlite')),
  );
  final books = DriftPublicationRepository(database);
  final collections = DriftBookCollectionRepository(database);
  if (await books.findById('first') == null) {
    for (final id in ['first', 'second']) {
      await books.save(
        Publication(
          id: id,
          source: const LibrarySource(
            id: 'local',
            kind: LibrarySourceKind.local,
            name: 'Acceptance',
          ),
          title: 'Source $id',
          authors: const ['Source author'],
          format: PublicationFormat.text,
        ),
      );
    }
    await collections.save(
      BookCollection(
        id: 'custom',
        name: 'Native collection',
        kind: BookCollectionKind.custom,
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      ),
    );
  }
  final errors = <String>[];
  FlutterError.onError = (details) {
    errors.add(details.exceptionAsString());
    FlutterError.presentError(details);
  };
  final pointers = <Map<String, Object?>>[];
  GestureBinding.instance.pointerRouter.addGlobalRoute((event) {
    if (event is PointerDownEvent) {
      pointers.add({
        'kind': event.kind.name,
        'x': event.position.dx,
        'y': event.position.dy,
      });
    }
  });
  final config = _mansou
      ? jsonDecode(await File('${root.path}/config.json').readAsString()) as Map
      : null;
  final managed = config == null
      ? null
      : NativeProbeMansouClient(
          root,
          (config['sources'] as List)
              .map((item) => item['id'] as String)
              .toSet(),
        );
  final container = ProviderContainer(
    overrides: [
      localDatabaseProvider.overrideWithValue(database),
      if (managed != null)
        mansouSourceAdministrationClientProvider.overrideWithValue(managed),
    ],
  );
  runApp(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: config != null
            ? MansouSourceAdministrationPage(
                source: LibrarySource(
                  id: 'fbooks-native-test-server',
                  kind: LibrarySourceKind.mansou,
                  name: 'NUC acceptance only',
                  endpoint: Uri.parse(config['endpoint'] as String),
                ),
              )
            : Scaffold(
                appBar: AppBar(
                  title: const Text('Isolated library acceptance'),
                ),
                body: Consumer(
                  builder: (context, ref, _) => Column(
                    children: [
                      FilledButton(
                        onPressed: () async {
                          final publication = await books.findById('first');
                          if (!context.mounted) return;
                          await showDialog<Publication>(
                            context: context,
                            builder: (_) => PublicationMetadataEditor(
                              publication: publication!,
                            ),
                          );
                        },
                        child: const Text('Edit first'),
                      ),
                      FilledButton(
                        onPressed: () => showCollectionMembershipManager(
                          context,
                          ref,
                          {'first', 'second'},
                        ),
                        child: const Text('Manage both'),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    ),
  );
  var busy = false;
  Timer.periodic(const Duration(milliseconds: 100), (_) async {
    final request = File('${root.path}/request.json');
    if (busy || !request.existsSync()) return;
    busy = true;
    try {
      final input = jsonDecode(request.readAsStringSync()) as Map;
      request.deleteSync();
      if (input['operation'] == 'readOnly') {
        await database.customStatement('PRAGMA query_only=ON');
      } else if (input['operation'] == 'writable') {
        await database.customStatement('PRAGMA query_only=OFF');
      } else if (input['operation'] != 'snapshot') {
        throw ArgumentError('Unknown probe operation');
      }
      final publications = <String, Object?>{};
      for (final id in ['first', 'second']) {
        final book = (await books.findById(id))!;
        publications[id] = {
          'title': book.title,
          'authors': book.authors,
          'rating': book.rating,
          'sourceTitle': book.withoutMetadataOverrides().title,
        };
      }
      final memberships = <String, Object?>{};
      for (final collection in await collections.listCollections()) {
        memberships[collection.id] = {
          'name': collection.name,
          'members': (await collections.listPublicationIds(collection.id))
            ..sort(),
        };
      }
      final view = WidgetsBinding.instance.platformDispatcher.views.first;
      final controls = <String, Object?>{};
      final visibleTexts = <String>[];
      final focusedInputs = <String>[];
      void inspect(Element element) {
        final widget = element.widget;
        if (widget is EditableText && widget.focusNode.hasFocus) {
          focusedInputs.add(widget.controller.text);
        }
        final tile = element.findAncestorWidgetOfExactType<CheckboxListTile>();
        final label = widget.key is ValueKey<String>
            ? (widget.key! as ValueKey<String>).value
            : widget.key is ValueKey<(String, MansouManagedSourceKey)>
            ? (() {
                final value =
                    (widget.key! as ValueKey<(String, MansouManagedSourceKey)>)
                        .value;
                return '${value.$1}-${value.$2.kind.name}-${value.$2.id}';
              })()
            : widget is IconButton &&
                  widget.icon is Icon &&
                  (widget.icon as Icon).icon == Icons.delete_outline &&
                  tile != null
            ? 'delete-${(tile.key! as ValueKey<String>).value}'
            : widget is TextField && widget.decoration?.labelText == 'Name'
            ? 'new-collection-name'
            : widget is TextField &&
                  widget.decoration?.hintText == 'Search sources'
            ? 'mansou-query'
            : widget is ButtonStyleButton && widget.child is Text
            ? (widget.child! as Text).data
            : null;
        if (widget is Text && widget.data != null) {
          visibleTexts.add(widget.data!);
        }
        if (label != null) {
          final render = element.findRenderObject();
          if (render is RenderBox && render.attached && render.hasSize) {
            final origin = render.localToGlobal(Offset.zero);
            controls[label] = {
              'x': origin.dx + render.size.width / 2,
              'y': origin.dy + render.size.height / 2,
              'width': render.size.width,
              'height': render.size.height,
              if (widget is TextFormField) 'text': widget.controller?.text,
              if (widget is TextField) 'text': widget.controller?.text,
              if (widget is CheckboxListTile) 'selected': widget.value,
              if (widget is Checkbox) 'selected': widget.value,
              if (widget is Switch) 'selected': widget.value,
              if (widget is IconButton && widget.icon is Icon)
                'selected':
                    widget.isSelected ??
                    (widget.icon as Icon).icon == Icons.star,
            };
          }
        }
        element.visitChildElements(inspect);
      }

      WidgetsBinding.instance.rootElement?.visitChildElements(inspect);
      final report = {
        'pid': pid,
        'token': input['token'],
        'publications': publications,
        'collections': memberships,
        'keyboardInset': view.viewInsets.bottom / view.devicePixelRatio,
        'logicalHeight': view.physicalSize.height / view.devicePixelRatio,
        'logicalWidth': view.physicalSize.width / view.devicePixelRatio,
        'pointerDowns': pointers,
        'frameworkErrors': errors,
        'controls': controls,
        'texts': visibleTexts,
        'focusedInputs': focusedInputs,
        if (managed != null) 'managementCalls': managed.calls,
      };
      final staged = File('${root.path}/state.tmp');
      staged.writeAsStringSync(jsonEncode(report));
      staged.renameSync('${root.path}/state.json');
    } finally {
      busy = false;
    }
  });
}
